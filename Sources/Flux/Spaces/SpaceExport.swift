import AppKit
import UniformTypeIdentifiers

extension UTType {
    static let fluxSpaces = UTType(exportedAs: "com.flux-browser.spaces", conformingTo: .json)
}

/// Spaces saved to a `.fluxspaces` file: their look, pinned tabs and favorites. Nothing of their
/// profile goes in it, no history, password or sign-in, and no tab of Today.
/// The file names its parts as Arc does, and the browsers that followed it, so that theirs can read
/// it: Flux's pinned tabs are Arc's favorites, and Flux's favorites are Arc's pinned tabs.
struct SpaceExport: Codable {
    static let currentVersion = 1

    var version = Self.currentVersion
    var spaces: [Space] = []
    /// A folder shared on its own, by a link.
    var folder: Item?

    struct Space: Codable {
        var name: String
        var icon: String?
        var theme: SpaceTheme
        /// The icons at the top of the sidebar, Flux's pinned tabs.
        var favorites: [Item]
        /// The tabs kept below them, with their folders, Flux's favorites.
        var pinned: [Item]
    }

    struct Item: Codable {
        enum Kind: String, Codable {
            case tab, folder, liveFolder, split
        }

        var kind: Kind
        /// The page's title for a tab, the folder's name for a folder.
        var title: String
        /// The name the user gave the tab.
        var name: String?
        var url: String?
        /// The tab's icon, a small PNG in base64, as the profile the spaces come in has none.
        var icon: String?
        /// A folder's items, or a split's tabs.
        var items: [Item]?
        var source: LiveSource?
        var isVertical: Bool?
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }

    static func decoded(from data: Data) throws -> SpaceExport {
        let export = try JSONDecoder().decode(SpaceExport.self, from: data)
        guard export.version <= currentVersion else { throw ExportError.newerVersion }
        return export.keepingWebPagesOnly()
    }

    /// The file or the link may come from someone else: only web pages become tabs.
    private func keepingWebPagesOnly() -> SpaceExport {
        func isWebPage(_ address: String?) -> Bool {
            guard let scheme = address.flatMap(URL.init(string:))?.scheme?.lowercased() else { return false }
            return scheme == "https" || scheme == "http"
        }
        func filter(_ items: [Item]) -> [Item] {
            items.compactMap { item in
                var item = item
                switch item.kind {
                case .tab:
                    return isWebPage(item.url) ? item : nil
                case .liveFolder:
                    guard let source = item.source, source.kind != .feed || isWebPage(source.value) else { return nil }
                    return item
                case .folder, .split:
                    item.items = filter(item.items ?? [])
                    return item
                }
            }
        }
        var export = self
        for index in export.spaces.indices {
            export.spaces[index].favorites = filter(export.spaces[index].favorites)
            export.spaces[index].pinned = filter(export.spaces[index].pinned)
        }
        export.folder = export.folder.flatMap { filter([$0]).first }
        return export
    }

    /// For a link, which gets long quickly: the tabs get their icons once their page loads.
    func withoutIcons() -> SpaceExport {
        func strip(_ items: [Item]) -> [Item] {
            items.map { item in
                var item = item
                item.icon = nil
                item.items = item.items.map(strip)
                return item
            }
        }
        var export = self
        for index in export.spaces.indices {
            export.spaces[index].favorites = strip(export.spaces[index].favorites)
            export.spaces[index].pinned = strip(export.spaces[index].pinned)
        }
        export.folder = export.folder.map { strip([$0])[0] }
        return export
    }

    enum ExportError: LocalizedError {
        case newerVersion

        var errorDescription: String? {
            String(localized: "These spaces come from a newer version of Flux. Update Flux to add them.")
        }
    }
}

/// The icons of the tabs, for the importer to keep.
struct ExportedIcons: SiteIcons {
    private var images: [String: NSImage] = [:]

    init(_ items: [SpaceExport.Item]) {
        collect(items)
    }

    private mutating func collect(_ items: [SpaceExport.Item]) {
        for item in items {
            if let url = item.url, let icon = item.icon, let data = Data(base64Encoded: icon), let image = NSImage(data: data) {
                images[url] = image
            }
            collect(item.items ?? [])
        }
    }

    func image(for url: String) -> NSImage? {
        images[url]
    }

    func close() {}
}

extension SpaceExport.Item {
    /// As another browser's item, for the importer.
    var imported: ImportedItem {
        switch kind {
        case .tab:
            .tab(ImportedTab(title: title, url: url ?? "", customTitle: name))
        case .folder:
            .folder(title: title, items: (items ?? []).map(\.imported))
        case .liveFolder:
            source.map { .liveFolder(title: title, source: $0) } ?? .folder(title: title, items: [])
        case .split:
            .split(tabs: (items ?? []).flatMap(\.imported.tabs), shares: (items ?? []).map { _ in nil }, isVertical: isVertical ?? false)
        }
    }
}

