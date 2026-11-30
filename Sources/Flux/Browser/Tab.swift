import AppKit
import Observation

@MainActor
@Observable
final class Tab: NSObject, Identifiable {
    let id: UUID
    let spaceID: UUID
    private(set) var url: String
    private(set) var title: String
    /// The name the user gave the tab, over the page's title.
    private(set) var customTitle: String?
    var isEditingTitle = false
    private(set) var favicon: NSImage?
    private(set) var isLoaded = false
    private(set) var canGoBack = false
    private(set) var canGoForward = false
    private(set) var isMuted = false
    /// Sound from the page's audio and video elements. Web Audio goes unnoticed.
    private(set) var isPlayingAudio = false
    /// What the page plays, for the mini player. Nil until something has played in it.
    private(set) var media: TabMedia?
    /// What content blocking stopped on the page shown.
    private(set) var blockedRequestCount = 0
    /// When the page last started playing, so the mini player shows the latest one.
    private(set) var mediaStartedAt: Date?
    /// Closed from the mini player, until the page plays again.
    var isMediaDismissed = false
    /// What the site asks to use, waiting for an answer. Shown under the address while the tab is.
    private(set) var permissionRequest: FLXPermissionRequest?
    /// A card, an address or an IBAN Chromium offers to keep, shown under the address like a
    /// permission request.
    private(set) var saveOffer: FLXSaveOffer?
    /// A page asking for a Bluetooth, USB, HID or serial device.
    private(set) var deviceChooser: FLXDeviceChooser?
    /// 1 at the default size. Chromium keeps it per site, so it changes as the page does.
    private(set) var zoomFactor = 1.0
    private(set) var loadProgress = 1.0
    /// For a live folder's tab, until it is opened.
    private(set) var isUnread = false
    /// How long this page stays loaded unseen, instead of the setting for every tab.
    var sleepDelay: TabSleepDelay? {
        didSet {
            node.sleepDelay = sleepDelay
            onChange?(self)
        }
    }
    /// The page's DevTools while open, shown in its place with the page laid over them.
    private(set) var devTools: FLXPageDevTools?
    /// Where DevTools put the page, from their top left corner.
    private(set) var devToolsPageFrame = CGRect.zero
    /// An extension's side panel, between the page and its DevTools.
    private(set) var sidePanel: FLXBrowserView?
    private(set) var translation: PageTranslation?
    /// While translations are being put in the page.
    private(set) var isTranslating = false
    /// Detected when the page has loaded.
    private(set) var pageLanguage: Locale.Language?

    @ObservationIgnored private(set) lazy var finder = PageFinder { [weak self] in self?.loadedView }
    /// The stored form of the tab, kept in step with the properties above.
    @ObservationIgnored private(set) var node: SidebarNode
    /// Called after the URL or title changed, to save the tab.
    @ObservationIgnored var onChange: ((Tab) -> Void)?
    /// Called when the page opens a link in a new tab or window, with the new page.
    @ObservationIgnored var onOpenPage: ((Tab, FLXBrowserView, FLXOpenDisposition) -> Void)?
    /// Chromium brought the page forward while it wasn't shown.
    @ObservationIgnored var onRequestShow: ((Tab) -> Void)?
    /// Called when the page was opened only to download a file, and is left empty.
    @ObservationIgnored var onDownloadOnly: ((Tab) -> Void)?
    @ObservationIgnored private let profile: FLXProfile
    @ObservationIgnored private let favicons: FaviconCache
    @ObservationIgnored private var loadedView: FLXBrowserView?
    /// Where the page was scrolled before Flux quit or the tab was unloaded, until it has loaded.
    @ObservationIgnored private var scrollToRestore: Double?
    @ObservationIgnored private var menuItems: [PageMenuItem] = []
    /// The pages before and after those Chromium knows, from before Flux restarted or the tab
    /// was unloaded, or left behind when the tab went to one of them.
    @ObservationIgnored private var outsideHistory: NavigationHistory
    /// Chromium's last page when its history was last read. A new one means a page was opened
    /// after the current one, which drops the pages that were after it.
    @ObservationIgnored private var lastChromiumEntryID: Int?
    /// Set while a page Chromium doesn't know loads, until its history is cleared.
    @ObservationIgnored private var isLeavingChromiumHistory = false
    /// CEF only updates the page's own canGoBack and canGoForward when a load ends, so they are
    /// wrong once its history is cleared.
    @ObservationIgnored private var chromiumCanGoBack = false
    @ObservationIgnored private var chromiumCanGoForward = false

