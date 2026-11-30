import Foundation
import Observation
import os

@MainActor
@Observable
final class BrowserState {
    static let spaceColors = ["#F97316", "#3B82F6", "#22C55E", "#A855F7", "#EC4899", "#EAB308", "#14B8A6", "#EF4444"]
    private static let selectedSpaceKey = "selectedSpaceID"
    private static let windowsKey = "windows"
    private static let confirmsTabRemovalKey = "confirmsTabRemoval"
    private static let searchEngineKey = "searchEngine"
    private static let sidebarWidthKey = "sidebarWidth"
    private static let sidebarCollapsedKey = "sidebarCollapsed"
    private static let warnsBeforeQuittingKey = "warnsBeforeQuitting"
    private static let fullScreenKey = "windowFullScreen"
    private static let asksWhereToSaveKey = "asksWhereToSaveDownloads"
    /// Replaced by Chromium's own list of pinned extensions. Read once to copy it there.
    private static let unpinnedExtensionsKey = "unpinnedExtensions"
    private static let pinnedExtensionsMigratedKey = "pinnedExtensionsMigrated"
    private static let collapsedSectionsKey = "collapsedSections"
    private static let developerSitesKey = "developerSites"
    private static let developerSitesOffKey = "developerSitesOff"
    private static let devToolsOrderKey = "devToolsOrder"
    private static let devToolsShownKey = "devToolsShown"
    private static let translationProviderKey = "translationProvider"
    private static let translatedCharactersKey = "translatedCharacters"
    private static let importedExtensionsKey = "importedExtensions"
    private static let importedExtensionsCardHiddenKey = "importedExtensionsCardHidden"
    private static let passwordExportKey = "passwordExport"
    private static let tabSleepDelayKey = "tabSleepDelay"
    private static let spaceBarLayoutKey = "spaceBarLayout"
    private static let sidebarSideKey = "sidebarSide"
    private static let sidebarDensityKey = "sidebarDensity"
    private static let pageStyleKey = "pageStyle"
    private static let pinnedTileSizeKey = "pinnedTileSize"
    private static let blocksContentKey = "blocksContent"
    private static let archiveDelayKey = "archiveDelay"
    private static let linkTargetsOpenPeekKey = "linkTargetsOpenPeek"
    private static let shiftClickOpensPeekKey = "shiftClickOpensPeek"
    private static let groupsOpenedTabsKey = "groupsOpenedTabs"
    private static let globalTilesKey = "globalPinnedTiles"
    private static let outsideLinksOpenLittleWindowKey = "outsideLinksOpenLittleWindow"
    private static let linkSourceAppsKey = "linkSourceApps"
    /// Archived tabs are kept this long. The pages stay in the history after that.
    private static let archiveLifetime: TimeInterval = 30 * 86_400
    private static let logger = Logger(subsystem: "com.flux-browser.Flux", category: "storage")

    /// Shared with the other windows.
    @ObservationIgnored let store: BrowserStore
    private(set) var spaces: [Space] {
        get { store.spaces }
        set { store.spaces = newValue }
    }
    private(set) var tabs: [Tab] {
        get { store.tabs }
        set { store.tabs = newValue }
    }
    private(set) var folders: [Folder] {
        get { store.folders }
        set { store.folders = newValue }
    }
    private(set) var splits: [Split] {
        get { store.splits }
        set { store.splits = newValue }
    }
    /// Bumped whenever the sidebar's structure changes: items added, removed or moved.
    private(set) var sidebarRevision: Int {
        get { store.sidebarRevision }
        set { store.sidebarRevision = newValue }
    }
    /// Bumped when the archive changes, since it is read from the database.
    private(set) var archiveRevision: Int {
        get { store.archiveRevision }
        set { store.archiveRevision = newValue }
    }
    var isArchiveShown = false
    /// A tab being dragged from the sidebar, which can be dropped on the pages to split them, in
    /// this window or another one.
    var draggedTab: Tab? {
        get { store.draggedTab }
        set { store.draggedTab = newValue }
    }
    /// Set while this window takes a tab, dropped on it or handed over by another window, so
    /// selecting it doesn't send it back.
    private var isTakingTab = false
    /// Downloads and media, shown in place of the sidebar.
    var isLibraryShown = false
    /// Bumped when a setting read from the database changes, for views showing it.
    private(set) var settingsRevision: Int {
        get { store.settingsRevision }
        set { store.settingsRevision = newValue }
    }
    /// A page opened from a link, shown over the selected tab.
    private(set) var peek: Peek?
    private var archiveTimer: Timer? {
        get { store.archiveTimer }
        set { store.archiveTimer = newValue }
    }
    private var scrollTimer: Timer? {
        get { store.scrollTimer }
        set { store.scrollTimer = newValue }
    }
    private var liveFolderTimer: Timer? {
        get { store.liveFolderTimer }
        set { store.liveFolderTimer = newValue }
    }
    private var sleepTimer: Timer? {
        get { store.sleepTimer }
        set { store.sleepTimer = newValue }
    }
    /// Each space's selected tab in this window. The first window's are saved in the space records
    /// as well.
    private var selectedTabIDs: [UUID: UUID] = [:]
    var selectedSpaceID: UUID {
        willSet { selectedTab?.saveScrollPosition() }
        didSet {
            profiles[selectedSpaceID]?.load()
            saveWindows()
        }
    }
    /// Windows open when Flux last quit, after the first, for the app to open again.
    @ObservationIgnored private(set) var windowsToRestore: [SavedWindow] = []
    /// Brings this window to the front, when another one selects a tab it shows.
    @ObservationIgnored var onShowWindow: (() -> Void)?
    /// A new window shows no tab until one is chosen, as in Arc. Its command bar would lose the
    /// keyboard to the page otherwise.
    private var showsChosenTabsOnly = false

    /// What a window shows, saved so every window opens again where it was.
    struct SavedWindow: Codable {
        var spaceID: UUID
        var selectedTabIDs: [UUID: UUID]
    }

    @ObservationIgnored private let appDatabase: AppDatabase
    private var spaceRecords: [UUID: SpaceRecord] {
        get { store.spaceRecords }
        set { store.spaceRecords = newValue }
    }
    private var profiles: [UUID: FLXProfile] {
        get { store.profiles }
        set { store.profiles = newValue }
    }
    private var profileDatabases: [UUID: ProfileDatabase] {
        get { store.profileDatabases }
        set { store.profileDatabases = newValue }
    }
    private var extensionLists: [UUID: ExtensionList] {
        get { store.extensionLists }
        set { store.extensionLists = newValue }
    }
    private var faviconCaches: [UUID: FaviconCache] {
        get { store.faviconCaches }
        set { store.faviconCaches = newValue }
    }
    private var histories: [UUID: ChromiumHistory] {
        get { store.histories }
        set { store.histories = newValue }
    }
    private var passwordManagers: [UUID: ChromiumPasswordManager] {
        get { store.passwordManagers }
        set { store.passwordManagers = newValue }
    }
    /// By profile folder: spaces sharing a profile share its downloads.
    private var downloadLists: [String: DownloadList] {
        get { store.downloadLists }
        set { store.downloadLists = newValue }
    }
    private var media: MediaLibrary? {
        get { store.media }
        set { store.media = newValue }
    }

    init(appDatabase: AppDatabase) throws {
        self.appDatabase = appDatabase
        store = BrowserStore()
        var records = try appDatabase.spaces()
        if records.isEmpty {
            // The welcome window creates the first space, so this only happens if it was skipped.
            records = [try Self.createFirstSpace(name: String(localized: "Personal"), icon: nil, color: Self.spaceColors[0], in: appDatabase)]
        }
        FLXProfile.languagesProvider = { _ in Self.systemLanguageList }
        let savedWindows = (try appDatabase.setting(Self.windowsKey))
            .flatMap { try? JSONDecoder().decode([SavedWindow].self, from: Data($0.utf8)) }?
            .filter { window in records.contains { $0.id == window.spaceID } } ?? []
        let oldSelection = try appDatabase.setting(Self.selectedSpaceKey).flatMap(UUID.init(uuidString:))
        let savedSelection = savedWindows.first?.spaceID ?? oldSelection
        selectedSpaceID = records.first { $0.id == savedSelection }?.id ?? records[0].id

        for record in records {
            try open(record)
        }
        shareGlobalTileFavicons()
        if let first = savedWindows.first { selectedTabIDs.merge(first.selectedTabIDs) { _, saved in saved } }
        windowsToRestore = Array(savedWindows.dropFirst())
        store.windows = [self]
        // Other spaces' profiles load when first shown.
        profiles[selectedSpaceID]?.load()
        linkRules = try appDatabase.linkRules()
        ToolbarActionRunner.shared.onSidePanel = { [weak self] page, url in
            self?.tabs.first { $0.isLoaded && $0.browserView === page }?.showSidePanel(url)
        }
        PageTranslator.shared.configure(translationProvider)
        PageTranslator.shared.onCharactersSent = { [weak self] count in self?.recordTranslatedCharacters(count) }
    }

    /// Another window, over the same spaces and tabs. `isNew` for a window opened rather than
    /// restored.
    init(sharing other: BrowserState, showing saved: SavedWindow, isNew: Bool = false) {
        appDatabase = other.appDatabase
        store = other.store
        selectedSpaceID = saved.spaceID
        selectedTabIDs = saved.selectedTabIDs
        showsChosenTabsOnly = isNew
        store.windows.append(self)
        profiles[selectedSpaceID]?.load()
        saveWindows()
    }

    /// A private window. Private windows share one space, with a profile in memory, until the
    /// last one closes.
    init(privateSharing other: BrowserState) {
        appDatabase = other.appDatabase
        let store = BrowserStore.privateStore ?? Self.makePrivateStore()
        BrowserStore.privateStore = store
        self.store = store
        selectedSpaceID = store.spaces[0].id
        showsChosenTabsOnly = true
        store.windows.append(self)
        profiles[selectedSpaceID]?.load()
    }

    /// No database, no history, no extensions, no downloads list: nothing goes to disk.
    private static func makePrivateStore() -> BrowserStore {
        let store = BrowserStore(isPrivate: true)
        let record = SpaceRecord(
            id: UUID(), name: String(localized: "Private Browsing"), icon: nil, color: "#48484A",
            position: FractionalIndex.between(nil, nil), profileFolder: "", selectedTabID: nil, createdAt: Date()
        )
        store.spaces = [Space(record: record)]
        store.spaceRecords[record.id] = record
        store.profiles[record.id] = FLXProfile.privateBrowsing()
        store.faviconCaches[record.id] = FaviconCache(profileFolder: nil)
        return store
    }

    var isPrivate: Bool {
        store.isPrivate
    }

    /// The window closed. Its tabs stay in their spaces. The last private window takes its pages
    /// with it, and with them the private session.
    func closeWindow() {
        closePeek()
        store.windows.removeAll { $0 === self }
        if isPrivate, store.windows.isEmpty {
            tabs.forEach { $0.close() }
            tabs = []
        }
        saveWindows()
    }

    private func saveWindows() {
        guard !isPrivate else { return }
        let saved = store.windows.map { SavedWindow(spaceID: $0.selectedSpaceID, selectedTabIDs: $0.selectedTabIDs) }
        let json = (try? JSONEncoder().encode(saved)).flatMap { String(data: $0, encoding: .utf8) }
        save { try appDatabase.setSetting(Self.windowsKey, to: json) }
    }

    static func createFirstSpace(
        name: String, icon: String?, color: String, theme: SpaceTheme? = nil, in database: AppDatabase
    ) throws -> SpaceRecord {
        let id = UUID()
        let record = SpaceRecord(
            id: id, name: name, icon: icon, color: theme?.color ?? color, theme: theme?.json,
            position: FractionalIndex.between(nil, nil), profileFolder: "Profile \(id.uuidString)",
            selectedTabID: nil, createdAt: Date()
        )
        try database.save(record)
        return record
    }

