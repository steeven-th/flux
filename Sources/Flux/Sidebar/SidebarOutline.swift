import AppKit
import SwiftUI

/// Favorites with their folders, then today's tabs, in an outline view: AppKit's outline handles
/// dragging items between levels far better than SwiftUI lists.
struct SidebarOutline: NSViewRepresentable {
    let state: BrowserState
    let onNewTab: () -> Void
    /// Another space than the selected one, shown while swiping to it.
    var spaceID: UUID?

    func makeCoordinator() -> Coordinator {
        let coordinator = Coordinator(state: state, onNewTab: onNewTab)
        coordinator.fixedSpaceID = spaceID
        return coordinator
    }

    func makeNSView(context: Context) -> NSScrollView {
        let outline = SidebarOutlineView()
        outline.headerView = nil
        outline.style = .sourceList
        // The rows draw the selection themselves, inside their padding.
        outline.selectionHighlightStyle = .none
        outline.backgroundColor = .clear
        outline.rowSizeStyle = .custom
        outline.rowHeight = state.sidebarDensity.rowHeight
        outline.indentationPerLevel = 14
        outline.floatsGroupRows = false
        outline.addTableColumn(NSTableColumn(identifier: .init("main")))
        outline.dataSource = context.coordinator
        outline.delegate = context.coordinator
        outline.registerForDraggedTypes([Coordinator.dragType])
        outline.setDraggingSourceOperationMask(.move, forLocal: true)
        outline.menu = context.coordinator.contextMenu
        outline.target = context.coordinator
        outline.action = #selector(Coordinator.clickRow)
        outline.doubleAction = #selector(Coordinator.doubleClickRow)
        outline.middleClickHandler = { [weak coordinator = context.coordinator] item in
            if let tab = item as? Tab { coordinator?.state.close(tab) }
        }
        outline.dropZone = { [weak coordinator = context.coordinator, weak outline] info in
            guard let coordinator, let outline else { return nil }
            return coordinator.groupEdgeZone(outline, info: info)
        }
        outline.groupClickHandler = { [weak coordinator = context.coordinator] item in
            coordinator?.toggle(item)
        }

        let scroll = NSScrollView()
        scroll.documentView = outline
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        context.coordinator.outline = outline
        context.coordinator.reload()
        return scroll
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        // Read here so SwiftUI calls this again when they change.
        _ = state.sidebarRevision
        _ = state.selectedSpaceID
        _ = state.selectedTab
        context.coordinator.fixedSpaceID = spaceID
        if let outline = nsView.documentView as? SidebarOutlineView {
            outline.accentColor = NSColor(context.coordinator.space.color)
            if outline.rowHeight != state.sidebarDensity.rowHeight {
                outline.rowHeight = state.sidebarDensity.rowHeight
                outline.noteHeightOfRows(withIndexesChanged: IndexSet(0..<outline.numberOfRows))
            }
        }
        context.coordinator.reloadIfNeeded()
    }

    @MainActor
    final class Coordinator: NSObject, NSOutlineViewDataSource, NSOutlineViewDelegate, NSMenuDelegate {
        static let dragType = NSPasteboard.PasteboardType("com.flux-browser.sidebar-item")

        /// Group rows. The instances stay the same so the outline keeps their state.
        final class SectionItem: NSObject {
            let section: SidebarNode.Section
            init(_ section: SidebarNode.Section) { self.section = section }
        }

        /// The line between favorites and today, and the first row of today.
        final class SeparatorItem: NSObject {}
        final class NewTabItem: NSObject {}

        let state: BrowserState
        let onNewTab: () -> Void
        weak var outline: NSOutlineView?
        let contextMenu = NSMenu()
        private let sections = [SectionItem(.favorites), SectionItem(.today)]
        private let separator = SeparatorItem()
        private let newTab = NewTabItem()
        private var shownRevision = -1
        private var shownSpaceID: UUID?
        var fixedSpaceID: UUID?

        var spaceID: UUID {
            fixedSpaceID ?? state.selectedSpaceID
        }

        var space: Space {
            state.spaces.first { $0.id == spaceID } ?? state.selectedSpace
        }

        private var selectedTab: Tab? {
            state.selectedTab(in: spaceID)
        }
        private var isSyncingSelection = false
        private var revealedTabID: UUID?
        let groupHover = GroupHover()

        init(state: BrowserState, onNewTab: @escaping () -> Void) {
            self.state = state
            self.onNewTab = onNewTab
            super.init()
            contextMenu.delegate = self
            contextMenu.autoenablesItems = false
        }

        func reloadIfNeeded() {
            if shownRevision != state.sidebarRevision || shownSpaceID != spaceID {
                reload()
            } else {
                syncSelection()
            }
        }