    private enum PageMenuItem {
        case translateSelection, translatePage, showOriginal
    }

    /// `page` is a page already created, opened by another tab.
    init(node: SidebarNode, profile: FLXProfile, favicons: FaviconCache, page: FLXBrowserView? = nil) {
        id = node.id
        spaceID = node.spaceID
        url = node.url ?? ""
        title = node.title
        customTitle = node.customTitle
        sleepDelay = node.sleepDelay
        isUnread = node.isUnread
        self.node = node
        self.profile = profile
        self.favicons = favicons
        favicon = favicons.image(for: node.url ?? "")
        outsideHistory = node.history ?? NavigationHistory()
        canGoBack = !outsideHistory.back.isEmpty
        canGoForward = !outsideHistory.forward.isEmpty
        super.init()
        if let page {
            page.delegate = self
            loadedView = page
            isLoaded = true
        }
    }

    /// Created on first use, so tabs restored at launch don't load their page until shown.
    var browserView: FLXBrowserView {
        if let loadedView {
            return loadedView
        }
        let view = FLXBrowserView(url: url, profile: profile)
        view.delegate = self
        view.isAudioMuted = isMuted
        scrollToRestore = node.scrollY
        outsideHistory = node.history ?? NavigationHistory()
        lastChromiumEntryID = nil
        isLeavingChromiumHistory = false
        (chromiumCanGoBack, chromiumCanGoForward) = (false, false)
        loadedView = view
        isLoaded = true
        return view
    }

    var displayTitle: String {
        customTitle ?? (title.isEmpty ? url : title)
    }

    /// An empty name gives the tab its page's title back.
    func rename(_ name: String) {
        customTitle = name.isEmpty ? nil : name
        node.customTitle = customTitle
    }

    var isPinned: Bool {
        node.section == .pinned
    }

    /// Pinned tabs and favorites stay in the sidebar until removed. Today's tabs go when closed.
    var isKept: Bool {
        node.section != .today
    }

    /// True for a kept tab that has navigated away from the page it was kept on.
    var hasLeftOriginalURL: Bool {
        guard isKept, let originalURL = node.originalURL else { return false }
        return originalURL != url
    }

    func load(_ url: String) {
        browserView.loadURL(url)
        update(url: url)
    }

    func send(_ command: MediaCommand) {
        switch command {
        case .play: loadedView?.sendMediaCommand("play", value: 0)
        case .pause: loadedView?.sendMediaCommand("pause", value: 0)
        case .previous: loadedView?.sendMediaCommand("previous", value: 0)
        case .next: loadedView?.sendMediaCommand("next", value: 0)
        case .volume(let volume): loadedView?.sendMediaCommand("volume", value: volume)
        }
    }

    /// Nil closes the offer without an answer.
    func answerSaveOffer(_ saves: Bool?) {
        guard let offer = saveOffer else { return }
        saveOffer = nil
        switch saves {
        case true?: offer.save()
        case false?: offer.decline()
        case nil: offer.ignore()
        }
    }

    /// Nil cancels the request.
    func chooseDevice(at index: Int?) {
        guard let chooser = deviceChooser else { return }
        deviceChooser = nil
        if let index { chooser.selectOption(at: UInt(index)) } else { chooser.cancel() }
    }

    /// Nil closes the request without an answer.
    func answerPermission(_ allows: Bool?) {
        guard let request = permissionRequest else { return }
        permissionRequest = nil
        switch allows {
        case true?: request.allow()
        case false?: request.block()
        case nil: request.dismiss()
        }
    }

    func toggleMute() {
        isMuted.toggle()
        browserView.isAudioMuted = isMuted
    }

    func zoom(_ zoom: FLXZoom) {
        browserView.zoom(zoom)
        refreshZoom()
    }