    private func open(_ record: SpaceRecord) throws {
        let space = Space(record: record)
        let database = try ProfileDatabase(profileFolder: space.profileFolder)
        let profile = FLXProfile(atPath: space.profileFolder.path)
        profile.actionChangeHandler = {
            NotificationCenter.default.post(name: ExtensionButton.actionsDidChange, object: nil)
        }
        spaces.append(space)
        spaceRecords[space.id] = record
        selectedTabIDs[space.id] = record.selectedTabID
        profiles[space.id] = profile
        profileDatabases[space.id] = database
        let extensionList = ExtensionList(profile: profile, profileFolder: space.profileFolder)
        // Through the store, since the window opening the space may close before it.
        extensionList.onInstall = { [weak store] item in
            // Once for the profile, though each of its spaces has a list.
            let folder = space.profileFolder.standardizedFileURL
            guard let store, store.spaces.first(where: { $0.profileFolder.standardizedFileURL == folder })?.id == space.id else { return }
            store.onExtensionInstall?(item, space.id)
        }
        if (try? appDatabase.setting(Self.pinnedExtensionsMigratedKey(forProfile: space.profileFolder))) == nil {
            extensionList.unpinnedBeforeMigration = loadSet(key: Self.unpinnedExtensionsKey, profile: space.profileFolder)
            extensionList.onMigration = { [weak self] in
                guard let self else { return }
                save {
                    try self.appDatabase.setSetting(Self.pinnedExtensionsMigratedKey(forProfile: space.profileFolder), to: "true")
                    try self.appDatabase.setSetting("\(Self.unpinnedExtensionsKey) \(space.profileFolder.lastPathComponent)", to: nil)
                }
            }
        }
        extensionLists[space.id] = extensionList
        faviconCaches[space.id] = FaviconCache(profileFolder: space.profileFolder)
        histories[space.id] = ChromiumHistory(profileFolder: space.profileFolder)
        passwordManagers[space.id] = ChromiumPasswordManager(profile: profile)
        if downloadLists[profile.path] == nil {
            let list = DownloadList(profile: profile, database: database)
            list.onRemove = { [weak self] url in self?.mediaLibrary.hide(url) }
            downloadLists[profile.path] = list
        }
        profile.asksWhereToSaveDownloads = asksWhereToSaveDownloads(forProfile: space.profileFolder)
        profile.blocksContent = blocksContent
        // Chromium's translation needs Google keys Flux doesn't have, so its offers would lead
        // nowhere.
        profile.setPreference("translate.enabled", boolValue: false)

        let nodes = try database.nodes(in: space.id)
        for node in nodes {
            switch node.kind {
            case .tab: tabs.append(makeTab(node))
            case .folder: folders.append(Folder(node: node))
            case .split: splits.append(Split(node: node))
            }
        }
        for split in splits where split.spaceID == space.id {
            dissolveIfNeeded(split)
        }
        addGlobalTiles(to: space.id)
    }

    private func makeTab(_ node: SidebarNode, page: FLXBrowserView? = nil) -> Tab {
        let tab = Tab(node: node, profile: profiles[node.spaceID]!, favicons: faviconCaches[node.spaceID]!, page: page)
        // Through the store, since the window making the tab may close before it.
        tab.onChange = { [weak store] tab in
            guard let window = store?.windows.first else { return }
            window.save { try window.profileDatabases[tab.spaceID]?.save(tab.node) }
        }
        tab.onOpenPage = { [weak store] opener, page, disposition in
            guard let store, let window = store.windows.first(where: { $0.shownTabs.contains { $0 === opener } }) ?? store.windows.first else { return }
            window.open(page, from: opener, disposition: disposition)
        }
        tab.onRequestShow = { [weak store] tab in
            guard let window = store?.windows.first else { return }
            window.show(tab)
            window.onShowWindow?()
        }
        // A pinned tab or a favorite pointing at a file stays, to download it again.
        tab.onDownloadOnly = { [weak store] tab in
            guard !tab.isKept else { return }
            store?.windows.first?.discard(tab)
        }
        return tab
    }

    /// A new space gets a profile of its own, so nothing is shared with other spaces, unless it is
    /// to share another space's.
    @discardableResult
    func createSpace(
        name: String, icon: String?, color: String, theme: SpaceTheme? = nil, sharingProfileOf other: UUID? = nil,
        preparingProfile prepare: ((URL) -> Void)? = nil
    ) -> UUID {
        let id = UUID()
        guard !isPrivate else { return selectedSpaceID }
        let lastPosition = spaces.last.flatMap { spaceRecords[$0.id]?.position }
        let record = SpaceRecord(
            id: id, name: name, icon: icon, color: theme?.color ?? color, theme: theme?.json,
            position: FractionalIndex.between(lastPosition, nil),
            profileFolder: other.flatMap { spaceRecords[$0]?.profileFolder } ?? "Profile \(id.uuidString)",
            selectedTabID: nil, createdAt: Date()
        )
        save { try appDatabase.save(record) }
        // Before Chromium opens the profile, which it does as soon as the space opens.
        if other == nil { prepare?(AppPaths.profileFolder(named: record.profileFolder)) }
        save { try open(record) }
        shareGlobalTileFavicons()
        selectedSpaceID = id
        return id
    }

    func updateSpace(_ id: UUID, name: String, icon: String?, theme: SpaceTheme) {
        guard !isPrivate, var record = spaceRecords[id], let index = spaces.firstIndex(where: { $0.id == id }) else { return }
        record.name = name
        record.icon = icon
        record.color = theme.color
        record.theme = theme.json
        spaceRecords[id] = record
        spaces[index] = Space(record: record)
        save { try appDatabase.save(record) }
    }

    /// Shows a theme on a space while it's being customized, without keeping it.
    func previewTheme(_ theme: SpaceTheme, of id: UUID) {
        guard let index = spaces.firstIndex(where: { $0.id == id }), spaces[index].theme != theme else { return }
        spaces[index].theme = theme
    }

    /// True when no other space uses this space's profile, so deleting the space deletes the
    /// profile's sign-ins, passwords and extensions too.
    func ownsProfile(_ id: UUID) -> Bool {
        guard let folder = spaceRecords[id]?.profileFolder else { return false }
        return !spaceRecords.values.contains { $0.id != id && $0.profileFolder == folder }
    }

    func deleteSpace(_ id: UUID) {
        guard !isPrivate, spaces.count > 1, let record = spaceRecords[id] else { return }
        let ownsProfile = ownsProfile(id)
        let database = profileDatabases[id]

        for tab in tabs where tab.spaceID == id {
            tab.close()
        }
        tabs.removeAll { $0.spaceID == id }
        spaces.removeAll { $0.id == id }
        spaceRecords[id] = nil
        selectedTabIDs[id] = nil
        profiles[id] = nil
        profileDatabases[id] = nil
        extensionLists[id] = nil
        faviconCaches[id] = nil
        histories[id] = nil
        passwordManagers[id] = nil
        folders.removeAll { $0.spaceID == id }
        splits.removeAll { $0.spaceID == id }
        sidebarRevision += 1
        // The database removes them with the space.
        linkRules.removeAll { $0.spaceID == id }
        if selectedSpaceID == id {
            selectedSpaceID = spaces[0].id
        }

        save { try appDatabase.delete(record) }
        if ownsProfile {
            save { try appDatabase.scheduleDeletion(ofProfileFolder: record.profileFolder) }
        } else {
            save { try database?.deleteNodes(in: id) }
            save { try database?.clearArchive(in: id) }
        }
    }

    func selectSpace(at index: Int) {
        guard spaces.indices.contains(index) else { return }
        selectedSpaceID = spaces[index].id
    }

    var selectedSpace: Space {
        spaces.first { $0.id == selectedSpaceID } ?? spaces[0]
    }

    var selectedProfile: FLXProfile {
        profiles[selectedSpaceID]!
    }

    var extensionsInSelectedSpace: [InstalledExtension] {
        extensions(inSpace: selectedSpaceID)
    }

    func extensions(inSpace id: UUID) -> [InstalledExtension] {
        extensionLists[id]?.extensions ?? []
    }

    /// The tab a space shows once selected.
    func selectedTab(in spaceID: UUID) -> Tab? {
        guard spaceID != selectedSpaceID else { return selectedTab }
        return selectedTabIDs[spaceID].flatMap { id in tabs.first { $0.id == id } }
    }

    var tabsInSelectedSpace: [Tab] {
        tabs.filter { $0.spaceID == selectedSpaceID }
    }

    /// A page shows in one window at a time. Windows opened earlier keep a tab both selected, and
    /// a window without a selection shows the last tab no other window chose or shows before it.
    var selectedTab: Tab? {
        if let id = selectedTabIDs[selectedSpaceID], let tab = tabs.first(where: { $0.id == id }),
           !windowsBefore.contains(where: { $0.chosenTabs.contains { $0 === tab } }) {
            return tab
        }
        guard !showsChosenTabsOnly else { return nil }
        let elsewhere = otherWindows.flatMap(\.chosenTabs) + windowsBefore.flatMap(\.shownTabs)
        return tabsInSelectedSpace.last { tab in !elsewhere.contains { $0 === tab } }
    }

    private var otherWindows: [BrowserState] {
        store.windows.filter { $0 !== self }
    }

    private var windowsBefore: [BrowserState] {
        Array(store.windows.prefix { $0 !== self })
    }

    /// The tab this window chose, with its split's panes, without looking at other windows, so
    /// windows never wait on each other.
    private var chosenTabs: [Tab] {
        guard let id = selectedTabIDs[selectedSpaceID], let tab = tabs.first(where: { $0.id == id }) else { return [] }
        return split(of: tab).map(panes(of:)) ?? [tab]
    }

    /// The tabs every window shows.
    private var tabsShownInAnyWindow: [Tab] {
        store.windows.flatMap(\.shownTabs)
    }

    func isShownInAnyWindow(_ tab: Tab) -> Bool {
        tabsShownInAnyWindow.contains { $0 === tab }
    }

    /// Whether removing a pinned tab or a favorite asks first. On unless the user turned it off.
    var confirmsTabRemoval: Bool {
        get { (try? appDatabase.setting(Self.confirmsTabRemovalKey)) != "false" }
        set { save { try appDatabase.setSetting(Self.confirmsTabRemovalKey, to: newValue ? nil : "false") } }
    }

    /// Nil until the user resizes the sidebar.
    var sidebarWidth: CGFloat? {
        get { (try? appDatabase.setting(Self.sidebarWidthKey)).flatMap { Double($0) }.map { CGFloat($0) } }
        set { save { try appDatabase.setSetting(Self.sidebarWidthKey, to: newValue.map { String(Double($0)) }) } }
    }

    var isSidebarCollapsed: Bool {
        get { (try? appDatabase.setting(Self.sidebarCollapsedKey)) == "true" }
        set { save { try appDatabase.setSetting(Self.sidebarCollapsedKey, to: newValue ? "true" : nil) } }
    }

    var isWindowFullScreen: Bool {
        get { (try? appDatabase.setting(Self.fullScreenKey)) == "true" }
        set { save { try appDatabase.setSetting(Self.fullScreenKey, to: newValue ? "true" : nil) } }
    }

    var warnsBeforeQuitting: Bool {
        get { (try? appDatabase.setting(Self.warnsBeforeQuittingKey)) == "true" }
        set { save { try appDatabase.setSetting(Self.warnsBeforeQuittingKey, to: newValue ? "true" : nil) } }
    }

    /// The selected space's, since each profile has its own.
    var searchEngine: SearchEngine {
        searchEngine(forProfile: selectedSpace.profileFolder)
    }

    /// Profiles without a choice of their own use the engine chosen before engines were per
    /// profile, or Google.
    func searchEngine(forProfile folder: URL) -> SearchEngine {
        let own = try? appDatabase.setting(Self.searchEngineKey(forProfile: folder))
        return SearchEngine(setting: own ?? (try? appDatabase.setting(Self.searchEngineKey)))
    }

    func setSearchEngine(_ engine: SearchEngine, forProfile folder: URL) {
        save { try appDatabase.setSetting(Self.searchEngineKey(forProfile: folder), to: engine.id) }
    }

    private static func searchEngineKey(forProfile folder: URL) -> String {
        "\(searchEngineKey) \(folder.lastPathComponent)"
    }

    struct Profile: Identifiable {
        let folder: URL
        let spaces: [Space]

        var id: URL { folder }

        /// Profiles have no name of their own, they're named after their spaces.
        var name: String {
            spaces.map(\.name).joined(separator: ", ")
        }
    }

    /// For settings shown about a profile no space has shown yet.
    func loadProfile(_ folder: URL) {
        firstSpace(usingProfile: folder).flatMap { profiles[$0.id] }?.load()
    }

    func extensionList(forProfile folder: URL) -> ExtensionList? {
        firstSpace(usingProfile: folder).flatMap { extensionLists[$0.id] }
    }

    func passwordManager(forProfile folder: URL) -> ChromiumPasswordManager? {
        firstSpace(usingProfile: folder).flatMap { passwordManagers[$0.id] }
    }

    func spaces(sharingProfileOf spaceID: UUID) -> [Space] {
        guard let folder = spaces.first(where: { $0.id == spaceID })?.profileFolder.standardizedFileURL else { return [] }
        return spaces.filter { $0.profileFolder.standardizedFileURL == folder }
    }

    private func firstSpace(usingProfile folder: URL) -> Space? {
        spaces.first { $0.profileFolder.standardizedFileURL == folder.standardizedFileURL }
    }