        func reload() {
            guard let outline else { return }
            shownRevision = state.sidebarRevision
            shownSpaceID = spaceID
            outline.reloadData()
            for section in sections where !state.isCollapsed(section.section, in: spaceID) {
                outline.expandItem(section)
            }
            expandFolders(in: nil)
            for entry in state.entries(in: .today, parentID: nil, spaceID: spaceID) {
                guard case .tab(let tab) = entry, tab.node.isExpanded, state.isGroupHead(tab) else { continue }
                outline.expandItem(tab)
            }
            syncSelection()
        }

        private func expandFolders(in parent: Folder?) {
            for entry in state.entries(in: .favorites, parentID: parent?.id, spaceID: spaceID) {
                guard case .folder(let folder) = entry, folder.node.isExpanded else { continue }
                outline?.expandItem(folder)
                expandFolders(in: folder)
            }
        }

        private func syncSelection() {
            guard let outline else { return }
            isSyncingSelection = true
            defer { isSyncingSelection = false }
            if let tab = selectedTab {
                let item: NSObject = state.split(of: tab) ?? tab
                // Only when the selection changes, so that a folder closed over the selected tab
                // stays closed.
                let isNewSelection = tab.id != revealedTabID
                if isNewSelection {
                    revealedTabID = tab.id
                    reveal(item)
                }
                let row = outline.row(forItem: item)
                if row >= 0 {
                    outline.selectRowIndexes([row], byExtendingSelection: false)
                    if isNewSelection { outline.scrollRowToVisible(row) }
                    return
                }
            }
            outline.deselectAll(nil)
        }

        /// Opens the section and the folders around a tab chosen from elsewhere, the command bar
        /// for one, which would otherwise show without a row in the sidebar.
        private func reveal(_ item: NSObject) {
            guard let outline, let node = (item as? Tab)?.node ?? (item as? Split)?.node,
                  let section = sections.first(where: { $0.section == node.section }) else { return }
            var containers: [NSObject] = []
            var parentID = node.parentID
            while let id = parentID {
                if let folder = state.folders.first(where: { $0.id == id }) {
                    containers.insert(folder, at: 0)
                    parentID = folder.node.parentID
                } else if let head = state.tabs.first(where: { $0.id == id }) {
                    containers.insert(head, at: 0)
                    parentID = nil
                } else {
                    break
                }
            }
            for container in [section] + containers where !outline.isItemExpanded(container) {
                outline.expandItem(container)
            }
        }


        func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
            children(of: item).count
        }