@MainActor
extension BrowserState {
    func export(_ spaceIDs: Set<UUID>) -> SpaceExport {
        SpaceExport(spaces: spaces.filter { spaceIDs.contains($0.id) }.map { space in
            SpaceExport.Space(
                name: space.name, icon: space.icon, theme: space.theme,
                favorites: exportedItems(in: .pinned, parentID: nil, spaceID: space.id),
                pinned: exportedItems(in: .favorites, parentID: nil, spaceID: space.id)
            )
        })
    }

    /// A live folder's tabs come back from its source.
    func exported(_ folder: Folder) -> SpaceExport.Item {
        if var source = folder.liveSource {
            source.dismissed = []
            return SpaceExport.Item(kind: .liveFolder, title: folder.title, source: source)
        }
        return SpaceExport.Item(kind: .folder, title: folder.title, items: exportedItems(in: .favorites, parentID: folder.id, spaceID: folder.spaceID))
    }

    private func exportedItems(in section: SidebarNode.Section, parentID: UUID?, spaceID: UUID) -> [SpaceExport.Item] {
        entries(in: section, parentID: parentID, spaceID: spaceID).map { entry in
            switch entry {
            case .tab(let tab):
                return exportedItem(tab)
            case .folder(let folder):
                return exported(folder)
            case .split(let split):
                return SpaceExport.Item(kind: .split, title: "", items: panes(of: split).map(exportedItem), isVertical: split.isVertical)
            }
        }
    }

    /// A kept tab goes with the page it was kept on, not the one it's on now.
    private func exportedItem(_ tab: Tab) -> SpaceExport.Item {
        SpaceExport.Item(
            kind: .tab, title: tab.title, name: tab.customTitle, url: tab.node.originalURL ?? tab.url,
            icon: tab.favicon?.pngData(side: 32)?.base64EncodedString()
        )
    }
}

/// File > Export Spaces… and File > Import Spaces….
@MainActor
enum SpaceExportPanel {
    static func export(_ spaceIDs: Set<UUID>? = nil, from state: BrowserState) {
        let chooser = SpaceChooser(spaces: state.spaces, chosen: spaceIDs ?? Set(state.spaces.map(\.id)))
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.fluxSpaces]
        panel.nameFieldStringValue = chooser.chosen.count == 1
            ? state.spaces.first { chooser.chosen.contains($0.id) }?.name ?? "Spaces"
            : String(localized: "Flux Spaces")
        panel.message = String(localized: "Pinned tabs, favorites and how each space looks. History, passwords and sign-ins stay in Flux.")
        panel.accessoryView = chooser.view
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try state.export(chooser.chosen).encoded().write(to: url, options: .atomic)
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    static func chooseFileToImport(into state: BrowserState) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.fluxSpaces]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        importFile(at: url, into: state)
    }

    /// Asks first, as the file may come from someone else.
    static func importFile(at url: URL, into state: BrowserState) {
        let export: SpaceExport
        do {
            export = try SpaceExport.decoded(from: Data(contentsOf: url))
        } catch {
            let alert = NSAlert()
            alert.messageText = String(localized: "These spaces can't be added.")
            alert.informativeText = (error as? LocalizedError)?.errorDescription
                ?? String(localized: "The file isn't a Flux spaces file, or it is damaged.")
            alert.runModal()
            return
        }
        confirm(export, into: state)
    }

    static func confirm(_ export: SpaceExport, into state: BrowserState) {
        guard !export.spaces.isEmpty else { return }
        let alert = NSAlert()
        alert.messageText = String(localized: "Add \(export.spaces.count) spaces to Flux?")
        alert.informativeText = export.spaces.map(\.name).formatted(.list(type: .and))
            + "\n\n" + String(localized: "Each one comes as a new space, with its pinned tabs and favorites, and a profile of its own.")
        alert.addButton(withTitle: String(localized: "Add Spaces"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        state.addSpaces(from: export)
    }
}

/// The spaces to export, as checkboxes under the save panel.
@MainActor
private final class SpaceChooser: NSObject {
    private(set) var chosen: Set<UUID>
    private let spaces: [Space]
    let view: NSView

    init(spaces: [Space], chosen: Set<UUID>) {
        self.spaces = spaces
        self.chosen = chosen
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.edgeInsets = NSEdgeInsets(top: 12, left: 20, bottom: 12, right: 20)
        view = stack
        super.init()
        for (index, space) in spaces.enumerated() {
            let title = [space.icon, space.name].compactMap { $0 }.joined(separator: " ")
            let box = NSButton(checkboxWithTitle: title, target: self, action: #selector(toggle(_:)))
            box.tag = index
            box.state = chosen.contains(space.id) ? .on : .off
            stack.addArrangedSubview(box)
        }
    }

    @objc private func toggle(_ sender: NSButton) {
        let id = spaces[sender.tag].id
        if sender.state == .on { chosen.insert(id) } else { chosen.remove(id) }
    }
}

private extension NSImage {
    /// Drawn at `side` points square, whatever size the site gave.
    func pngData(side: Int) -> Data? {
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ), let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        NSGraphicsContext.restoreGraphicsState()
        return bitmap.representation(using: .png, properties: [:])
    }
}