    func refreshZoom() {
        guard let loadedView else { return }
        zoomFactor = loadedView.zoomFactor
    }

    func goBack() {
        let page = browserView
        if chromiumCanGoBack {
            page.goBack()
            return
        }
        guard !outsideHistory.back.isEmpty else { return }
        readChromiumHistory(of: page) { [weak self] chromium in
            guard let self, let chromium, let entry = outsideHistory.back.popLast() else { return }
            outsideHistory.back += chromium.back
            outsideHistory.forward = chromium.fromCurrent + outsideHistory.forward
            leaveChromiumHistory(for: entry)
        }
    }

    func goForward() {
        let page = browserView
        if chromiumCanGoForward {
            page.goForward()
            return
        }
        guard !outsideHistory.forward.isEmpty else { return }
        readChromiumHistory(of: page) { [weak self] chromium in
            guard let self, let chromium, !outsideHistory.forward.isEmpty else { return }
            let entry = outsideHistory.forward.removeFirst()
            outsideHistory.back += chromium.upToCurrent
            outsideHistory.forward = chromium.forward + outsideHistory.forward
            leaveChromiumHistory(for: entry)
        }
    }

    /// Chromium would put the page after the one shown, so its history is cleared once the page
    /// has loaded, and Flux keeps every other page.
    private func leaveChromiumHistory(for entry: NavigationHistory.Entry) {
        outsideHistory = outsideHistory.limited()
        lastChromiumEntryID = nil
        isLeavingChromiumHistory = true
        load(entry.url)
        updateNavigationState()
    }

    private func readChromiumHistory(of page: FLXBrowserView, completion: @escaping (PageNavigationEntries?) -> Void) {
        page.sendDevToolsMethod("Page.getNavigationHistory", params: nil) { result in
            completion(PageNavigationEntries(result))
        }
    }

    /// Saves the whole history with the tab.
    private func recordHistory() {
        guard let page = loadedView, !isLeavingChromiumHistory else { return }
        readChromiumHistory(of: page) { [weak self] chromium in
            guard let self, page === loadedView, !isLeavingChromiumHistory,
                  let chromium, let last = chromium.entries.last else { return }
            if let lastChromiumEntryID, lastChromiumEntryID != last.id {
                outsideHistory.forward = []
            }
            lastChromiumEntryID = last.id
            chromiumCanGoBack = chromium.currentIndex > 0
            chromiumCanGoForward = chromium.currentIndex < chromium.entries.count - 1
            let history = NavigationHistory(back: outsideHistory.back + chromium.back, forward: chromium.forward + outsideHistory.forward).limited()
            updateNavigationState()
            guard history != node.history ?? NavigationHistory() else { return }
            node.history = history.isEmpty ? nil : history
            onChange?(self)
        }
    }

    private func updateNavigationState() {
        canGoBack = chromiumCanGoBack || !outsideHistory.back.isEmpty
        canGoForward = chromiumCanGoForward || !outsideHistory.forward.isEmpty
    }

    /// Shows a tool of the page's DevTools, opening them on it if they are closed.
    func show(_ tool: DevTool) {
        if tool == .picker {
            browserView.showElementPicker()
        } else {
            browserView.showDevTools(onPanel: tool.panel)
        }
    }