        func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
            children(of: item)[index]
        }

        func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
            item is SectionItem || item is Folder || (item as? Tab).map(state.isGroupHead) == true
        }

        private func children(of item: Any?) -> [NSObject] {
            switch item {
            case nil:
                return [sections[0], separator, sections[1]]
            case let section as SectionItem:
                let entries = state.entries(in: section.section, parentID: nil, spaceID: spaceID).map(\.object)
                return section.section == .today ? [newTab] + entries : entries
            case let folder as Folder:
                return state.entries(in: .favorites, parentID: folder.id, spaceID: spaceID).map(\.object)
            case let head as Tab:
                return state.members(of: head)
            default:
                return []
            }
        }


        func outlineView(_ outlineView: NSOutlineView, isGroupItem item: Any) -> Bool {
            item is SectionItem
        }

        func outlineView(_ outlineView: NSOutlineView, rowViewForItem item: Any) -> NSTableRowView? {
            switch item {
            case is SectionItem: nil
            case is SeparatorItem: SeparatorRowView()
            case let tab as Tab:
                if let head = state.groupHead(of: tab) ?? (state.isGroupHead(tab) ? tab : nil) {
                    GroupRowView(headID: head.id, hover: groupHover) { [weak self, weak tab] in
                        tab.flatMap { self?.groupPart(of: $0) } ?? .middle
                    }
                } else {
                    HoverRowView()
                }
            case is NewTabItem: HoverRowView { Self.newTabPadding }
            default: HoverRowView()
            }
        }

        func outlineView(_ outlineView: NSOutlineView, heightOfRowByItem item: Any) -> CGFloat {
            if item is SeparatorItem { return 17 }
            let padding = padding(for: item)
            return outlineView.rowHeight + padding.top + padding.bottom
        }

        private static let newTabPadding = RowPadding(top: 0, bottom: 8)

        /// Room above and below a row's content: a group's frame keeps the same space around its
        /// tabs on every side, and New Tab stands apart from the tabs below it.
        private func padding(for item: Any) -> RowPadding {
            switch item {
            case is NewTabItem: Self.newTabPadding
            case let tab as Tab: groupPart(of: tab)?.padding ?? RowPadding()
            default: RowPadding()
            }
        }

        fileprivate func groupPart(of tab: Tab) -> GroupRowView.Part? {
            if state.isGroupHead(tab) { return outline?.isItemExpanded(tab) == true ? .top : .single }
            guard let head = state.groupHead(of: tab) else { return nil }
            return state.members(of: head).last === tab ? .bottom : .middle
        }

        private func renamable(_ row: TabRow) -> TabRow {
            var row = row
            let tab = row.tab
            row.onRename = { [weak self] name in self?.state.rename(tab, to: name) }
            row.onBeginEditing = { [weak self] in
                // The page may have the keyboard. The field needs Flux's window to be key.
                self?.outline?.window?.makeKey()
            }
            return row
        }

        func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
            let row: AnyView
            switch item {
            case let section as SectionItem:
                row = AnyView(SectionHeaderRow(section: section.section))
            case is NewTabItem:
                row = AnyView(NewTabRow())
            case let tab as Tab where state.isGroupHead(tab):
                // As in Dia, the group's cross closes all of it, and its first tab has none of
                // its own.
                row = AnyView(renamable(TabRow(tab: tab, groupHover: groupHover, onCloseGroup: { [weak self] in
                    self?.state.closeGroup(tab)
                })))
            case let tab as Tab:
                row = AnyView(renamable(TabRow(tab: tab) { [weak self] in
                    self?.state.unload(tab)
                } onClose: { [weak self] in
                    guard let self else { return }
                    if tab.isKept {
                        guard TabRemovalConfirmation.confirm(tab, state: self.state) else { return }
                        self.state.remove(tab)
                    } else {
                        self.state.close(tab)
                    }
                }))
            case let split as Split:
                row = AnyView(SplitRow(state: state, split: split) { [weak self] tab in
                    self?.state.closePane(tab)
                })
            case let folder as Folder:
                row = AnyView(FolderRow(folder: folder, unreadCount: { [weak self] in
                    self?.state.unreadCount(in: folder) ?? 0
                }) { [weak self] title in
                    self?.state.rename(folder, to: title)
                } onBeginEditing: { [weak outlineView] in
                    // The page may have the keyboard. The field needs Flux's window to be key.
                    outlineView?.window?.makeKey()
                })
            default:
                return nil
            }
            let cell = outlineView.makeView(withIdentifier: HostingCell.identifier, owner: nil) as? HostingCell ?? HostingCell()
            cell.show(row, padding: padding(for: item))
            return cell
        }

        func outlineView(_ outlineView: NSOutlineView, shouldSelectItem item: Any) -> Bool {
            item is Tab || item is Split
        }

        func outlineViewSelectionDidChange(_ notification: Notification) {
            guard !isSyncingSelection, let outline else { return }
            switch outline.item(atRow: outline.selectedRow) {
            case let tab as Tab:
                // ⌥-click puts the tab in a split with the one shown, like in Arc.
                if NSApp.currentEvent?.modifierFlags.contains(.option) == true, state.canSplit(with: tab) {
                    state.addToSplit(tab)
                } else {
                    state.select(tab)
                }
            case let split as Split:
                if let pane = pane(of: split, clickedIn: outline, row: outline.selectedRow) { state.select(pane) }
            default:
                break
            }
        }

        /// Rows that select nothing act here, once the click ends: the outline may ask
        /// shouldSelectItem more than once for the same click. A click on a split already
        /// selected changes no selection either, but may pick another pane.
        @objc func clickRow() {
            guard let outline, outline.clickedRow >= 0 else { return }
            let row = outline.clickedRow
            switch outline.item(atRow: row) {
            case let folder as Folder:
                // The disclosure arrow already expanded or collapsed the folder.
                if let event = NSApp.currentEvent,
                   outline.frameOfOutlineCell(atRow: row).contains(outline.convert(event.locationInWindow, from: nil)) {
                    return
                }
                toggle(folder)
            case is NewTabItem:
                onNewTab()
            case let split as Split:
                if let pane = pane(of: split, clickedIn: outline, row: row) { state.select(pane) }
            default:
                break
            }
        }

        /// As in Arc, a double click on a tab renames it.
        @objc func doubleClickRow() {
            guard let outline, outline.clickedRow >= 0, let tab = outline.item(atRow: outline.clickedRow) as? Tab else { return }
            tab.isEditingTitle = true
        }

        func toggle(_ item: Any) {
            guard let outline else { return }
            if outline.isItemExpanded(item) {
                outline.animator().collapseItem(item)
            } else {
                outline.animator().expandItem(item)
            }
        }

        /// Panes share the row's width equally.
        private func pane(of split: Split, clickedIn outline: NSOutlineView, row: Int) -> Tab? {
            let panes = state.panes(of: split)
            guard !panes.isEmpty, let event = NSApp.currentEvent, event.type == .leftMouseDown || event.type == .leftMouseUp else {
                return panes.first { $0 === selectedTab } ?? panes.first
            }
            let cell = outline.frameOfCell(atColumn: 0, row: row)
            let x = outline.convert(event.locationInWindow, from: nil).x - cell.minX
            let index = Int(x / (cell.width / CGFloat(panes.count)))
            return panes[min(max(index, 0), panes.count - 1)]
        }

        func outlineViewItemDidExpand(_ notification: Notification) {
            setExpanded(notification.userInfo?["NSObject"], true)
        }

        func outlineViewItemDidCollapse(_ notification: Notification) {
            setExpanded(notification.userInfo?["NSObject"], false)
        }

        private func setExpanded(_ item: Any?, _ isExpanded: Bool) {
            switch item {
            case let folder as Folder:
                state.setExpanded(folder, isExpanded)
            case let section as SectionItem:
                state.setCollapsed(section.section, !isExpanded)
            case let head as Tab:
                state.setExpanded(head, isExpanded)
                // A closed group's row gives room to the frame below it too. The outline ignores a
                // height change while it expands or collapses.
                DispatchQueue.main.async { [weak outline] in
                    guard let outline else { return }
                    let row = outline.row(forItem: head)
                    guard row >= 0 else { return }
                    NSAnimationContext.runAnimationGroup { context in
                        context.duration = 0
                        outline.noteHeightOfRows(withIndexesChanged: IndexSet(integer: row))
                    }
                    outline.reloadItem(head)
                }
            default:
                break
            }
        }

        func outlineView(_ outlineView: NSOutlineView, pasteboardWriterForItem item: Any) -> NSPasteboardWriting? {
            guard let id = (item as? Tab)?.id ?? (item as? Folder)?.id ?? (item as? Split)?.id else { return nil }
            let pasteboardItem = NSPasteboardItem()
            pasteboardItem.setString(id.uuidString, forType: Self.dragType)
            return pasteboardItem
        }

        func outlineView(_ outlineView: NSOutlineView, draggingSession session: NSDraggingSession, willBeginAt screenPoint: NSPoint, forItems draggedItems: [Any]) {
            state.draggedTab = draggedItems.first as? Tab
        }

        func outlineView(_ outlineView: NSOutlineView, draggingSession session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
            state.draggedTab = nil
        }

        func outlineView(
            _ outlineView: NSOutlineView, validateDrop info: NSDraggingInfo,
            proposedItem item: Any?, proposedChildIndex index: Int
        ) -> NSDragOperation {
            var (item, index) = (item, index)
            if let retargeted = groupEdgeTarget(outlineView, info: info) {
                (item, index) = retargeted
                outlineView.setDropItem(item, dropChildIndex: index)
            }
            guard let entry = draggedEntry(info), let target = destination(item, index: index),
                  state.canMove(entry, to: target.section, parentID: target.parentID) else { return [] }
            return .move
        }

        /// Below a tab of Today, the dragged row decides how far right it goes. Indented, it joins
        /// the group of the tab above, or starts one with it. Below the last tab of an open group,
        /// further left it lands below the group. The drop line shows which.
        /// Worked out from the drag, as AppKit proposes that gap in several ways, or not at all
        /// when the group ends the sidebar.
        /// Which of these places the drag is on, nil away from them.
        func groupEdgeZone(_ outlineView: NSOutlineView, info: NSDraggingInfo) -> String? {
            groupEdgeTarget(outlineView, info: info).map { target in
                "\(target.item.map { ObjectIdentifier($0 as AnyObject).hashValue } ?? 0) \(target.index)"
            }
        }

        private func groupEdgeTarget(_ outlineView: NSOutlineView, info: NSDraggingInfo) -> (item: Any?, index: Int)? {
            let point = outlineView.convert(info.draggingLocation, from: nil)
            let rowUnder = outlineView.row(at: point)
            var rowAbove: Int
            if rowUnder < 0 {
                guard outlineView.numberOfRows > 0, point.y > outlineView.rect(ofRow: outlineView.numberOfRows - 1).maxY else { return nil }
                rowAbove = outlineView.numberOfRows - 1
            } else {
                rowAbove = point.y > outlineView.rect(ofRow: rowUnder).midY ? rowUnder : rowUnder - 1
            }
            guard case .tab(let dragged)? = draggedEntry(info) else { return nil }
            // The dragged row stays in its place while it moves, and isn't a tab to go under.
            if rowAbove >= 0, outlineView.item(atRow: rowAbove) as? Tab === dragged { rowAbove -= 1 }
            guard rowAbove >= 0, let above = outlineView.item(atRow: rowAbove) as? Tab else { return nil }
            // The dragged row's left edge, wherever it was grabbed, halfway to the next indent.
            let rowStart = outlineView.convert(info.draggedImageLocation, from: nil).x
            let isIndented = { (row: Int) in
                rowStart >= outlineView.frameOfCell(atColumn: 0, row: row).minX + outlineView.indentationPerLevel / 2
            }
            if let head = state.groupHead(of: above), outlineView.isItemExpanded(head), state.members(of: head).last === above {
                let headRow = outlineView.row(forItem: head)
                guard headRow >= 0 else { return nil }
                if isIndented(headRow) { return (head, state.members(of: head).count) }
                return (outlineView.parent(forItem: head), outlineView.childIndex(forItem: head) + 1)
            }
            guard above.node.section == .today, above.node.parentID == nil, !outlineView.isItemExpanded(above),
                  state.members(of: dragged).isEmpty, isIndented(rowAbove) else { return nil }
            return (above, state.members(of: above).count)
        }

        func outlineView(
            _ outlineView: NSOutlineView, acceptDrop info: NSDraggingInfo,
            item: Any?, childIndex index: Int
        ) -> Bool {
            guard let entry = draggedEntry(info), let target = destination(item, index: index) else { return false }
            return state.move(entry, to: target.section, parentID: target.parentID, index: target.index)
        }

        private func draggedEntry(_ info: NSDraggingInfo) -> BrowserState.SidebarEntry? {
            guard let string = info.draggingPasteboard.string(forType: Self.dragType),
                  let id = UUID(uuidString: string) else { return nil }
            return state.entry(id: id)
        }

        /// Where a drop lands. Dropping on a folder or a group adds to its end. Dropping on a tab
        /// isn't a place, but right under it starts a group.
        private func destination(_ item: Any?, index: Int) -> (section: SidebarNode.Section, parentID: UUID?, index: Int?)? {
            let childIndex = index == NSOutlineViewDropOnItemIndex ? nil : index
            switch item {
            case let section as SectionItem:
                // Today starts with the new tab row, which isn't one of its entries.
                let offset = section.section == .today ? 1 : 0
                return (section.section, nil, childIndex.map { max($0 - offset, 0) })
            case let folder as Folder:
                return (.favorites, folder.id, childIndex)
            case let head as Tab where state.isGroupHead(head) || childIndex != nil:
                return (.today, head.id, childIndex)
            default:
                return nil
            }
        }

        private func addSharing(of folder: Folder, to menu: NSMenu) {
            menu.addItem(MenuAction.item("Share Folder…") { [weak self] in
                guard let self else { return }
                Sharing.share(SpaceExport(folder: self.state.exported(folder)), named: folder.title)
            })
            menu.addItem(MenuAction.item("Copy Links") { [weak self] in
                guard let self else { return }
                Sharing.copyLinks(of: self.state.exported(folder))
            })
        }

        func menuNeedsUpdate(_ menu: NSMenu) {
            menu.removeAllItems()
            guard let outline else { return }
            let item = outline.clickedRow >= 0 ? outline.item(atRow: outline.clickedRow) : nil
            switch item {
            case let tab as Tab:
                let pin = MenuAction.item("Pin Tab") { [weak self] in self?.state.pin(tab) }
                pin.isEnabled = state.canMove(.tab(tab), to: .pinned, parentID: nil)
                menu.addItem(pin)
                if tab.node.section == .today {
                    menu.addItem(MenuAction.item("Add to Favorites") { [weak self] in self?.state.moveToFavorites(tab) })
                } else {
                    menu.addItem(MenuAction.item("Move to Today") { [weak self] in self?.state.moveToToday(tab) })
                }
                if tab.hasLeftOriginalURL {
                    menu.addItem(MenuAction.item("Go Back to Original Page") { tab.goBackToOriginalURL() })
                }
                let split = MenuAction.item("Open in Split View") { [weak self] in self?.state.addToSplit(tab) }
                split.isEnabled = state.canSplit(with: tab)
                menu.addItem(split)
                menu.addItem(MenuAction.item("Duplicate") { [weak self] in self?.state.duplicate(tab) })
                menu.addItem(MenuAction.item("Rename Tab") { tab.isEditingTitle = true })
                menu.addItem(.separator())
                if state.isGroupHead(tab) {
                    menu.addItem(MenuAction.item("Close Group") { [weak self] in self?.state.closeGroup(tab) })
                }
                if tab.node.section == .today, state.groupHead(of: tab) != nil {
                    menu.addItem(MenuAction.item("Remove from Group") { [weak self] in self?.state.removeFromGroup(tab) })
                }
                if tab.isKept {
                    menu.addItem(MenuAction.item("Unload Tab") { [weak self] in self?.state.close(tab) })
                    menu.addItem(MenuAction.item("Remove from Favorites…") { [weak self] in
                        guard let self, TabRemovalConfirmation.confirm(tab, state: self.state) else { return }
                        self.state.remove(tab)
                    })
                } else {
                    if tab.isLoaded {
                        menu.addItem(MenuAction.item("Unload Tab") { [weak self] in self?.state.unload(tab) })
                    }
                    menu.addItem(MenuAction.item("Close Tab") { [weak self] in self?.state.close(tab) })
                }
            case let split as Split:
                menu.addItem(MenuAction.item("Separate Tabs") { [weak self] in self?.state.separate(split) })
                menu.addItem(MenuAction.item(split.isVertical ? "Convert to Horizontal Split View" : "Convert to Vertical Split View") { [weak self] in
                    self?.state.toggleOrientation(split)
                })
            case let folder as Folder where folder.liveSource != nil:
                // Tooltips don't show in the outline's rows, so the reason the folder failed to
                // update is told here.
                if let error = folder.refreshError {
                    let item = NSMenuItem(title: error, action: nil, keyEquivalent: "")
                    item.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: nil)
                    item.isEnabled = false
                    menu.addItem(item)
                    menu.addItem(.separator())
                }
                menu.addItem(MenuAction.item("Update Now") { [weak self] in self?.state.refresh(folder) })
                let read = MenuAction.item("Mark All as Read") { [weak self] in self?.state.markAllRead(in: folder) }
                read.isEnabled = state.unreadCount(in: folder) > 0
                menu.addItem(read)
                menu.addItem(.separator())
                menu.addItem(MenuAction.item("Edit Live Folder…") { [weak self] in
                    self?.state.liveFolderEditing = .init(folder: folder)
                })
                menu.addItem(MenuAction.item("Stop Updating") { [weak self] in self?.state.stopUpdating(folder) })
                menu.addItem(.separator())
                addSharing(of: folder, to: menu)
                menu.addItem(.separator())
                menu.addItem(MenuAction.item("Delete Live Folder") { [weak self] in self?.state.delete(folder) })
            case let folder as Folder:
                menu.addItem(MenuAction.item("Rename Folder") { folder.isEditingTitle = true })
                let newFolder = MenuAction.item("New Folder Inside") { [weak self] in
                    self?.state.createFolder(parentID: folder.id)
                }
                newFolder.isEnabled = state.canPlace(nil, in: folder.id)
                menu.addItem(newFolder)
                menu.addItem(.separator())
                addSharing(of: folder, to: menu)
                menu.addItem(.separator())
                menu.addItem(MenuAction.item("Delete Folder…") { [weak self] in
                    guard let self else { return }
                    FolderDeletion.ask(folder, state: self.state)
                })
            default:
                menu.addItem(MenuAction.item("New Folder") { [weak self] in self?.state.createFolder() })
                menu.addItem(MenuAction.item("New Live Folder…") { [weak self] in
                    self?.state.liveFolderEditing = .init(folder: nil)
                })
            }
        }
    }
}