    /// The profiles in use, in the order of their first space.
    var profilesInUse: [Profile] {
        var folders: [URL] = []
        var spacesByFolder: [URL: [Space]] = [:]
        for space in spaces {
            let folder = space.profileFolder.standardizedFileURL
            if spacesByFolder[folder] == nil { folders.append(folder) }
            spacesByFolder[folder, default: []].append(space)
        }
        return folders.map { Profile(folder: $0, spaces: spacesByFolder[$0] ?? []) }
    }

    /// A tab another window shows brings that window to the front instead, as in Arc.
    func select(_ tab: Tab) {
        if !isTakingTab, let other = otherWindows.first(where: { $0.shownTabs.contains { $0 === tab } }) {
            other.isTakingTab = true
            other.select(tab)
            other.isTakingTab = false
            other.onShowWindow?()
            return
        }
        showsChosenTabsOnly = false
        tab.setUnread(false)
        guard selectedTabIDs[tab.spaceID] != tab.id else { return }
        selectedTab?.saveScrollPosition()
        // Seen until now: a tab looked at for a long time is not inactive the moment it is left.
        for shown in shownTabs where shown !== tab { shown.markActive() }
        selectedTabIDs[tab.spaceID] = tab.id
        if !isPrivate, store.windows.first === self, var record = spaceRecords[tab.spaceID] {
            record.selectedTabID = tab.id
            spaceRecords[tab.spaceID] = record
            save { try appDatabase.save(record) }
        }
        tab.markActive()
        saveWindows()
    }

    /// The new tab can go right below a tab of Today, or at the end of the group of a tab it was
    /// opened from. Otherwise it goes to the top of Today, as in Arc.
    @discardableResult
    func newTab(
        url: String, in spaceID: UUID? = nil, page: FLXBrowserView? = nil, selecting: Bool = true,
        below neighbour: Tab? = nil, openedFrom opener: Tab? = nil
    ) -> Tab {
        let spaceID = spaceID ?? selectedSpaceID
        // Without a stored selection the last tab shows, which the new one is about to become.
        if !selecting, selectedTabIDs[spaceID].flatMap({ id in tabs.first { $0.id == id } }) == nil {
            selectedTabIDs[spaceID] = tabs.last { $0.spaceID == spaceID }?.id
        }
        let place = neighbour.flatMap(placement(below:)) ?? opener.flatMap(placement(inGroupOf:))
        let first = entries(in: .today, parentID: nil, spaceID: spaceID).first?.node.position
        let node = SidebarNode(
            id: UUID(), spaceID: spaceID, parentID: place?.parentID, kind: .tab, section: .today,
            position: place?.position ?? FractionalIndex.between(nil, first), title: "", url: url, originalURL: nil,
            isExpanded: true, lastActiveAt: Date(), createdAt: Date()
        )
        save { try profileDatabases[spaceID]?.save(node) }
        let tab = makeTab(node, page: page)
        tabs.append(tab)
        sidebarRevision += 1
        if selecting { select(tab) }
        return tab
    }

    /// Pinned tabs and favorites are only unloaded, like in Arc. Other tabs go away.
    func close(_ tab: Tab) {
        close(tab, removing: !tab.isKept)
    }

    /// Takes a kept tab out of the sidebar for good. A live folder's tab stays out when the folder
    /// updates.
    func remove(_ tab: Tab) {
        if let itemID = tab.node.liveItemID, let folder = liveFolder(of: tab), var source = folder.liveSource {
            source.dismiss(itemID)
            folder.setLiveSource(source)
            save { try profileDatabases[folder.spaceID]?.save(folder.node) }
        }
        close(tab, removing: true)
    }

    /// Takes out a tab that never showed a page, without archiving it.
    func discard(_ tab: Tab) {
        close(tab, removing: true, archiving: false)
    }

    /// Frees the page's memory. The tab stays in the sidebar and loads again when shown.
    func unload(_ tab: Tab) {
        close(tab, removing: false)
    }

    private func close(_ tab: Tab, removing: Bool, archiving: Bool = true) {
        let showing = store.windows.filter { $0.selectedTab === tab }
        let split = split(of: tab)
        let otherPanes = split.map(panes(of:))?.filter { $0 !== tab } ?? []
        if !removing {
            tab.unload()
        } else {
            if archiving, tab.node.section == .today {
                archive(tab)
            }
            if tab.node.globalTileID != nil { stopShowingInEverySpace(tab) }
            // Deleting the node would delete its group's with it.
            dissolveGroup(of: tab)
            tabs.removeAll { $0 === tab }
            tab.close()
            save { try profileDatabases[tab.spaceID]?.delete(nodeID: tab.id) }
            if let split { dissolveIfNeeded(split) }
            sidebarRevision += 1
        }
        for window in showing {
            window.selectTab(after: tab, otherPanes: removing ? otherPanes : [])
        }
    }

    /// Another pane of the split, if it stays, rather than another tab. Never one another window
    /// shows, or is taking.
    private func selectTab(after tab: Tab, otherPanes: [Tab], avoiding taken: [Tab] = []) {
        if let pane = otherPanes.first {
            select(pane)
            return
        }
        let elsewhere = otherWindows.flatMap(\.shownTabs) + taken
        let candidates = tabs.filter { candidate in
            candidate.spaceID == tab.spaceID && candidate !== tab && (candidate.isLoaded || !candidate.isKept)
                && !elsewhere.contains { $0 === candidate }
        }
        if let next = candidates.max(by: { ($0.node.lastActiveAt ?? .distantPast) < ($1.node.lastActiveAt ?? .distantPast) }) {
            select(next)
        } else {
            selectedTabIDs[tab.spaceID] = nil
            saveWindows()
        }
    }

    /// Whether ads and trackers are blocked, in every profile. A site can be an exception.
    var blocksContent: Bool {
        get {
            _ = settingsRevision
            return (try? appDatabase.setting(Self.blocksContentKey)) != "false"
        }
        set {
            save { try appDatabase.setSetting(Self.blocksContentKey, to: newValue ? nil : "false") }
            profiles.values.forEach { $0.blocksContent = newValue }
            settingsRevision += 1
        }
    }

    func blocksContent(on tab: Tab) -> Bool {
        _ = settingsRevision
        return tab.browserView.blocksContentOnSite
    }

    /// Takes effect as the page loads again.
    func setBlocksContent(_ blocks: Bool, on tab: Tab) {
        tab.browserView.blocksContentOnSite = blocks
        settingsRevision += 1
        tab.browserView.reload()
    }

    /// How the space bar shows spaces whose icons don't fit.
    enum SpaceBarLayout: String, CaseIterable, Identifiable {
        case dots, arrows, rows

        var id: Self { self }

        var name: LocalizedStringResource {
            switch self {
            case .dots: "Dots"
            case .arrows: "Arrows to scroll"
            case .rows: "Rows above the buttons"
            }
        }
    }

    var spaceBarLayout: SpaceBarLayout {
        get {
            _ = settingsRevision
            return (try? appDatabase.setting(Self.spaceBarLayoutKey)).flatMap(SpaceBarLayout.init) ?? .dots
        }
        set {
            save { try appDatabase.setSetting(Self.spaceBarLayoutKey, to: newValue == .dots ? nil : newValue.rawValue) }
            settingsRevision += 1
        }
    }

    var tabSleepDelay: TabSleepDelay {
        get {
            _ = settingsRevision
            return (try? appDatabase.setting(Self.tabSleepDelayKey)).flatMap(TabSleepDelay.init) ?? .standard
        }
        set {
            save { try appDatabase.setSetting(Self.tabSleepDelayKey, to: newValue == .standard ? nil : newValue.rawValue) }
            settingsRevision += 1
        }
    }

    enum SidebarSide: String, CaseIterable, Identifiable {
        case left, right

        var id: Self { self }

        var name: LocalizedStringResource {
            switch self {
            case .left: "Left"
            case .right: "Right"
            }
        }
    }

    enum SidebarDensity: String, CaseIterable, Identifiable {
        case compact, standard, spacious

        var id: Self { self }

        var name: LocalizedStringResource {
            switch self {
            case .compact: "Compact"
            case .standard: "Standard"
            case .spacious: "Spacious"
            }
        }

        var rowHeight: CGFloat {
            switch self {
            case .compact: 26
            case .standard: 30
            case .spacious: 34
            }
        }
    }

    enum PageStyle: String, CaseIterable, Identifiable {
        case card, edgeToEdge

        var id: Self { self }

        var name: LocalizedStringResource {
            switch self {
            case .card: "Card"
            case .edgeToEdge: "Edge to edge"
            }
        }
    }

    enum PinnedTileSize: String, CaseIterable, Identifiable {
        case small, medium, large

        var id: Self { self }

        var name: LocalizedStringResource {
            switch self {
            case .small: "Small"
            case .medium: "Medium"
            case .large: "Large"
            }
        }

        var tileHeight: CGFloat {
            switch self {
            case .small: 34
            case .medium: 42
            case .large: 52
            }
        }
    }

    var sidebarSide: SidebarSide {
        get { setting(Self.sidebarSideKey, default: .left) }
        set { setSetting(Self.sidebarSideKey, to: newValue, default: .left) }
    }

    var sidebarDensity: SidebarDensity {
        get { setting(Self.sidebarDensityKey, default: .standard) }
        set { setSetting(Self.sidebarDensityKey, to: newValue, default: .standard) }
    }

    var pageStyle: PageStyle {
        get { setting(Self.pageStyleKey, default: .card) }
        set { setSetting(Self.pageStyleKey, to: newValue, default: .card) }
    }

    var pinnedTileSize: PinnedTileSize {
        get { setting(Self.pinnedTileSizeKey, default: .medium) }
        set { setSetting(Self.pinnedTileSizeKey, to: newValue, default: .medium) }
    }

    private func setting<Value: RawRepresentable<String>>(_ key: String, default value: Value) -> Value {
        _ = settingsRevision
        return (try? appDatabase.setting(key)).flatMap(Value.init) ?? value
    }

    /// The default value isn't stored, so a later version can change it.
    private func setSetting<Value: RawRepresentable<String> & Equatable>(_ key: String, to value: Value, default: Value) {
        save { try appDatabase.setSetting(key, to: value == `default` ? nil : value.rawValue) }
        settingsRevision += 1
    }

