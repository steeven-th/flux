import SwiftUI

struct SidebarView: View {
    @Bindable var state: BrowserState
    let showCommandBar: (CommandBarModel.Target) -> Void
    @State private var width: CGFloat = 0
    @State private var recentFiles = RecentFilesPresenter()
    @State private var isHovered = false
    @State private var swipe: SpaceSwipe

    init(state: BrowserState, showCommandBar: @escaping (CommandBarModel.Target) -> Void) {
        self.state = state
        self.showCommandBar = showCommandBar
        _swipe = State(initialValue: SpaceSwipe(state: state))
    }

    private func pinnedCount(in spaceID: UUID?) -> Int {
        _ = state.sidebarRevision
        return state.entries(in: .pinned, parentID: nil, spaceID: spaceID).count
    }

    var body: some View {
        VStack(spacing: 6) {
            SidebarHeader(state: state)
            ZStack {
                if state.isLibraryShown {
                    LibraryView(state: state)
                        .transition(.move(edge: .trailing))
                } else {
                    content
                        .transition(.move(edge: .leading))
                }
            }
            .animation(.easeInOut(duration: 0.25), value: state.isLibraryShown)
        }
        .padding(.horizontal, 12)
        .padding(.top, 2)
        .padding(.bottom, 12)
        .onHover { isHovered = $0 }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 12) {
            // While swiping, the next or previous space comes in beside the selected one.
            SpaceSlider(swipe: swipe) { spaceID in AnyView(spaceContent(spaceID)) }

            SpaceBar(state: state, recentFiles: recentFiles)
        }
        .animation(.easeOut(duration: 0.2), value: state.miniPlayerTabs.isEmpty)
    }

    /// What changes with the space, which slides away when swiping to another one. `spaceID` is
    /// another space than the selected one, coming in, which can't be used yet.
    private func spaceContent(_ spaceID: UUID?) -> some View {
        let pinnedCount = pinnedCount(in: spaceID)
        return VStack(alignment: .leading, spacing: 12) {
            AddressBar(state: state, isSidebarHovered: spaceID == nil && isHovered, showCommandBar: {
                showCommandBar(.selectedTab)
            }, spaceID: spaceID)

            // The grid gets the width of the column it sits in, like the address bar, and can't
            // widen it.
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: PinnedGrid.height(for: pinnedCount, width: width, tileHeight: state.pinnedTileSize.tileHeight))
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .background {
                    if pinnedCount == 0 { EmptyPinnedTile() }
                }
                .overlay(alignment: .topLeading) {
                    PinnedGrid(state: state, width: width, spaceID: spaceID)
                        .frame(width: width, height: PinnedGrid.height(for: pinnedCount, width: width, tileHeight: state.pinnedTileSize.tileHeight))
                }

            SidebarDivider()

            tabs(spaceID)
        }
    }

    /// The same views for the space coming in, so they stay as they are once it's selected.
    private func tabs(_ spaceID: UUID?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SidebarOutline(state: state, onNewTab: { showCommandBar(.newTab) }, spaceID: spaceID)
            if spaceID == nil {
                PasswordExportCard(state: state)
                ImportedExtensionsCard(state: state)
            }

            if spaceID == nil, !state.miniPlayerTabs.isEmpty {
                MiniPlayerStack(state: state)
                    .opacity(recentFiles.isShown ? 0 : 1)
                    .allowsHitTesting(!recentFiles.isShown)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        // The latest files rise over the bottom of the tabs, right above the space bar, and push
        // the player up. Between them, the player would grow under the pointer on its way to
        // the files.
        .overlay(alignment: .bottom) {
            if spaceID == nil, recentFiles.isShown {
                VStack(spacing: 12) {
                    if !state.miniPlayerTabs.isEmpty {
                        MiniPlayerStack(state: state)
                    }
                    RecentFilesCard(state: state, presenter: recentFiles)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.18), value: recentFiles.isShown)
    }
}

/// The selected space's tint behind the whole window, sidebar and page margins included.
struct SpaceBackground: View {
    let state: BrowserState

    var body: some View {
        // A gradient can't morph into another one, so switching spaces fades between them.
        ZStack {
            SpaceTint(theme: state.selectedSpace.theme)
                .id(state.selectedSpace.id)
                .transition(.opacity)
        }
        .animation(.easeInOut(duration: 0.25), value: state.selectedSpace.id)
        .ignoresSafeArea()
    }
}