/// An outline cell showing a SwiftUI row, below and above the row's padding.
private final class HostingCell: NSTableCellView {
    static let identifier = NSUserInterfaceItemIdentifier("HostingCell")
    private let host = NSHostingView(rootView: AnyView(EmptyView()))
    private var top: NSLayoutConstraint!
    private var bottom: NSLayoutConstraint!

    init() {
        super.init(frame: .zero)
        identifier = Self.identifier
        host.translatesAutoresizingMaskIntoConstraints = false
        addSubview(host)
        top = host.topAnchor.constraint(equalTo: topAnchor)
        bottom = host.bottomAnchor.constraint(equalTo: bottomAnchor)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: leadingAnchor),
            host.trailingAnchor.constraint(equalTo: trailingAnchor),
            top, bottom,
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not available")
    }

    /// Light text only on the blue of a selection that has the keyboard, not on its grey.
    override var backgroundStyle: NSView.BackgroundStyle {
        get { super.backgroundStyle }
        set {
            let row = superview as? NSTableRowView
            super.backgroundStyle = row?.isSelected == true && row?.isEmphasized == true ? .emphasized : .normal
        }
    }

    func updateBackgroundStyle() {
        backgroundStyle = .normal
    }

    func show(_ view: AnyView, padding: RowPadding) {
        host.rootView = view
        top.constant = padding.top
        bottom.constant = -padding.bottom
    }
}