    /// Chromium's memory saver only knows its own tab strip, where each of Flux's pages is the
    /// active tab of a window of its own: Flux unloads the pages left unseen itself.
    func startSleepingTabs() {
        sleepTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.sleepInactiveTabs() }
        }
    }

    private func sleepInactiveTabs() {
        let now = Date()
        let shown = tabsShownInAnyWindow
        let inactive = tabs.filter { tab in
            guard let interval = (tab.sleepDelay ?? tabSleepDelay).interval else { return false }
            return tab.isLoaded && tab.devTools == nil && !shown.contains { $0 === tab }
                && !tab.isPlayingAudio && tab.media?.isPlaying != true
                && (tab.node.lastActiveAt ?? tab.node.createdAt) < now.addingTimeInterval(-interval)
        }
        for tab in inactive {
            // A page playing a video keeps playing, even without sound. Chromium hears the rest,
            // audio a script made without putting it in the page or played in a frame included.
            tab.browserView.evaluateJavaScript(
                "String([...document.querySelectorAll('audio, video')].some(m => !m.paused && !m.ended))"
            ) { [weak self, weak tab] value in
                guard let self, let tab, value as? String != "true", tab.isLoaded, !tab.isPlayingAudio,
                      !self.tabsShownInAnyWindow.contains(where: { $0 === tab }) else { return }
                self.unload(tab)
            }
        }
    }

    /// Saves where the page shown is scrolled every few seconds. Pages answer asynchronously, so
    /// Flux can't ask them when it quits, or when it crashes.
    func startSavingScrollPositions() {
        scrollTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard NSApp.isActive else { return }
                self?.store.windows.forEach { $0.selectedTab?.saveScrollPosition() }
            }
        }
    }

    // Peek.

    /// Whether links opening a new tab, with a target or window.open, show in a Peek.
    var linkTargetsOpenPeek: Bool {
        get { (try? appDatabase.setting(Self.linkTargetsOpenPeekKey)) != "false" }
        set { save { try appDatabase.setSetting(Self.linkTargetsOpenPeekKey, to: newValue ? nil : "false") } }
    }

    var shiftClickOpensPeek: Bool {
        get { (try? appDatabase.setting(Self.shiftClickOpensPeekKey)) != "false" }
        set { save { try appDatabase.setSetting(Self.shiftClickOpensPeekKey, to: newValue ? nil : "false") } }
    }

    /// Whether a tab opened from a tab of Today goes below it, in its group.
    var groupsOpenedTabs: Bool {
        get { (try? appDatabase.setting(Self.groupsOpenedTabsKey)) != "false" }
        set { save { try appDatabase.setSetting(Self.groupsOpenedTabsKey, to: newValue ? nil : "false") } }
    }

    /// A page opened by another one goes to a Peek, or to a tab of the same space. ⌥ held with
    /// the click opens it as a tab of its own, out of the opener's group.
    private func open(_ page: FLXBrowserView, from opener: Tab, disposition: FLXOpenDisposition) {
        let spaceID = opener.spaceID
        let peeks = switch disposition {
        case .linkTarget: linkTargetsOpenPeek
        case .shiftClick: shiftClickOpensPeek
        default: false
        }
        guard peeks, spaceID == selectedSpaceID else {
            let groups = groupsOpenedTabs && !NSEvent.modifierFlags.contains(.option)
            newTab(
                url: page.currentURL, in: spaceID, page: page, selecting: disposition != .backgroundTab,
                openedFrom: groups ? opener : nil
            )
            return
        }
        closePeek()
        let peek = Peek(page: page, spaceID: spaceID, favicon: faviconCaches[spaceID]?.image(for: page.currentURL))
        // Links opened from a Peek become tabs: Peeks don't stack.
        peek.onOpenPage = { [weak self] page, disposition in
            self?.newTab(url: page.currentURL, in: spaceID, page: page, selecting: disposition != .backgroundTab)
        }
        peek.onClose = { [weak self, weak peek] in
            if let peek, self?.peek === peek { self?.peek = nil }
        }
        self.peek = peek
    }

    func closePeek() {
        guard let peek else { return }
        self.peek = nil
        peek.page.close()
    }

    /// Moves the Peek's page into a tab of Today, without loading it again.
    func openPeekInTab() {
        guard let peek else { return }
        self.peek = nil
        adopt(peek.page, url: peek.url, title: peek.title, favicon: peek.favicon, in: peek.spaceID)
    }

    /// Makes a page shown elsewhere a tab of Today in the space, and shows it.
    func adopt(_ page: FLXBrowserView, url: String, title: String, favicon: NSImage?, in spaceID: UUID) {
        selectedSpaceID = spaceID
        let tab = newTab(url: url, in: spaceID, page: page)
        tab.browserView(page, didChangeTitle: title)
        if let favicon { tab.browserView(page, didChangeFavicon: favicon) }
    }

    /// Whether links from other apps open in a little window rather than a tab.
    var outsideLinksOpenLittleWindow: Bool {
        get { (try? appDatabase.setting(Self.outsideLinksOpenLittleWindowKey)) != "false" }
        set { save { try appDatabase.setSetting(Self.outsideLinksOpenLittleWindowKey, to: newValue ? nil : "false") } }
    }

    /// Tried in order on links from other apps.
    private(set) var linkRules: [LinkRule] {
        get { store.linkRules }
        set { store.linkRules = newValue }
    }

    func setLinkRules(_ rules: [LinkRule]) {
        linkRules = rules.enumerated().map { position, rule in
            var rule = rule
            rule.position = position
            return rule
        }
        save { try appDatabase.saveLinkRules(linkRules) }
    }

    func linkRule(for url: URL, from app: SourceApp?) -> LinkRule? {
        linkRules.first { $0.matches(url, from: app) }
    }

    /// Apps links came from lately, offered when making a rule.
    var linkSourceApps: [SourceApp] {
        guard let json = try? appDatabase.setting(Self.linkSourceAppsKey) else { return [] }
        return (try? JSONDecoder().decode([SourceApp].self, from: Data(json.utf8))) ?? []
    }

    func noteLinkSource(_ app: SourceApp) {
        let apps = Array(([app] + linkSourceApps.filter { $0.bundleID != app.bundleID }).prefix(20))
        let json = (try? JSONEncoder().encode(apps)).flatMap { String(data: $0, encoding: .utf8) }
        save { try appDatabase.setSetting(Self.linkSourceAppsKey, to: json) }
    }

    var downloadsOfSelectedSpace: DownloadList? {
        profiles[selectedSpaceID].flatMap { downloadLists[$0.path] }
    }

    /// Files of the Downloads folder that no space downloaded, such as mail attachments. They show
    /// in every space, as each space's own downloads stay in it.
    var otherDownloads: [MediaLibrary.Item] {
        let known = Set(downloadLists.values.flatMap { list in list.finished.map(\.path) + list.inProgress.map(\.path) })
        return mediaLibrary.downloadsFolderFiles.filter { !known.contains($0.url.path) }
    }

    /// Created on first use: reading the Downloads folder makes macOS ask for access.
    var mediaLibrary: MediaLibrary {
        if let media { return media }
        let media = MediaLibrary()
        self.media = media
        return media
    }

    func asksWhereToSaveDownloads(forProfile folder: URL) -> Bool {
        (try? appDatabase.setting(Self.asksWhereToSaveKey(forProfile: folder))) == "true"
    }

    func setAsksWhereToSaveDownloads(_ asks: Bool, forProfile folder: URL) {
        save { try appDatabase.setSetting(Self.asksWhereToSaveKey(forProfile: folder), to: asks ? "true" : nil) }
        for space in spaces where space.profileFolder.standardizedFileURL == folder.standardizedFileURL {
            profiles[space.id]?.asksWhereToSaveDownloads = asks
        }
    }

    private static func asksWhereToSaveKey(forProfile folder: URL) -> String {
        "\(asksWhereToSaveKey) \(folder.lastPathComponent)"
    }

    // Extensions shown next to the address.

    var pinnedExtensionsInSelectedSpace: [InstalledExtension] {
        guard let list = extensionLists[selectedSpaceID] else { return [] }
        return list.pinnedIDs.compactMap { id in list.extensions.first { $0.id == id } }
    }

    func isPinned(_ item: InstalledExtension) -> Bool {
        extensionLists[selectedSpaceID]?.pinnedIDs.contains(item.id) ?? false
    }

    func togglePin(_ item: InstalledExtension) {
        extensionLists[selectedSpaceID]?.setPinned(item.id, !isPinned(item))
    }

    private static func pinnedExtensionsMigratedKey(forProfile folder: URL) -> String {
        "\(pinnedExtensionsMigratedKey) \(folder.lastPathComponent)"
    }

    // Developer mode is turned on for a site, in one profile. It starts on for sites served from
    // this Mac or a local network name, as in Arc, and can be turned off there.

    func isDeveloperMode(for url: String) -> Bool {
        _ = settingsRevision
        guard let host = URL(string: url)?.host() else { return false }
        if Self.isLocalDevelopmentHost(host) {
            return !loadSet(key: Self.developerSitesOffKey, profile: selectedSpace.profileFolder).contains(host)
        }
        return loadSet(key: Self.developerSitesKey, profile: selectedSpace.profileFolder).contains(host)
    }

    /// .test and .localhost are reserved for this, .local is the Mac's own network names.
    static func isLocalDevelopmentHost(_ host: String) -> Bool {
        let host = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        return ["localhost", "0.0.0.0", "::1"].contains(host) || host.hasPrefix("127.")
            || [".localhost", ".local", ".test"].contains { host.hasSuffix($0) }
    }

    /// Every tool, in the order the user chose. Tools added to Flux later come at the end.
    var devToolsOrder: [DevTool] {
        get {
            _ = settingsRevision
            let saved = (try? appDatabase.setting(Self.devToolsOrderKey))
                .flatMap(Self.decodeDevTools) ?? DevTool.allCases
            return saved + DevTool.allCases.filter { !saved.contains($0) }
        }
        set {
            save { try appDatabase.setSetting(Self.devToolsOrderKey, to: String(data: try JSONEncoder().encode(newValue), encoding: .utf8)) }
            settingsRevision += 1
        }
    }

    var shownDevTools: Set<DevTool> {
        get {
            _ = settingsRevision
            return (try? appDatabase.setting(Self.devToolsShownKey))
                .flatMap(Self.decodeDevTools).map(Set.init) ?? Set(DevTool.standard)
        }
        set {
            save { try appDatabase.setSetting(Self.devToolsShownKey, to: String(data: try JSONEncoder().encode(newValue), encoding: .utf8)) }
            settingsRevision += 1
        }
    }

    /// Tools Flux no longer has, such as its own responsive mode, are left out.
    private static func decodeDevTools(_ json: String) -> [DevTool]? {
        (try? JSONDecoder().decode([String].self, from: Data(json.utf8)))?.compactMap(DevTool.init(rawValue:))
    }

    /// The tools of the developer bar, in order.
    var devToolsInBar: [DevTool] {
        let shown = shownDevTools
        return devToolsOrder.filter { shown.contains($0) }
    }

    /// The Mac's languages as Chromium lists them, each followed by its language without region.
    /// Profiles start with them, until the user chooses others in chrome://settings/languages.
    private static var systemLanguageList: String {
        let languages = UserDefaults(suiteName: ".GlobalPreferences")?.stringArray(forKey: "AppleLanguages") ?? ["en-US"]
        var list: [String] = []
        for language in languages {
            let code = Locale.Language(identifier: language)
            for item in [language, code.languageCode?.identifier].compactMap({ $0 }) where !list.contains(item) {
                list.append(item)
            }
        }
        return list.joined(separator: ",")
    }

    var translationProvider: TranslationProvider {
        get {
            _ = settingsRevision
            return (try? appDatabase.setting(Self.translationProviderKey)).flatMap(TranslationProvider.init) ?? .deepL
        }
        set {
            save { try appDatabase.setSetting(Self.translationProviderKey, to: newValue.rawValue) }
            settingsRevision += 1
            PageTranslator.shared.configure(newValue)
        }
    }

    /// Characters sent for translation this month, for services that don't count them.
    var translatedCharactersThisMonth: Int {
        _ = settingsRevision
        return (try? appDatabase.setting(Self.translatedCharactersKey(for: Date()))).flatMap { Int($0) } ?? 0
    }

    private func recordTranslatedCharacters(_ count: Int) {
        let total = translatedCharactersThisMonth + count
        save { try appDatabase.setSetting(Self.translatedCharactersKey(for: Date()), to: String(total)) }
        settingsRevision += 1
    }

    private static func translatedCharactersKey(for date: Date) -> String {
        let month = Calendar.current.dateComponents([.year, .month], from: date)
        return "\(translatedCharactersKey) \(month.year ?? 0)-\(month.month ?? 0)"
    }

    var isDeveloperModeOnSelectedTab: Bool {
        selectedTab.map { isDeveloperMode(for: $0.url) } ?? false
    }

    func setDeveloperMode(_ isOn: Bool, for url: String) {
        guard let host = URL(string: url)?.host() else { return }
        let isLocal = Self.isLocalDevelopmentHost(host)
        let key = isLocal ? Self.developerSitesOffKey : Self.developerSitesKey
        var sites = loadSet(key: key, profile: selectedSpace.profileFolder)
        if isOn != isLocal { sites.insert(host) } else { sites.remove(host) }
        saveSet(sites, key: key, profile: selectedSpace.profileFolder)
    }

    private func loadSet(key: String, profile folder: URL) -> Set<String> {
        guard let json = try? appDatabase.setting("\(key) \(folder.lastPathComponent)"),
              let values = try? JSONDecoder().decode([String].self, from: Data(json.utf8)) else { return [] }
        return Set(values)
    }

    private func saveSet(_ values: Set<String>, key: String, profile folder: URL) {
        let json = values.isEmpty ? nil : (try? JSONEncoder().encode(values.sorted())).flatMap { String(data: $0, encoding: .utf8) }
        save { try appDatabase.setSetting("\(key) \(folder.lastPathComponent)", to: json) }
        settingsRevision += 1
    }

    func profile(ofSpace id: UUID) -> FLXProfile? {
        profiles[id]
    }

    func favicon(for url: String, inSpace id: UUID) -> NSImage? {
        faviconCaches[id]?.image(for: url)
    }

    // Archive. Today's tabs go there when closed, or when left unseen longer than the profile's
    // archive delay.

    func archiveDelay(forProfile folder: URL) -> ArchiveDelay {
        (try? appDatabase.setting(Self.archiveDelayKey(forProfile: folder))).flatMap(ArchiveDelay.init) ?? .standard
    }

    func setArchiveDelay(_ delay: ArchiveDelay, forProfile folder: URL) {
        save { try appDatabase.setSetting(Self.archiveDelayKey(forProfile: folder), to: delay.rawValue) }
        archiveInactiveTabs()
    }

    private static func archiveDelayKey(forProfile folder: URL) -> String {
        "\(archiveDelayKey) \(folder.lastPathComponent)"
    }

    /// Archives inactive tabs now, then every 15 minutes.
    func startArchiving() {
        archiveInactiveTabs()
        archiveTimer = Timer.scheduledTimer(withTimeInterval: 15 * 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.archiveInactiveTabs() }
        }
    }

    private func archiveInactiveTabs() {
        let now = Date()
        for space in spaces {
            save { try profileDatabases[space.id]?.deleteArchivedTabs(before: now.addingTimeInterval(-Self.archiveLifetime)) }
            guard let interval = archiveDelay(forProfile: space.profileFolder).interval else { continue }
            // The tabs of a split go together, when none of them was seen for that long.
            let inactive = tabs.filter { tab in
                let group = split(of: tab).map(panes(of:)) ?? [tab]
                return tab.spaceID == space.id && tab.node.section == .today
                    && !group.contains { tab in store.windows.contains { $0.selectedTabIDs[space.id] == tab.id } }
                    && group.allSatisfy { ($0.node.lastActiveAt ?? $0.node.createdAt) < now.addingTimeInterval(-interval) }
            }
            inactive.forEach(remove)
        }
    }

    private func archive(_ tab: Tab) {
        guard !tab.url.isEmpty else { return }
        let archived = ArchivedTab(id: UUID(), spaceID: tab.spaceID, title: tab.customTitle ?? tab.title, url: tab.url, archivedAt: Date())
        save { try profileDatabases[tab.spaceID]?.archive(archived) }
        archiveRevision += 1
    }

    var archivedTabsInSelectedSpace: [ArchivedTab] {
        _ = archiveRevision
        return (try? profileDatabases[selectedSpaceID]?.archivedTabs(in: selectedSpaceID)) ?? []
    }

    /// Opens the tab again in Today and takes it out of the archive.
    func restore(_ archived: ArchivedTab) {
        newTab(url: archived.url, in: archived.spaceID)
        deleteFromArchive(archived)
    }

    func deleteFromArchive(_ archived: ArchivedTab) {
        save { try profileDatabases[archived.spaceID]?.deleteArchivedTab(id: archived.id) }
        archiveRevision += 1
    }

    func clearArchiveOfSelectedSpace() {
        save { try profileDatabases[selectedSpaceID]?.clearArchive(in: selectedSpaceID) }
        archiveRevision += 1
    }

    // Sidebar tree. Folders only exist among favorites.

    @MainActor
    enum SidebarEntry {
        case tab(Tab)
        case folder(Folder)
        case split(Split)

        var id: UUID {
            switch self {
            case .tab(let tab): tab.id
            case .folder(let folder): folder.id
            case .split(let split): split.id
            }
        }

        var node: SidebarNode {
            switch self {
            case .tab(let tab): tab.node
            case .folder(let folder): folder.node
            case .split(let split): split.node
            }
        }

        var object: NSObject {
            switch self {
            case .tab(let tab): tab
            case .folder(let folder): folder
            case .split(let split): split
            }
        }
    }

    func entries(in section: SidebarNode.Section, parentID: UUID?, spaceID: UUID? = nil) -> [SidebarEntry] {
        let spaceID = spaceID ?? selectedSpaceID
        let tabEntries = tabs
            .filter { $0.spaceID == spaceID && $0.node.section == section && $0.node.parentID == parentID }
            .map(SidebarEntry.tab)
        let folderEntries = folders
            .filter { $0.spaceID == spaceID && $0.node.section == section && $0.node.parentID == parentID }
            .map(SidebarEntry.folder)
        let splitEntries = splits
            .filter { $0.spaceID == spaceID && $0.node.section == section && $0.node.parentID == parentID }
            .map(SidebarEntry.split)
        let sorted = (tabEntries + folderEntries + splitEntries).sorted { $0.node.position < $1.node.position }
        guard section == .pinned else { return sorted }
        // Tiles shown in every space come first, in the same order everywhere.
        let order = globalTiles.map(\.id)
        let global = sorted.filter { $0.node.globalTileID != nil }
            .sorted { (order.firstIndex(of: $0.node.globalTileID!) ?? .max) < (order.firstIndex(of: $1.node.globalTileID!) ?? .max) }
        return global + sorted.filter { $0.node.globalTileID == nil }
    }

    func entry(id: UUID) -> SidebarEntry? {
        if let tab = tabs.first(where: { $0.id == id }) { return .tab(tab) }
        if let folder = folders.first(where: { $0.id == id }) { return .folder(folder) }
        if let split = splits.first(where: { $0.id == id }) { return .split(split) }
        return nil
    }

    /// The space's tabs in the order the sidebar shows them, without those in closed folders.
    func tabsInSidebarOrder(spaceID: UUID? = nil) -> [Tab] {
        func tabs(in section: SidebarNode.Section, parentID: UUID?) -> [Tab] {
            entries(in: section, parentID: parentID, spaceID: spaceID).flatMap { entry -> [Tab] in
                switch entry {
                case .tab(let tab): [tab] + (tab.node.isExpanded ? tabs(in: section, parentID: tab.id) : [])
                case .folder(let folder): folder.node.isExpanded ? tabs(in: section, parentID: folder.id) : []
                case .split(let split): tabs(in: section, parentID: split.id)
                }
            }
        }
        return [SidebarNode.Section.pinned, .favorites, .today].flatMap { tabs(in: $0, parentID: nil) }
    }

    /// Tabs by last use while ⌃⇥ is held: the order taken at the first press, the step reached,
    /// and when the tabs passed through were used before.
    private var recentTabCycle: (tabs: [Tab], index: Int, lastActive: [ObjectIdentifier: Date?])?

    /// Steps through the space's tabs from the most recently used, as in Arc, until
    /// `endRecentTabCycle()`. Wraps around at either end.
    func selectRecentTab(step: Int) {
        if recentTabCycle == nil {
            let selected = selectedTab
            let others = tabsInSidebarOrder()
                .filter { $0 !== selected }
                .sorted { ($0.node.lastActiveAt ?? .distantPast) > ($1.node.lastActiveAt ?? .distantPast) }
            let tabs = (selected.map { [$0] } ?? []) + others
            guard tabs.count > 1 else { return }
            recentTabCycle = (tabs, 0, Dictionary(uniqueKeysWithValues: tabs.map { (ObjectIdentifier($0), $0.node.lastActiveAt) }))
        }
        guard var cycle = recentTabCycle else { return }
        cycle.index = ((cycle.index + step) % cycle.tabs.count + cycle.tabs.count) % cycle.tabs.count
        recentTabCycle = cycle
        select(cycle.tabs[cycle.index])
    }

    /// Only the tab left and the tab chosen count as used, so the next ⌃⇥ goes back to the first.
    func endRecentTabCycle() {
        guard let cycle = recentTabCycle else { return }
        recentTabCycle = nil
        let chosen = cycle.tabs[cycle.index]
        for tab in cycle.tabs.dropFirst() where tab !== chosen {
            if let lastActive = cycle.lastActive[ObjectIdentifier(tab)] { tab.setLastActive(lastActive) }
        }
    }

    /// Wraps around at either end.
    func selectTab(after offset: Int) {
        let tabs = tabsInSidebarOrder()
        guard !tabs.isEmpty else { return }
        let index = selectedTab.flatMap { tab in tabs.firstIndex { $0 === tab } } ?? (offset > 0 ? -1 : 0)
        select(tabs[((index + offset) % tabs.count + tabs.count) % tabs.count])
    }

    /// The first eight by number, the last with 9, as in other browsers.
    func selectTab(number: Int) {
        let tabs = tabsInSidebarOrder()
        guard let tab = number == 9 ? tabs.last : tabs.dropFirst(number - 1).first else { return }
        select(tab)
    }

    func reopenClosedTab() {
        guard let archived = archivedTabsInSelectedSpace.first else { return }
        restore(archived)
    }

    /// The copy is a tab of Today, below the original when it is one too. Chromium keeps the
    /// back and forward history to itself, so only the address is copied.
    func duplicate(_ tab: Tab) {
        newTab(url: tab.url, in: tab.spaceID, below: tab)
    }

    /// The pinned tabs shown as icons at the top of the sidebar.
    var pinnedTabs: [Tab] {
        entries(in: .pinned, parentID: nil).compactMap { entry in
            if case .tab(let tab) = entry { tab } else { nil }
        }
    }

    // Pinned tiles shown in every space. Each space has its own tab for the tile, in its own
    // profile, so a tile signs in with the account of the space it shows in, as in Arc.

    struct GlobalTile: Codable {
        var id: UUID
        var url: String
        var title: String
    }

    private(set) var globalTiles: [GlobalTile] {
        get {
            if let tiles = store.globalTiles { return tiles }
            let tiles = (try? appDatabase.setting(Self.globalTilesKey))
                .flatMap { try? JSONDecoder().decode([GlobalTile].self, from: Data($0.utf8)) } ?? []
            store.globalTiles = tiles
            return tiles
        }
        set {
            store.globalTiles = newValue
            let json = newValue.isEmpty ? nil : (try? JSONEncoder().encode(newValue)).flatMap { String(data: $0, encoding: .utf8) }
            save { try appDatabase.setSetting(Self.globalTilesKey, to: json) }
        }
    }

    func isShownInEverySpace(_ tab: Tab) -> Bool {
        tab.node.globalTileID != nil
    }

    /// The tile's page as it was pinned becomes a tile of every space.
    func showInEverySpace(_ tab: Tab) {
        guard !isPrivate, tab.isPinned, tab.node.globalTileID == nil else { return }
        let tile = GlobalTile(id: UUID(), url: tab.node.originalURL ?? tab.url, title: tab.title)
        globalTiles.append(tile)
        tab.setGlobalTileID(tile.id)
        for space in spaces where space.id != tab.spaceID {
            addGlobalTiles(to: space.id)
        }
        shareGlobalTileFavicons()
        sidebarRevision += 1
    }

    /// A tile's tab in another space shows the icon before it loads its page there.
    private func shareGlobalTileFavicons() {
        let copies = Dictionary(grouping: tabs.filter { $0.node.globalTileID != nil }) { $0.node.globalTileID! }
        for tabs in copies.values {
            guard let favicon = tabs.lazy.compactMap(\.favicon).first else { continue }
            tabs.forEach { $0.useFavicon(favicon) }
        }
    }

    /// The tile stays in its own space only, and leaves the others.
    func stopShowingInEverySpace(_ tab: Tab) {
        guard let tileID = tab.node.globalTileID else { return }
        globalTiles.removeAll { $0.id == tileID }
        tab.setGlobalTileID(nil)
        for copy in tabs where copy !== tab && copy.node.globalTileID == tileID {
            copy.setGlobalTileID(nil)
            close(copy, removing: true, archiving: false)
        }
        sidebarRevision += 1
    }

    private func moveGlobalTile(_ id: UUID, to index: Int) {
        var tiles = globalTiles
        guard let current = tiles.firstIndex(where: { $0.id == id }) else { return }
        let tile = tiles.remove(at: current)
        tiles.insert(tile, at: min(index, tiles.count))
        globalTiles = tiles
        sidebarRevision += 1
    }

    /// Gives the space a tab for each tile shown in every space it lacks.
    private func addGlobalTiles(to spaceID: UUID) {
        guard !isPrivate else { return }
        let present = Set(tabs.filter { $0.spaceID == spaceID }.compactMap(\.node.globalTileID))
        let missing = globalTiles.filter { !present.contains($0.id) }
        guard !missing.isEmpty else { return }
        var last = entries(in: .pinned, parentID: nil, spaceID: spaceID).last?.node.position
        for tile in missing {
            last = FractionalIndex.between(last, nil)
            var node = SidebarNode(
                id: UUID(), spaceID: spaceID, parentID: nil, kind: .tab, section: .pinned, position: last!,
                title: tile.title, url: tile.url, originalURL: tile.url, isExpanded: true, lastActiveAt: nil, createdAt: Date()
            )
            node.globalTileID = tile.id
            save { try profileDatabases[spaceID]?.save(node) }
            tabs.append(makeTab(node))
        }
    }

    func pin(_ tab: Tab) {
        move(.tab(tab), to: .pinned, parentID: nil, index: nil)
    }

    func moveToFavorites(_ tab: Tab) {
        move(.tab(tab), to: .favorites, parentID: nil, index: nil)
    }

    func moveToToday(_ tab: Tab) {
        move(.tab(tab), to: .today, parentID: nil, index: nil)
    }

    /// ⌘D pins a tab to the top of the sidebar, or sends a pinned tab back to today's tabs.
    func togglePin(_ tab: Tab) {
        tab.isPinned ? moveToToday(tab) : pin(tab)
    }

    /// A top-level folder can hold folders two levels deep, no more.
    static let maxFolderDepth = 2
    /// Two rows of six, three of four or four of three tiles.
    static let maxPinnedTabs = 12

    func canMove(_ entry: SidebarEntry, to section: SidebarNode.Section, parentID: UUID?) -> Bool {
        if section == .today, let parentID {
            // Into a group, one level deep: a tab heading a group can't join another.
            guard case .tab(let tab) = entry, let head = tabs.first(where: { $0.id == parentID }) else { return false }
            return head.node.section == .today && head.node.parentID == nil && tab !== head && members(of: tab).isEmpty
        }
        guard section == .favorites || parentID == nil else { return false }
        // A live folder holds its source's items only, in their place.
        if let parentID, folders.contains(where: { $0.id == parentID && $0.liveSource != nil }) {
            guard case .tab(let tab) = entry else { return false }
            return tab.node.parentID == parentID
        }
        if section == .pinned, case .folder = entry { return false }
        if section == .pinned, case .split = entry { return false }
        if section == .pinned, case .tab(let tab) = entry, !tab.isPinned, pinnedTabs.count >= Self.maxPinnedTabs {
            return false
        }
        if case .folder(let folder) = entry {
            return section == .favorites && !isDescendant(parentID, of: folder.id) && canPlace(folder, in: parentID)
        }
        return true
    }

    /// Whether a folder, with everything it contains, fits under `parentID`. A nil folder stands
    /// for a new, empty one.
    func canPlace(_ folder: Folder?, in parentID: UUID?) -> Bool {
        depth(of: parentID) + 1 + (folder.map(subfolderLevels) ?? 0) <= Self.maxFolderDepth
    }

    /// -1 for the top of the pinned section, 0 for a top-level folder.
    private func depth(of folderID: UUID?) -> Int {
        var depth = -1
        var current = folderID
        while let id = current {
            depth += 1
            current = folders.first { $0.id == id }?.node.parentID
        }
        return depth
    }

    private func subfolderLevels(_ folder: Folder) -> Int {
        let children = folders.filter { $0.node.parentID == folder.id }
        return children.map { 1 + subfolderLevels($0) }.max() ?? 0
    }

    /// Moves an entry before the item at `index` among the destination's children, or to the end
    /// when `index` is nil. Returns false when the move isn't allowed.
    @discardableResult
    func move(_ entry: SidebarEntry, to section: SidebarNode.Section, parentID: UUID?, index: Int?) -> Bool {
        guard canMove(entry, to: section, parentID: parentID) else { return false }

        var siblings = entries(in: section, parentID: parentID, spaceID: entry.node.spaceID).filter { $0.id != entry.id }
        var index = index
        if section == .pinned, case .tab(let tab) = entry {
            let globalCount = siblings.count { $0.node.globalTileID != nil }
            if let tileID = tab.node.globalTileID {
                moveGlobalTile(tileID, to: min(index ?? globalCount, globalCount))
                return true
            }
            // Other tiles come after the ones shown in every space, and keep their own order.
            siblings.removeFirst(globalCount)
            index = index.map { max($0 - globalCount, 0) }
        } else if case .tab(let tab) = entry, tab.node.globalTileID != nil {
            stopShowingInEverySpace(tab)
        }
        let insertion = min(index ?? siblings.count, siblings.count)
        let before = insertion > 0 ? siblings[insertion - 1].node.position : nil
        let after = insertion < siblings.count ? siblings[insertion].node.position : nil
        let position = FractionalIndex.between(before, after)

        switch entry {
        case .tab(let tab):
            let split = split(of: tab)
            if section != .today || parentID != nil { dissolveGroup(of: tab) }
            tab.place(section: section, parentID: parentID, position: position)
            save { try profileDatabases[tab.spaceID]?.save(tab.node) }
            if let split { dissolveIfNeeded(split) }
            // A group just made, or closed, shows the tab that joined it.
            if section == .today, let head = tabs.first(where: { $0.id == parentID }) { setExpanded(head, true) }
        case .folder(let folder):
            folder.place(parentID: parentID, position: position)
            save { try profileDatabases[folder.spaceID]?.save(folder.node) }
        case .split(let split):
            split.place(section: section, parentID: parentID, position: position)
            let panes = panes(of: split)
            for pane in panes {
                pane.place(section: section, parentID: split.id, position: pane.node.position)
            }
            save { try profileDatabases[split.spaceID]?.save([split.node] + panes.map(\.node)) }
        }
        sidebarRevision += 1
        return true
    }

    private func isDescendant(_ id: UUID?, of ancestorID: UUID) -> Bool {
        var current = id
        while let currentID = current {
            if currentID == ancestorID { return true }
            current = folders.first { $0.id == currentID }?.node.parentID
        }
        return false
    }

    @discardableResult
    func createFolder(parentID: UUID? = nil) -> Folder? {
        guard canPlace(nil, in: parentID) else { return nil }
        if let parentID, folders.contains(where: { $0.id == parentID && $0.liveSource != nil }) { return nil }
        let last = entries(in: .favorites, parentID: parentID).last?.node.position
        let node = SidebarNode(
            id: UUID(), spaceID: selectedSpaceID, parentID: parentID, kind: .folder, section: .favorites,
            position: FractionalIndex.between(last, nil), title: String(localized: "New Folder"), url: nil, originalURL: nil,
            isExpanded: true, lastActiveAt: nil, createdAt: Date()
        )
        save { try profileDatabases[selectedSpaceID]?.save(node) }
        let folder = Folder(node: node)
        folders.append(folder)
        sidebarRevision += 1
        folder.isEditingTitle = true
        return folder
    }

    // Live folders: folders filled by a feed or a GitHub search, which update by themselves.

    /// The live folder sheet, for a new folder (nil folder) or an existing one.
    struct LiveFolderEditing: Identifiable {
        let id = UUID()
        let folder: Folder?
    }

    var liveFolderEditing: LiveFolderEditing?

    func createLiveFolder(title: String, source: LiveSource) {
        let last = entries(in: .favorites, parentID: nil).last?.node.position
        var node = SidebarNode(
            id: UUID(), spaceID: selectedSpaceID, parentID: nil, kind: .folder, section: .favorites,
            position: FractionalIndex.between(last, nil), title: title, url: nil, originalURL: nil,
            isExpanded: true, lastActiveAt: nil, createdAt: Date()
        )
        node.liveSource = source
        save { try profileDatabases[selectedSpaceID]?.save(node) }
        let folder = Folder(node: node)
        folders.append(folder)
        sidebarRevision += 1
        refresh(folder, marksNewUnread: false)
    }

    func setLiveSource(_ source: LiveSource, title: String, of folder: Folder) {
        var source = source
        let isSameSource = source.kind == folder.liveSource?.kind && source.value == folder.liveSource?.value
        if isSameSource { source.dismissed = folder.liveSource?.dismissed ?? [] }
        folder.setLiveSource(source)
        folder.rename(title)
        save { try profileDatabases[folder.spaceID]?.save(folder.node) }
        refresh(folder, marksNewUnread: false, replacing: !isSameSource)
    }

    /// The folder and its tabs stay, as an ordinary folder.
    func stopUpdating(_ folder: Folder) {
        markAllRead(in: folder)
        folder.setLiveSource(nil)
        save { try profileDatabases[folder.spaceID]?.save(folder.node) }
        sidebarRevision += 1
    }

    func liveFolder(of tab: Tab) -> Folder? {
        folders.first { $0.id == tab.node.parentID && $0.liveSource != nil }
    }

    func unreadCount(in folder: Folder) -> Int {
        tabs.filter { $0.node.parentID == folder.id && $0.isUnread }.count
    }

    func markAllRead(in folder: Folder) {
        for tab in tabs where tab.node.parentID == folder.id { tab.setUnread(false) }
    }

    func startUpdatingLiveFolders() {
        refreshLiveFolders()
        liveFolderTimer = Timer.scheduledTimer(withTimeInterval: LiveSource.refreshInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshLiveFolders() }
        }
    }

    func refreshLiveFolders() {
        for folder in folders where folder.liveSource != nil { refresh(folder) }
    }

    /// New items go on top, unread unless the folder is being filled for the first time. Items
    /// gone from the source leave the folder, unless a window shows them. A new source replaces
    /// them all, shown or not.
    func refresh(_ folder: Folder, marksNewUnread: Bool = true, replacing: Bool = false) {
        guard let source = folder.liveSource, !folder.isRefreshing else { return }
        folder.isRefreshing = true
        Task { [weak self] in
            defer { folder.isRefreshing = false }
            do {
                let items = try await LiveSourceReader.items(of: source)
                folder.refreshError = nil
                self?.apply(items, to: folder, marksNewUnread: marksNewUnread, replacing: replacing)
            } catch {
                folder.refreshError = error.localizedDescription
            }
        }
    }

    private func apply(_ items: [LiveItem], to folder: Folder, marksNewUnread: Bool, replacing: Bool) {
        guard folders.contains(where: { $0 === folder }), folder.liveSource != nil else { return }
        let inFolder = tabs.filter { $0.node.parentID == folder.id }
        let ids = Set(items.map(\.id))
        let shown = replacing ? [] : tabsShownInAnyWindow
        for tab in inFolder where !ids.contains(tab.node.liveItemID ?? "") && !shown.contains(where: { $0 === tab }) {
            discard(tab)
        }
        // Moved out of the folder by the user, an item doesn't come back.
        let known = Dictionary(
            tabs.filter { $0.spaceID == folder.spaceID }.compactMap { tab in tab.node.liveItemID.map { ($0, tab) } },
            uniquingKeysWith: { first, _ in first }
        )
        let first = entries(in: .favorites, parentID: folder.id, spaceID: folder.spaceID).first?.node.position
        var previous: String?
        var added: [SidebarNode] = []
        for item in items {
            if let tab = known[item.id] {
                tab.renameLiveItem(item.title)
                continue
            }
            let position = FractionalIndex.between(previous, first)
            previous = position
            var node = SidebarNode(
                id: UUID(), spaceID: folder.spaceID, parentID: folder.id, kind: .tab, section: .favorites,
                position: position, title: item.title, url: item.url, originalURL: item.url,
                isExpanded: false, lastActiveAt: nil, createdAt: Date()
            )
            node.liveItemID = item.id
            node.isUnread = marksNewUnread
            added.append(node)
        }
        guard !added.isEmpty else { return }
        save { try profileDatabases[folder.spaceID]?.save(added) }
        tabs.append(contentsOf: added.map { makeTab($0) })
        sidebarRevision += 1
    }

    func rename(_ folder: Folder, to title: String) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        folder.isEditingTitle = false
        guard !title.isEmpty else { return }
        folder.rename(title)
        save { try profileDatabases[folder.spaceID]?.save(folder.node) }
    }

    /// The page's own title, unchanged, leaves the tab following the page.
    func rename(_ tab: Tab, to name: String) {
        tab.isEditingTitle = false
        var name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if tab.customTitle == nil, name == tab.title { name = "" }
        guard name != (tab.customTitle ?? "") else { return }
        tab.rename(name)
        save { try profileDatabases[tab.spaceID]?.save(tab.node) }
    }

    func setExpanded(_ folder: Folder, _ isExpanded: Bool) {
        guard folder.node.isExpanded != isExpanded else { return }
        folder.setExpanded(isExpanded)
        save { try profileDatabases[folder.spaceID]?.save(folder.node) }
    }

    func isCollapsed(_ section: SidebarNode.Section, in spaceID: UUID? = nil) -> Bool {
        collapsedSections(in: spaceID ?? selectedSpaceID).contains(section.rawValue)
    }

    func setCollapsed(_ section: SidebarNode.Section, _ isCollapsed: Bool) {
        var sections = collapsedSections(in: selectedSpaceID)
        guard sections.contains(section.rawValue) != isCollapsed else { return }
        if isCollapsed { sections.insert(section.rawValue) } else { sections.remove(section.rawValue) }
        let json = sections.isEmpty ? nil : (try? JSONEncoder().encode(sections.sorted())).flatMap { String(data: $0, encoding: .utf8) }
        save { try appDatabase.setSetting("\(Self.collapsedSectionsKey) \(selectedSpaceID)", to: json) }
    }

    private func collapsedSections(in spaceID: UUID) -> Set<String> {
        guard let json = try? appDatabase.setting("\(Self.collapsedSectionsKey) \(spaceID)"),
              let values = try? JSONDecoder().decode([String].self, from: Data(json.utf8)) else { return [] }
        return Set(values)
    }

    /// Every tab inside the folder, in its subfolders and splits too.
    func tabCount(in folder: Folder) -> Int {
        entries(in: .favorites, parentID: folder.id, spaceID: folder.spaceID).reduce(0) { count, entry in
            switch entry {
            case .tab: count + 1
            case .folder(let child): count + tabCount(in: child)
            case .split(let split): count + panes(of: split).count
            }
        }
    }

    /// The folder goes with everything inside it.
    func deleteWithContents(_ folder: Folder) {
        for entry in entries(in: .favorites, parentID: folder.id, spaceID: folder.spaceID) {
            switch entry {
            case .tab(let tab): discard(tab)
            case .folder(let child): deleteWithContents(child)
            case .split(let split): panes(of: split).forEach(discard)
            }
        }
        delete(folder)
    }

    /// The folder's content moves up to where the folder was, nothing is lost. A live folder's
    /// tabs go with it: its source has them.
    func delete(_ folder: Folder) {
        if folder.liveSource != nil {
            for tab in tabs where tab.node.parentID == folder.id { discard(tab) }
        }
        let content = entries(in: .favorites, parentID: folder.id, spaceID: folder.spaceID)
        let siblings = entries(in: .favorites, parentID: folder.node.parentID, spaceID: folder.spaceID)
        var before = siblings.last { $0.node.position < folder.node.position }?.node.position
        let after = siblings.first { $0.node.position > folder.node.position }?.node.position
        var moved: [SidebarNode] = []
        for entry in content {
            let position = FractionalIndex.between(before, after)
            before = position
            switch entry {
            case .tab(let tab):
                tab.place(section: .favorites, parentID: folder.node.parentID, position: position)
                moved.append(tab.node)
            case .folder(let child):
                child.place(parentID: folder.node.parentID, position: position)
                moved.append(child.node)
            case .split(let split):
                split.place(section: .favorites, parentID: folder.node.parentID, position: position)
                moved.append(split.node)
            }
        }
        folders.removeAll { $0 === folder }
        save { try profileDatabases[folder.spaceID]?.save(moved) }
        save { try profileDatabases[folder.spaceID]?.delete(nodeID: folder.id) }
        sidebarRevision += 1
    }

    // Groups: tabs opened from a tab of Today go below it, as its children, like in Dia. One level
    // deep: a link opened from a tab of a group goes to the end of the same group.

    /// The tab heading the tab's group, when it is in one.
    func groupHead(of tab: Tab) -> Tab? {
        guard let parentID = tab.node.parentID else { return nil }
        return tabs.first { $0.id == parentID }
    }

    func members(of head: Tab) -> [Tab] {
        tabs.filter { $0.node.parentID == head.id }.sorted { $0.node.position < $1.node.position }
    }

    func isGroupHead(_ tab: Tab) -> Bool {
        tabs.contains { $0.node.parentID == tab.id }
    }

    func setExpanded(_ head: Tab, _ isExpanded: Bool) {
        guard head.node.isExpanded != isExpanded else { return }
        head.setExpanded(isExpanded)
        save { try profileDatabases[head.spaceID]?.save(head.node) }
    }

    /// The tab becomes a tab of Today of its own, right below its group.
    func removeFromGroup(_ tab: Tab) {
        guard let head = groupHead(of: tab), head.node.section == .today, head.node.parentID == nil,
              let index = entries(in: .today, parentID: nil, spaceID: tab.spaceID).firstIndex(where: { $0.id == head.id })
        else { return }
        _ = move(.tab(tab), to: .today, parentID: nil, index: index + 1)
    }

    /// The cross of a group closes all of its tabs.
    func closeGroup(_ head: Tab) {
        members(of: head).forEach(close)
        close(head)
    }

    private func placement(below tab: Tab) -> (parentID: UUID?, position: String)? {
        let node = split(of: tab)?.node ?? tab.node
        guard node.section == .today, node.parentID == nil || groupHead(of: tab) != nil else { return nil }
        let siblings = entries(in: .today, parentID: node.parentID, spaceID: tab.spaceID)
        let next = siblings.first { $0.node.position > node.position }?.node.position
        return (node.parentID, FractionalIndex.between(node.position, next))
    }

    private func placement(inGroupOf opener: Tab) -> (parentID: UUID?, position: String)? {
        let head = groupHead(of: opener) ?? opener
        guard head.node.section == .today, head.node.parentID == nil else { return nil }
        return (head.id, FractionalIndex.between(members(of: head).last?.node.position, nil))
    }

    /// The group's tabs take the head's place, in order, and the head stays as a tab of its own.
    private func dissolveGroup(of head: Tab) {
        let members = members(of: head)
        guard !members.isEmpty else { return }
        let siblings = entries(in: .today, parentID: nil, spaceID: head.spaceID)
        var before = head.node.position
        let after = siblings.first { $0.node.position > head.node.position }?.node.position
        for member in members {
            let position = FractionalIndex.between(before, after)
            before = position
            member.place(section: .today, parentID: nil, position: position)
        }
        save { try profileDatabases[head.spaceID]?.save(members.map(\.node)) }
        sidebarRevision += 1
    }

    /// A tab of a group goes right after it, and a tab heading one leaves the others in its place.
    private func leaveGroup(_ tab: Tab) {
        dissolveGroup(of: tab)
        guard let head = groupHead(of: tab) else { return }
        let siblings = entries(in: .today, parentID: nil, spaceID: head.spaceID)
        let after = siblings.first { $0.node.position > head.node.position }?.node.position
        tab.place(section: .today, parentID: nil, position: FractionalIndex.between(head.node.position, after))
        save { try profileDatabases[tab.spaceID]?.save(tab.node) }
        sidebarRevision += 1
    }

    // Split view.

    static let maxSplitPanes = 4

    func split(of tab: Tab) -> Split? {
        guard let parentID = tab.node.parentID else { return nil }
        return splits.first { $0.id == parentID }
    }

    func panes(of split: Split) -> [Tab] {
        tabs.filter { $0.node.parentID == split.id }.sorted { $0.node.position < $1.node.position }
    }

    var selectedSplit: Split? {
        selectedTab.flatMap(split(of:))
    }

    /// The tabs in the page area: the selected one, or all of its split's.
    var shownTabs: [Tab] {
        if let split = selectedSplit { return panes(of: split) }
        return selectedTab.map { [$0] } ?? []
    }

    /// The tabs with a mini player, the one that last started playing first. Shown tabs have none.
    var miniPlayerTabs: [Tab] {
        let shown = shownTabs
        return tabs
            .filter { tab in tab.media != nil && !tab.isMediaDismissed && !shown.contains { $0 === tab } }
            .sorted { ($0.mediaStartedAt ?? .distantPast) > ($1.mediaStartedAt ?? .distantPast) }
    }

    /// Shows a tab of any space.
    func show(_ tab: Tab) {
        selectedSpaceID = tab.spaceID
        select(tab)
    }

    /// Whether the tab can join the selected tab in a split. Pinned tabs stay icons, they don't
    /// split.
    func canSplit(with tab: Tab) -> Bool {
        guard let selected = selectedTab, tab !== selected, tab.spaceID == selected.spaceID,
              !tab.isPinned, !selected.isPinned else { return false }
        guard let split = selectedSplit else { return true }
        return self.split(of: tab) !== split && panes(of: split).count < Self.maxSplitPanes
    }

    /// Whether a new pane can be added next to the selected tab.
    var canAddSplitPane: Bool {
        guard let selected = selectedTab, !selected.isPinned else { return false }
        return selectedSplit.map { panes(of: $0).count < Self.maxSplitPanes } ?? true
    }

    /// Adds the tab to the selected tab's split, or makes one of the two in the selected tab's place.
    /// The new pane goes right after the selected one, or right before it.
    func addToSplit(_ tab: Tab, after: Bool = true) {
        guard canSplit(with: tab), let selected = selectedTab else { return }
        // A split takes its tabs out of their groups.
        leaveGroup(tab)
        leaveGroup(selected)
        let previousSplit = split(of: tab)
        let split: Split
        if let selectedSplit {
            split = selectedSplit
        } else {
            let node = SidebarNode(
                id: UUID(), spaceID: selected.spaceID, parentID: selected.node.parentID, kind: .split,
                section: selected.node.section, position: selected.node.position, title: "", url: nil,
                originalURL: nil, isExpanded: true, lastActiveAt: Date(), createdAt: Date()
            )
            save { try profileDatabases[node.spaceID]?.save(node) }
            split = Split(node: node)
            splits.append(split)
            selected.place(section: node.section, parentID: split.id, position: FractionalIndex.between(nil, nil))
        }
        let current = panes(of: split).filter { $0 !== tab }
        let anchor = current.firstIndex { $0 === selected } ?? current.count - 1
        let (before, next) = after
            ? (current[anchor].node.position, current.indices.contains(anchor + 1) ? current[anchor + 1].node.position : nil)
            : (anchor > 0 ? current[anchor - 1].node.position : nil, current[anchor].node.position)
        tab.place(section: split.node.section, parentID: split.id, position: FractionalIndex.between(before, next))
        let panes = panes(of: split)
        // A new pane starts with an equal part.
        for pane in panes {
            pane.setShare(nil)
        }
        save { try profileDatabases[split.spaceID]?.save(panes.map(\.node)) }
        if let previousSplit { dissolveIfNeeded(previousSplit) }
        sidebarRevision += 1
        select(tab)
    }

    func canDrop(_ tab: Tab, on target: SplitDropTarget) -> Bool {
        switch target {
        case .insert(let pane, _, _):
            let split = split(of: pane)
            guard tab !== pane, tab.spaceID == pane.spaceID, !tab.isPinned, !pane.isPinned,
                  split == nil || self.split(of: tab) !== split else { return false }
            return split.map { panes(of: $0).count < Self.maxSplitPanes } ?? true
        case .replace(let pane):
            // On a single page it would only show the tab, which a click in the sidebar does.
            guard let split = split(of: pane) else { return false }
            return tab !== pane && tab.spaceID == pane.spaceID && !tab.isPinned && self.split(of: tab) !== split
        }
    }

    /// A tab another window shows moves to this one, and that window shows another tab.
    func drop(_ tab: Tab, on target: SplitDropTarget) {
        guard canDrop(tab, on: target) else { return }
        isTakingTab = true
        defer {
            isTakingTab = false
            // This window's choice only counts once the windows opened before it let go of it.
            let taken = chosenTabs
            for window in otherWindows where window.shownTabs.contains(where: { shown in taken.contains { $0 === shown } }) {
                window.selectTab(after: tab, otherPanes: [], avoiding: taken)
            }
        }
        switch target {
        case .insert(let pane, let after, let isVertical):
            let isNew = split(of: pane) == nil
            select(pane)
            addToSplit(tab, after: after)
            if isNew, let split = split(of: tab), split.isVertical != isVertical { toggleOrientation(split) }
        case .replace(let pane):
            replacePane(pane, with: tab)
        }
    }

    /// The tab takes the pane's place, and the pane's tab leaves the split.
    func replacePane(_ pane: Tab, with tab: Tab) {
        guard let split = split(of: pane) else { return }
        leaveGroup(tab)
        let previousSplit = self.split(of: tab)
        tab.place(section: split.node.section, parentID: split.id, position: pane.node.position)
        tab.setShare(pane.node.share)
        save { try profileDatabases[tab.spaceID]?.save(tab.node) }
        removeFromSplit(pane)
        if let previousSplit { dissolveIfNeeded(previousSplit) }
        sidebarRevision += 1
        select(tab)
    }

    /// Swaps the pane with the one before or after it.
    func movePane(_ tab: Tab, by offset: Int) {
        guard let split = split(of: tab) else { return }
        let panes = panes(of: split)
        guard let index = panes.firstIndex(where: { $0 === tab }), panes.indices.contains(index + offset) else { return }
        let other = panes[index + offset]
        let position = tab.node.position
        tab.place(section: split.node.section, parentID: split.id, position: other.node.position)
        other.place(section: split.node.section, parentID: split.id, position: position)
        save { try profileDatabases[split.spaceID]?.save([tab.node, other.node]) }
        sidebarRevision += 1
    }

    /// The tab leaves its split and goes just after it.
    func removeFromSplit(_ tab: Tab) {
        guard let split = split(of: tab) else { return }
        let siblings = entries(in: split.node.section, parentID: split.node.parentID, spaceID: split.spaceID)
        let after = siblings.first { $0.node.position > split.node.position }?.node.position
        tab.place(section: split.node.section, parentID: split.node.parentID, position: FractionalIndex.between(split.node.position, after))
        tab.setShare(nil)
        save { try profileDatabases[tab.spaceID]?.save(tab.node) }
        dissolveIfNeeded(split)
        sidebarRevision += 1
        if let pane = panes(of: split).first, selectedTab === tab { select(pane) }
    }

    /// Closes the pane's tab, or takes a kept tab out of the split: closing it would only unload it.
    func closePane(_ tab: Tab) {
        if tab.isKept {
            removeFromSplit(tab)
        } else {
            close(tab)
        }
    }

    /// Every tab takes the split's place, in pane order.
    func separate(_ split: Split) {
        let siblings = entries(in: split.node.section, parentID: split.node.parentID, spaceID: split.spaceID)
        var before = siblings.last { $0.node.position < split.node.position }?.node.position
        let after = siblings.first { $0.node.position > split.node.position }?.node.position
        let panes = panes(of: split)
        for pane in panes {
            let position = FractionalIndex.between(before, after)
            before = position
            pane.place(section: split.node.section, parentID: split.node.parentID, position: position)
            pane.setShare(nil)
        }
        save { try profileDatabases[split.spaceID]?.save(panes.map(\.node)) }
        delete(split)
        sidebarRevision += 1
    }

    func toggleOrientation(_ split: Split) {
        split.setVertical(!split.isVertical)
        save { try profileDatabases[split.spaceID]?.save(split.node) }
    }

    /// `shares` are in pane order and add up to 1.
    func setShares(_ shares: [Double], of split: Split) {
        let panes = panes(of: split)
        guard panes.count == shares.count else { return }
        for (pane, share) in zip(panes, shares) {
            pane.setShare(share)
        }
        save { try profileDatabases[split.spaceID]?.save(panes.map(\.node)) }
    }

    /// A split of one tab is no split: the tab takes its place.
    private func dissolveIfNeeded(_ split: Split) {
        let panes = panes(of: split)
        guard panes.count < 2 else { return }
        if let last = panes.first {
            last.place(section: split.node.section, parentID: split.node.parentID, position: split.node.position)
            last.setShare(nil)
            save { try profileDatabases[split.spaceID]?.save(last.node) }
        }
        delete(split)
    }

    /// The node's children are deleted with it, so the tabs must have left it first.
    private func delete(_ split: Split) {
        splits.removeAll { $0 === split }
        save { try profileDatabases[split.spaceID]?.delete(nodeID: split.id) }
    }

    // Import from other browsers.

    /// Each space goes to a new space, or into an existing one when `destinations` names it.
    /// Spaces sharing a profile give new spaces sharing one too, and each space keeps the
    /// extensions it had, to install them again.
    func importSpaces(_ imported: [ImportedSpace], from source: ImportSource, destinations: [String: UUID], includesToday: Bool) {
        var spaceByProfile: [URL: UUID] = [:]
        var favicons: [URL: any SiteIcons] = [:]
        defer { favicons.values.forEach { $0.close() } }
        var shownSpace: UUID?
        let lastSpace = source.lastSpaceID
        for space in imported {
            // A new profile gets the browser's history, passwords and sign-ins. An open one can't.
            let spaceID = destinations[space.id] ?? createSpace(
                name: space.name, icon: space.icon, color: space.color ?? Self.spaceColors[0], theme: space.theme,
                sharingProfileOf: spaceByProfile[space.profileFolder]
            ) { folder in
                source.prepare(folder, from: space.profileFolder)
            }
            if spaceByProfile[space.profileFolder] == nil {
                spaceByProfile[space.profileFolder] = spaceID
            }
            if shownSpace == nil || space.id == lastSpace { shownSpace = spaceID }
            if source.isChromium {
                addImportedExtensions(ImportedExtension.installed(inProfile: space.profileFolder), to: spaceID)
            }
            if source.exportsPasswords { setPasswordExport(from: source, in: spaceID) }
            let icons = favicons[space.profileFolder] ?? source.siteIcons(in: space.profileFolder)
            favicons[space.profileFolder] = icons

            var importer = SidebarImporter(spaceID: spaceID, favicons: icons, cache: faviconCaches[spaceID])
            // The grid takes twelve tabs: the others go first among favorites.
            let pinned = space.pinned.flatMap(\.tabs)
            let room = max(Self.maxPinnedTabs - pinnedTabs(in: spaceID).count, 0)
            importer.add(pinned.prefix(room).map(ImportedItem.tab), section: .pinned, after: entries(in: .pinned, parentID: nil, spaceID: spaceID).last?.node.position)
            importer.add(pinned.dropFirst(room).map(ImportedItem.tab) + space.favorites, section: .favorites,
                         after: entries(in: .favorites, parentID: nil, spaceID: spaceID).last?.node.position)
            if includesToday {
                importer.add(space.today, section: .today, after: entries(in: .today, parentID: nil, spaceID: spaceID).last?.node.position)
            }
            save { try profileDatabases[spaceID]?.save(importer.nodes) }
            for node in importer.nodes {
                switch node.kind {
                case .tab: tabs.append(makeTab(node))
                case .folder: folders.append(Folder(node: node))
                case .split: splits.append(Split(node: node))
                }
            }
        }
        sidebarRevision += 1
        // The space the browser showed last, rather than its first one.
        if let shownSpace { selectedSpaceID = shownSpace }
    }

    /// Each space of a Flux export becomes a new space, with a profile of its own.
    func addSpaces(from export: SpaceExport) {
        var firstSpace: UUID?
        for space in export.spaces {
            let spaceID = createSpace(name: space.name, icon: space.icon, color: space.theme.color, theme: space.theme)
            firstSpace = firstSpace ?? spaceID
            var importer = SidebarImporter(spaceID: spaceID, favicons: ExportedIcons(space.favorites + space.pinned), cache: faviconCaches[spaceID])
            // Named as in Arc: its favorites go to the grid, which takes twelve tabs, and the others
            // go first among favorites, before Arc's pinned tabs.
            let grid = space.favorites.map(\.imported).flatMap(\.tabs).map(ImportedItem.tab)
            importer.add(Array(grid.prefix(Self.maxPinnedTabs)), section: .pinned, after: nil)
            importer.add(grid.dropFirst(Self.maxPinnedTabs) + space.pinned.map(\.imported), section: .favorites, after: nil)
            save { try profileDatabases[spaceID]?.save(importer.nodes) }
            for node in importer.nodes {
                switch node.kind {
                case .tab: tabs.append(makeTab(node))
                case .folder: folders.append(Folder(node: node))
                case .split: splits.append(Split(node: node))
                }
            }
            for folder in folders where folder.spaceID == spaceID && folder.liveSource != nil {
                refresh(folder, marksNewUnread: false)
            }
        }
        sidebarRevision += 1
        if let firstSpace { selectedSpaceID = firstSpace }
    }

    /// A folder shared by a link goes at the end of the space's favorites.
    func addFolder(_ folder: SpaceExport.Item, to spaceID: UUID) {
        var importer = SidebarImporter(spaceID: spaceID, favicons: ExportedIcons([folder]), cache: faviconCaches[spaceID])
        importer.add([folder.imported], section: .favorites, after: entries(in: .favorites, parentID: nil, spaceID: spaceID).last?.node.position)
        save { try profileDatabases[spaceID]?.save(importer.nodes) }
        var added: [Folder] = []
        for node in importer.nodes {
            switch node.kind {
            case .tab: tabs.append(makeTab(node))
            case .folder: added.append(Folder(node: node))
            case .split: splits.append(Split(node: node))
            }
        }
        folders.append(contentsOf: added)
        for folder in added where folder.liveSource != nil { refresh(folder, marksNewUnread: false) }
        selectedSpaceID = spaceID
        sidebarRevision += 1
    }

    func importedExtensions(in spaceID: UUID) -> [ImportedExtension] {
        _ = settingsRevision
        return (try? appDatabase.setting("\(Self.importedExtensionsKey) \(spaceID)"))
            .flatMap { try? JSONDecoder().decode([ImportedExtension].self, from: Data($0.utf8)) } ?? []
    }

    private func addImportedExtensions(_ extensions: [ImportedExtension], to spaceID: UUID) {
        let current = importedExtensions(in: spaceID)
        let all = current + extensions.filter { item in !current.contains { $0.id == item.id } }
        guard all.count > current.count, let data = try? JSONEncoder().encode(all) else { return }
        save { try appDatabase.setSetting("\(Self.importedExtensionsKey) \(spaceID)", to: String(decoding: data, as: UTF8.self)) }
        settingsRevision += 1
    }

    /// The browser whose passwords the space is waiting for, as a file the user exports.
    func passwordExport(in spaceID: UUID) -> String? {
        _ = settingsRevision
        return try? appDatabase.setting("\(Self.passwordExportKey) \(spaceID)")
    }

    private func setPasswordExport(from source: ImportSource, in spaceID: UUID) {
        save { try appDatabase.setSetting("\(Self.passwordExportKey) \(spaceID)", to: source.name) }
        settingsRevision += 1
    }

    func hidePasswordExport(in spaceID: UUID) {
        save { try appDatabase.setSetting("\(Self.passwordExportKey) \(spaceID)", to: nil) }
        settingsRevision += 1
    }

    func isImportedExtensionsCardHidden(in spaceID: UUID) -> Bool {
        _ = settingsRevision
        return (try? appDatabase.setting("\(Self.importedExtensionsCardHiddenKey) \(spaceID)")) == "true"
    }

    func hideImportedExtensionsCard(in spaceID: UUID) {
        save { try appDatabase.setSetting("\(Self.importedExtensionsCardHiddenKey) \(spaceID)", to: "true") }
        settingsRevision += 1
    }

    /// Called with an extension just installed and the space it was installed in.
    var onExtensionInstall: ((InstalledExtension, UUID) -> Void)? {
        get { store.onExtensionInstall }
        set { store.onExtensionInstall = newValue }
    }

    /// The spaces whose profile doesn't have the extension, one per profile. A profile not loaded
    /// yet is read from its files.
    func spacesWithout(extensionID: String) -> [Space] {
        var folders: Set<URL> = []
        return spaces.filter { space in
            let folder = space.profileFolder.standardizedFileURL
            guard folders.insert(folder).inserted else { return false }
            if let list = extensionLists[space.id], list.isLoaded {
                return !list.installedIDs.contains(extensionID)
            }
            return !ImportedExtension.installed(inProfile: space.profileFolder).contains { $0.id == extensionID }
        }
    }

    /// Extensions keep their Chrome Web Store id once installed.
    func isExtensionInstalled(_ id: String, in spaceID: UUID) -> Bool {
        guard let space = spaces.first(where: { $0.id == spaceID }) else { return false }
        return extensionList(forProfile: space.profileFolder)?.extensions.contains { $0.id == id } ?? false
    }

    private func pinnedTabs(in spaceID: UUID) -> [Tab] {
        tabs.filter { $0.spaceID == spaceID && $0.node.section == .pinned && $0.node.parentID == nil }
    }

    func openSelectedTabInChromeWindow() {
        guard let tab = selectedTab else { return }
        selectedProfile.showChromeWindow(withURL: tab.url, title: "Chrome - \(selectedSpace.name)")
    }

    /// Chromium's extension manager, in a tab of the selected space: each space has its own.
    func showExtensionsOfSelectedSpace() {
        showChromePage("chrome://extensions")
    }

    /// Chromium's password manager, which keeps the selected space's passwords on this Mac.
    func showPasswordsOfSelectedSpace() {
        showChromePage("chrome://password-manager")
    }

    var historyOfSelectedSpace: ChromiumHistory? {
        histories[selectedSpaceID]
    }

    func favicon(for url: String) -> NSImage? {
        faviconCaches[selectedSpaceID]?.image(for: url)
    }

    func showHistoryOfSelectedSpace() {
        showChromePage("chrome://history")
    }

    func showClearBrowsingDataOfSelectedSpace() {
        showChromePage("chrome://settings/clearBrowserData")
    }

    /// Shows one of Chromium's pages for a profile in a space using it, the selected one if it does.
    func showChromePage(_ url: String, forProfile folder: URL) {
        let candidates = spaces.filter { $0.profileFolder.standardizedFileURL == folder.standardizedFileURL }
        guard let space = candidates.first(where: { $0.id == selectedSpaceID }) ?? candidates.first else { return }
        selectedSpaceID = space.id
        showChromePage(url)
    }

    /// Selects the space's tab already showing the page, or opens one.
    private func showChromePage(_ url: String) {
        if let tab = tabsInSelectedSpace.first(where: { $0.url.hasPrefix(url) }) {
            select(tab)
        } else {
            newTab(url: url)
        }
    }

    /// Opens a page Chromium wanted to show in a window of its own, as a tab of a space using that
    /// profile, the selected one if it does.
    func openExternalPage(_ url: String, profilePath: String) {
        // Chromium gives the path without the final slash a folder's URL has.
        let components = URL(filePath: profilePath).standardizedFileURL.pathComponents
        let candidates = spaces.filter { $0.profileFolder.standardizedFileURL.pathComponents == components }
        guard let space = candidates.first(where: { $0.id == selectedSpaceID }) ?? candidates.first else { return }
        selectedSpaceID = space.id
        newTab(url: url, in: space.id)
    }

    /// Whether typed text is meant as an address rather than a search.
    static func looksLikeURL(_ text: String) -> Bool {
        if text.contains("://") || text.hasPrefix("about:") {
            return true
        }
        return !text.contains(" ") && (text.contains(".") || text.hasPrefix("localhost"))
    }

    static func normalizedURL(_ text: String) -> String {
        if text.contains("://") || text.hasPrefix("about:") {
            return text
        }
        return (text.hasPrefix("localhost") ? "http://" : "https://") + text
    }

    /// Storage errors are logged rather than shown: the session goes on in memory.
    private func save(_ write: () throws -> Void) {
        do {
            try write()
        } catch {
            Self.logger.error("Saving failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