    /// The page's result, when it is a string. A page left while the script runs never answers,
    /// so the wait ends after a few seconds.
    func evaluate(_ script: String) async -> String? {
        await withCheckedContinuation { continuation in
            var isDone = false
            let finish = { (value: String?) in
                guard !isDone else { return }
                isDone = true
                continuation.resume(returning: value)
            }
            browserView.evaluateJavaScript(script) { value in finish(value as? String) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { finish(nil) }
        }
    }

    var canTranslatePage: Bool {
        PageTranslator.shared.isAvailable && translation == nil && !(pageLanguage.map { PageTranslator.sameLanguage($0, PageTranslator.targetLanguage(for: profile)) } ?? false)
    }

    func translatePage() {
        let target = PageTranslator.targetLanguage(for: profile)
        Task {
            if pageLanguage == nil { await detectPageLanguage() }
            guard let source = pageLanguage, !PageTranslator.sameLanguage(source, target) else { return }
            translation = PageTranslation(source: source, target: target)
            PageTranslator.shared.start(self)
        }
    }

    func showOriginal() {
        translation = nil
        PageTranslator.shared.stop(self)
        browserView.evaluateJavaScript(PageTranslationScript.restore) { _ in }
    }

    func setTranslating(_ isTranslating: Bool) {
        self.isTranslating = isTranslating
    }

    func translationFailed(_ error: Error) {
        translation = nil
        isTranslating = false
        guard let window = MainWindow.active else { return }
        Toast.show(error.localizedDescription, over: window)
    }

    private struct LanguageSample: Decodable {
        let lang: String
        let text: String
    }

    private func detectPageLanguage() async {
        guard let json = await evaluate(PageTranslationScript.sample),
              let sample = try? JSONDecoder().decode(LanguageSample.self, from: Data(json.utf8)) else { return }
        pageLanguage = PageTranslator.language(ofText: sample.text, declared: sample.lang)
        // Pages in the same language go on being translated, others are left as they are.
        guard let translation else { return }
        if let pageLanguage, !PageTranslator.sameLanguage(pageLanguage, translation.source) {
            self.translation = nil
            PageTranslator.shared.stop(self)
        } else {
            PageTranslator.shared.start(self)
        }
    }

    /// The same extension's panel closes, as its button toggles it in Chrome. Another one's
    /// takes its place.
    func showSidePanel(_ url: String) {
        if let current = sidePanel {
            current.close()
            sidePanel = nil
            if URL(string: current.currentURL)?.host() == URL(string: url)?.host() { return }
        }
        sidePanel = FLXBrowserView(embeddedWithURL: url, profile: profile)
    }

    var sidePanelExtensionID: String? {
        sidePanel.flatMap { URL(string: $0.currentURL)?.host() }
    }

    func closeSidePanel() {
        sidePanel?.close()
        sidePanel = nil
    }

    /// Only this site's cookies, then the page loads again without them.
    func clearCookiesAndReload() {
        guard let url = URL(string: url), let scheme = url.scheme, let host = url.host() else { return }
        let origin = url.port.map { "\(scheme)://\(host):\($0)" } ?? "\(scheme)://\(host)"
        let page = browserView
        page.sendDevToolsMethod("Storage.clearDataForOrigin", params: ["origin": origin, "storageTypes": "cookies"]) { _ in
            page.reload()
        }
    }

    func goBackToOriginalURL() {
        guard let originalURL = node.originalURL else { return }
        load(originalURL)
    }

    func setShare(_ share: Double?) {
        node.share = share
    }

    func markActive() {
        node.lastActiveAt = Date()
        onChange?(self)
    }

    func setUnread(_ isUnread: Bool) {
        guard isUnread != self.isUnread else { return }
        self.isUnread = isUnread
        node.isUnread = isUnread
        onChange?(self)
    }

    /// An item renamed in its live folder's source. An open page keeps its own title.
    func renameLiveItem(_ title: String) {
        guard !isLoaded, title != self.title else { return }
        self.title = title
        node.title = title
        onChange?(self)
    }

    func setGlobalTileID(_ id: UUID?) {
        node.globalTileID = id
        onChange?(self)
    }

    func setLastActive(_ date: Date?) {
        node.lastActiveAt = date
        onChange?(self)
    }

    /// For a tab heading a group.
    func setExpanded(_ isExpanded: Bool) {
        node.isExpanded = isExpanded
    }

    func place(section: SidebarNode.Section, parentID: UUID?, position: String) {
        if section == .today {
            node.originalURL = nil
            // Counts as seen now, or a tab kept long ago would be archived right away.
            if node.section != .today { node.lastActiveAt = Date() }
        } else if node.section == .today {
            node.originalURL = url
        }
        node.section = section
        node.parentID = parentID
        node.position = position
    }

    /// Frees the page's memory. The tab stays and loads again when shown, where it was scrolled.
    func unload() {
        guard let view = loadedView else { return }
        loadedView = nil
        isLoaded = false
        isPlayingAudio = false
        media = nil
        answerPermission(nil)
        outsideHistory = node.history ?? NavigationHistory()
        (chromiumCanGoBack, chromiumCanGoForward) = (false, false)
        updateNavigationState()
        saveScrollPosition(of: view) { view.close() }
    }

    func saveScrollPosition(completion: @escaping () -> Void = {}) {
        guard let loadedView else { return completion() }
        saveScrollPosition(of: loadedView, completion: completion)
    }

    private func saveScrollPosition(of view: FLXBrowserView, completion: @escaping () -> Void) {
        let url = url
        view.evaluateJavaScript("window.scrollY") { [weak self] value in
            if let self, self.url == url, let y = value as? Double {
                self.node.scrollY = y > 0 ? y : nil
                self.onChange?(self)
            }
            completion()
        }
    }

    /// Set while the page's video is in the picture-in-picture window Flux asked for.
    @ObservationIgnored private var isInPictureInPicture = false

    /// Moves the playing video to Chromium's picture-in-picture window, when the tab is left.
    /// Chromium's own automatic picture-in-picture follows its tab strip, where each of Flux's pages
    /// stays the active tab of a window of its own, so it never sees the tab left.
    func enterPictureInPicture(completion: @escaping () -> Void = {}) {
        guard let loadedView else { return completion() }
        let script = """
            (async () => {
              if (document.pictureInPictureElement) return false;
              // A video muted later, as a stream may be, counts. Decorative ones loop or are muted
              // in the HTML, which players aren't.
              const video = [...document.querySelectorAll('video')]
                .filter((video) => !video.paused && !video.ended && !video.loop && !video.defaultMuted
                  && video.offsetWidth >= 320 && video.duration >= 5 && video.readyState > 2
                  && !video.disablePictureInPicture)
                .sort((a, b) => b.offsetWidth * b.offsetHeight - a.offsetWidth * a.offsetHeight)[0];
              if (!video) return false;
              await video.requestPictureInPicture();
              return true;
            })()
            """
        // Picture-in-picture needs a user gesture, which DevTools can make the script count as.
        loadedView.sendDevToolsMethod("Runtime.evaluate", params: [
            "expression": script, "userGesture": true, "awaitPromise": true, "returnByValue": true,
        ]) { [weak self] result in
            if (result?["result"] as? [String: Any])?["value"] as? Bool == true { self?.isInPictureInPicture = true }
            completion()
        }
    }

    /// Puts the video back in the page when the tab shows again.
    func exitPictureInPicture() {
        guard isInPictureInPicture, let loadedView else { return }
        isInPictureInPicture = false
        loadedView.evaluateJavaScript("document.pictureInPictureElement && document.exitPictureInPicture()") { _ in }
    }

    func close() {
        loadedView?.close()
    }

    private func update(url: String? = nil, title: String? = nil) {
        if let url {
            if url != node.url { node.scrollY = nil }
            self.url = url
            node.url = url
            favicon = favicons.image(for: url) ?? favicon
        }
        if let title {
            self.title = title
            node.title = title
        }
        onChange?(self)
    }
}

extension Tab: FLXBrowserViewDelegate {
    func browserView(_ browserView: FLXBrowserView, didChangeURL url: String) {
        update(url: url)
        refreshZoom()
        recordHistory()
    }