/// A middle click closes the tab under it, like in other browsers. Group rows send no action
/// when clicked, so a click on a section's title is handled here.
private final class SidebarOutlineView: NSOutlineView {
    /// The space's color, for the selected tab.
    var accentColor: NSColor? {
        didSet {
            guard accentColor != oldValue else { return }
            enumerateAvailableRowViews { rowView, _ in rowView.needsDisplay = true }
        }
    }
    var middleClickHandler: ((Any) -> Void)?
    var groupClickHandler: ((Any) -> Void)?
    /// Where the drag is for drops AppKit can't tell apart, such as either side of a group's end.
    var dropZone: ((NSDraggingInfo) -> String?)?
    private var lastDropZone: String?

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        NotificationCenter.default.removeObserver(self, name: NSView.boundsDidChangeNotification, object: nil)
        guard let clip = superview as? NSClipView else { return }
        clip.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            self, selector: #selector(didScroll), name: NSView.boundsDidChangeNotification, object: clip
        )
    }

    /// Scrolling moves the rows under a mouse that stays still, and AppKit tells neither the row
    /// it leaves nor the one it reaches.
    @objc private func didScroll() {
        var hoveredGroup: UUID?
        var groupRows: [GroupRowView] = []
        enumerateAvailableRowViews { rowView, _ in
            guard let rowView = rowView as? HoverRowView else { return }
            rowView.updateHover()
            if let groupRow = rowView as? GroupRowView {
                groupRows.append(groupRow)
                if rowView.isHovered { hoveredGroup = groupRow.headID }
            }
        }
        if let hover = groupRows.first?.hover, hover.headID != hoveredGroup {
            hover.headID = hoveredGroup
            for row in groupRows { row.needsDisplay = true }
        }
    }

    // AppKit validates a drop again only when its own proposal changes, which moving sideways
    // below a group doesn't do. Entering again makes it ask.
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        lastDropZone = dropZone?(sender)
        return super.draggingEntered(sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        let zone = dropZone?(sender)
        guard zone != lastDropZone else { return super.draggingUpdated(sender) }
        lastDropZone = zone
        super.draggingExited(sender)
        return super.draggingEntered(sender)
    }

    override func mouseDown(with event: NSEvent) {
        let row = row(at: convert(event.locationInWindow, from: nil))
        if !event.modifierFlags.contains(.control), row >= 0, let item = item(atRow: row), isGroupItem(item) {
            groupClickHandler?(item)
            return
        }
        super.mouseDown(with: event)
    }

    private func isGroupItem(_ item: Any) -> Bool {
        delegate?.outlineView?(self, isGroupItem: item) ?? false
    }

    override func otherMouseUp(with event: NSEvent) {
        guard event.buttonNumber == 2 else { return super.otherMouseUp(with: event) }
        let row = row(at: convert(event.locationInWindow, from: nil))
        if row >= 0, let item = item(atRow: row) { middleClickHandler?(item) }
    }
}

/// Drawn by the row rather than a cell, so the line spans the sidebar like the one under the pinned
/// tabs instead of starting at the outline's indentation.
private final class SeparatorRowView: NSTableRowView {
    override func drawBackground(in dirtyRect: NSRect) {
        NSColor.labelColor.withAlphaComponent(0.1).setFill()
        NSRect(x: bounds.minX, y: bounds.midY.rounded(.down), width: bounds.width, height: 1).fill()
    }
}

/// Shows a background under the mouse, where the selection would show. The page window usually has
/// the keyboard, so the row follows the mouse whichever window is key.
private class HoverRowView: NSTableRowView {
    private let padding: () -> RowPadding
    private var trackingArea: NSTrackingArea?
    private(set) var isHovered = false {
        didSet { if isHovered != oldValue { needsDisplay = true } }
    }

    init(padding: @escaping () -> RowPadding = { RowPadding() }) {
        self.padding = padding
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not available")
    }

    /// The hover background and the selection, the same size in every row, with a small gap
    /// between rows.
    var highlightPath: NSBezierPath {
        NSBezierPath(roundedRect: contentRect.insetBy(dx: 10, dy: 1), xRadius: 6, yRadius: 6)
    }

    private var contentRect: NSRect {
        let padding = padding()
        return NSRect(x: bounds.minX, y: bounds.minY + padding.top, width: bounds.width, height: bounds.height - padding.top - padding.bottom)
    }