    func browserView(_ browserView: FLXBrowserView, didChangeTitle title: String) {
        update(title: title)
        recordHistory()
    }

    func browserView(_ browserView: FLXBrowserView, didOpenPage page: FLXBrowserView, disposition: FLXOpenDisposition) {
        onOpenPage?(self, page, disposition)
    }

    func browserView(_ browserView: FLXBrowserView, didOpen devTools: FLXPageDevTools) {
        devToolsPageFrame = devTools.pageFrame
        devTools.onPageFrameChange = { [weak self, weak devTools] in
            guard let devTools else { return }
            self?.devToolsPageFrame = devTools.pageFrame
        }
        self.devTools = devTools
    }

    func browserViewDidCloseDevTools(_ browserView: FLXBrowserView) {
        devTools = nil
        devToolsPageFrame = .zero
    }

    func browserViewDidOpenOnlyDownload(_ browserView: FLXBrowserView) {
        onDownloadOnly?(self)
    }

    func browserViewDidChangeNavigationState(_ browserView: FLXBrowserView) {
        chromiumCanGoBack = browserView.canGoBack
        chromiumCanGoForward = browserView.canGoForward
        updateNavigationState()
    }

    func browserView(_ browserView: FLXBrowserView, contextMenuItemsForSelectedText selectedText: String) -> [String] {
        menuItems = selectedText.isEmpty ? [] : [.translateSelection]
        if translation != nil {
            menuItems.append(.showOriginal)
        } else if canTranslatePage {
            menuItems.append(.translatePage)
        }
        let language = Locale.current.localizedString(forLanguageCode: PageTranslator.targetLanguage(for: profile).languageCode?.identifier ?? "") ?? ""
        return menuItems.map { item in
            switch item {
            case .translateSelection: String(localized: "Translate Selection")
            case .translatePage: String(localized: "Translate Page into \(language)")
            case .showOriginal: String(localized: "Show Original")
            }
        }
    }