    private var disclosureButton: NSButton? {
        subviews.lazy.compactMap { $0 as? NSButton }.first { $0.identifier == NSOutlineView.disclosureButtonIdentifier }
    }

    // The outline centres the disclosure triangle in the whole row, padding included.
    override func layout() {
        super.layout()
        guard let button = disclosureButton else { return }
        button.frame.origin.y = (contentRect.midY - button.frame.height / 2).rounded()
        updateDisclosureButton()
    }

    private func updateDisclosureButton() {
        let isOnBlue = isSelected && isEmphasized
        disclosureButton?.contentTintColor = isOnBlue ? .alternateSelectedControlTextColor : nil
        (disclosureButton?.cell as? NSButtonCell)?.backgroundStyle = isOnBlue ? .emphasized : .normal
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
    }

    func updateHover() {
        guard let window, window.isVisible else { return isHovered = false }
        isHovered = visibleRect.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
    }

    override func drawBackground(in dirtyRect: NSRect) {
        super.drawBackground(in: dirtyRect)
        if isSelected {
            let accent = (superview as? SidebarOutlineView)?.accentColor
            if isEmphasized {
                (accent.map(Self.readableUnderWhiteText) ?? .selectedContentBackgroundColor).setFill()
            } else {
                NSColor.unemphasizedSelectedContentBackgroundColor.setFill()
                highlightPath.fill()
                (accent?.withAlphaComponent(0.18) ?? .clear).setFill()
            }
        } else if isHovered {
            NSColor.labelColor.withAlphaComponent(0.06).setFill()
        } else {
            return
        }
        highlightPath.fill()
    }

    /// Light colors darkened until white text on them stays readable.
    private static func readableUnderWhiteText(_ color: NSColor) -> NSColor {
        guard let rgb = color.usingColorSpace(.sRGB) else { return color }
        let luminance = 0.2126 * rgb.redComponent + 0.7152 * rgb.greenComponent + 0.0722 * rgb.blueComponent
        return luminance > 0.5 ? rgb.blended(withFraction: min((luminance - 0.5) * 1.4 + 0.2, 0.6), of: .black) ?? rgb : rgb
    }

    override var isSelected: Bool {
        didSet { if isSelected != oldValue { selectionDidChange() } }
    }

    override var isEmphasized: Bool {
        didSet { if isEmphasized != oldValue { selectionDidChange() } }
    }

    private func selectionDidChange() {
        needsDisplay = true
        for case let cell as HostingCell in subviews { cell.updateBackgroundStyle() }
        updateDisclosureButton()
    }
}

struct RowPadding {
    var top: CGFloat = 0
    var bottom: CGFloat = 0
}

/// The group under the mouse, which shows a frame around its rows and its cross.
@Observable
final class GroupHover {
    var headID: UUID?
}

/// A row of a group, which draws its part of the frame around the group under the mouse.
private final class GroupRowView: HoverRowView {
    enum Part {
        case single, top, middle, bottom

        /// The frame's line is 1.5 from the row's edge, and as far from the tabs as on the sides.
        var padding: RowPadding {
            switch self {
            case .single: RowPadding(top: 5, bottom: 5)
            case .top: RowPadding(top: 5, bottom: 0)
            case .middle: RowPadding()
            case .bottom: RowPadding(top: 0, bottom: 5)
            }
        }
    }

    let headID: UUID
    let hover: GroupHover
    private let part: () -> Part

    init(headID: UUID, hover: GroupHover, part: @escaping () -> Part) {
        self.headID = headID
        self.hover = hover
        self.part = part
        super.init(padding: { part().padding })
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        setGroupHovered(true)
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        if hover.headID == headID { setGroupHovered(false) }
    }

    private func setGroupHovered(_ isHovered: Bool) {
        hover.headID = isHovered ? headID : nil
        // The other rows of the group draw their part of the frame too.
        (superview as? NSTableView)?.enumerateAvailableRowViews { rowView, _ in
            if rowView is GroupRowView { rowView.needsDisplay = true }
        }
    }

    override func drawBackground(in dirtyRect: NSRect) {
        super.drawBackground(in: dirtyRect)
        guard hover.headID == headID else { return }
        let rect = bounds.insetBy(dx: 5.5, dy: 0)
        let radius: CGFloat = 8
        let top = rect.minY + 1.5
        let bottom = rect.maxY - 1.5
        let path = NSBezierPath()
        switch part() {
        case .single:
            path.appendRoundedRect(NSRect(x: rect.minX, y: top, width: rect.width, height: bottom - top), xRadius: radius, yRadius: radius)
        case .top:
            path.move(to: NSPoint(x: rect.minX, y: rect.maxY))
            path.appendArc(from: NSPoint(x: rect.minX, y: top), to: NSPoint(x: rect.maxX, y: top), radius: radius)
            path.appendArc(from: NSPoint(x: rect.maxX, y: top), to: NSPoint(x: rect.maxX, y: rect.maxY), radius: radius)
            path.line(to: NSPoint(x: rect.maxX, y: rect.maxY))
        case .middle:
            path.move(to: NSPoint(x: rect.minX, y: rect.minY))
            path.line(to: NSPoint(x: rect.minX, y: rect.maxY))
            path.move(to: NSPoint(x: rect.maxX, y: rect.minY))
            path.line(to: NSPoint(x: rect.maxX, y: rect.maxY))
        case .bottom:
            path.move(to: NSPoint(x: rect.minX, y: rect.minY))
            path.appendArc(from: NSPoint(x: rect.minX, y: bottom), to: NSPoint(x: rect.maxX, y: bottom), radius: radius)
            path.appendArc(from: NSPoint(x: rect.maxX, y: bottom), to: NSPoint(x: rect.maxX, y: rect.minY), radius: radius)
            path.line(to: NSPoint(x: rect.maxX, y: rect.minY))
        }
        NSColor.labelColor.withAlphaComponent(0.18).setStroke()
        path.lineWidth = 1
        path.stroke()
    }
}