    func browserView(_ browserView: FLXBrowserView, didChooseContextMenuItemAt index: Int, selectedText: String, point: NSPoint) {
        guard menuItems.indices.contains(index) else { return }
        switch menuItems[index] {
        case .translateSelection: SelectionTranslation.show(selectedText, at: point)
        case .translatePage: translatePage()
        case .showOriginal: showOriginal()
        }
    }

    func browserView(_ browserView: FLXBrowserView, didChangeAudible audible: Bool) {
        isPlayingAudio = audible
    }

    func browserView(_ browserView: FLXBrowserView, didRequestPermission request: FLXPermissionRequest) {
        answerPermission(nil)
        request.onCancel = { [weak self, weak request] in
            guard let self, self.permissionRequest === request else { return }
            self.permissionRequest = nil
        }
        permissionRequest = request
    }

    func browserView(_ browserView: FLXBrowserView, didOfferToSave offer: FLXSaveOffer) {
        answerSaveOffer(nil)
        saveOffer = offer
    }

    func browserView(_ browserView: FLXBrowserView, didRequestDevice chooser: FLXDeviceChooser) {
        chooseDevice(at: nil)
        chooser.onCancel = { [weak self, weak chooser] in
            guard let self, self.deviceChooser === chooser else { return }
            self.deviceChooser = nil
        }
        deviceChooser = chooser
    }

    func browserViewDidChangeBlockedRequestCount(_ browserView: FLXBrowserView) {
        blockedRequestCount = browserView.blockedRequestCount
    }

    func browserView(_ browserView: FLXBrowserView, didChangeMedia media: [String: Any]?) {
        let new = media.map(TabMedia.init)
        if new?.isPlaying == true, self.media?.isPlaying != true {
            mediaStartedAt = Date()
            isMediaDismissed = false
        }
        self.media = new
    }

    func browserView(_ browserView: FLXBrowserView, didFindMatches count: Int, activeMatch: Int) {
        finder.update(matchCount: count, activeMatch: activeMatch)
    }

    func browserViewDidRequestShow(_ browserView: FLXBrowserView) {
        onRequestShow?(self)
    }

    func browserView(_ browserView: FLXBrowserView, didChangeLoadProgress progress: Double) {
        loadProgress = progress
    }

    func browserViewDidFinishLoading(_ browserView: FLXBrowserView) {
        finder.pageDidLoad()
        refreshZoom()
        if isLeavingChromiumHistory {
            browserView.sendDevToolsMethod("Page.resetNavigationHistory", params: nil) { [weak self] _ in
                self?.isLeavingChromiumHistory = false
                self?.recordHistory()
            }
        }
        Task { await detectPageLanguage() }
        guard let y = scrollToRestore else { return }
        scrollToRestore = nil
        browserView.evaluateJavaScript("window.scrollTo(0, \(y))") { _ in }
    }

    /// For a tab that has not loaded its page yet, the icon another tab of the same site has.
    func useFavicon(_ favicon: NSImage) {
        guard self.favicon == nil else { return }
        self.favicon = favicon
        favicons.store(favicon, for: url)
    }

    func browserView(_ browserView: FLXBrowserView, didChangeFavicon favicon: NSImage) {
        self.favicon = favicon
        favicons.store(favicon, for: url)
    }
}
