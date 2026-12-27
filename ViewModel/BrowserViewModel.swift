// This file is part of Kiwix for iOS & macOS.
//
// Kiwix is free software; you can redistribute it and/or modify it
// under the terms of the GNU General Public License as published by
// the Free Software Foundation; either version 3 of the License, or
// any later version.
//
// Kiwix is distributed in the hope that it will be useful, but
// WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU
// General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with Kiwix; If not, see https://www.gnu.org/licenses/.

import Combine
import CoreData
import CoreLocation
import WebKit
import Defaults
import os
import CoreKiwix

// swiftlint:disable file_length
// swiftlint:disable:next type_body_length
@MainActor final class BrowserViewModel: NSObject, ObservableObject,
                              WKNavigationDelegate, WKScriptMessageHandler, WKUIDelegate,
                              NSFetchedResultsControllerDelegate {

    private static var cache: OrderedCache<NSManagedObjectID, BrowserViewModel>?

    static func getCached(tabID: NSManagedObjectID) -> BrowserViewModel {
        if let cachedModel = cache?.findBy(key: tabID) {
            return cachedModel
        }
        if cache == nil {
            cache = .init()
        }
        let viewModel = BrowserViewModel(tabID: tabID)
        cache?.removeValue(forKey: tabID)
        cache?.setValue(viewModel, forKey: tabID)
        return viewModel
    }

    static func purgeCache() {
        Task { @MainActor in
            cache?.removeOlderThan(Date.now.advanced(by: -360)) // 6 minutes
        }
    }
    
    /// Stores the current state of the web view of a tab, if it is still in the cache,
    /// so that a tab about to be closed can be reopened where it was left
    /// - Parameter tabID: the tab to store the state of
    @MainActor static func persistStateIfCached(tabID: NSManagedObjectID) async {
        guard let browserViewModel = cache?.findBy(key: tabID) else { return }
        await browserViewModel.persistState()
    }

    /// Stores the current state of all the web views around,
    /// so that the tabs about to be closed can be reopened where they were left
    @MainActor static func persistStateOfCachedTabs() async {
        for browserViewModel in cache?.values ?? [] {
            await browserViewModel.persistState()
        }
    }

    nonisolated static func destroyTabById(id: NSManagedObjectID) {
        Task { @MainActor in
            if let browserViewModel = cache?.findBy(key: id) {
                await browserViewModel.destroy()
                cache?.removeValue(forKey: id)
            }
        }
    }

    nonisolated static func keepOnlyTabsByIds(_ ids: Set<NSManagedObjectID>) {
        Task { @MainActor in
            if let cache {
                for browser in cache.removeNotMatchingWith(keys: ids) {
                    await browser.destroy()
                }
            }
        }
    }
    
    // MARK: - Properties

    @Published private(set) var isLoading: Bool?
    @Published private(set) var canGoBack = false
    @Published private(set) var canGoForward = false
    @Published private(set) var articleTitle: String = ""
    @Published var zimFileName: String = ""
    @Published private(set) var articleBookmarked = false
    @Published private(set) var outlineItems = [OutlineItem]()
    @Published private(set) var outlineItemTree = [OutlineItem]()
    @MainActor @Published private(set) var hasURL: Bool = false
    @MainActor @Published private(set) var url: URL? {
        didSet {
            if !FeatureFlags.hasLibrary, url == nil {
                loadMainArticle()
            }
            if url != oldValue {
                bookmarkFetchedResultsController.fetchRequest.predicate = Self.bookmarksPredicateFor(url: url)
                try? bookmarkFetchedResultsController.performFetch()
            }
            hasURL = url != nil
        }
    }
    @MainActor var zimFileId: UUID? { url?.zimFileID }
    @Published var externalURL: URL?
    private var metaData: URLContentMetaData?
    private let cookieStore = CookieStore.shared

#if os(macOS)
    private var windowURLs: [URL] {
        UserDefaults.standard[.windowURLs]
    }
#endif
    let webView: WKWebView
    let tabID: NSManagedObjectID
    private var geolocationService: GeolocationService?
    private var isLoadingObserver: NSKeyValueObservation?
    private var canGoBackObserver: NSKeyValueObservation?
    private var canGoForwardObserver: NSKeyValueObservation?
    private var titleURLObserver: AnyCancellable?
    private let bookmarkFetchedResultsController: NSFetchedResultsController<Bookmark>
    /// Maps to injected javascript: window.webkit?.messageHandlers.*
    private let jsHandlers = ["headings", "geolocation", "scrollHandler", "zimCookies"]

    // MARK: - Lifecycle

    // swiftlint:disable:next function_body_length
    @MainActor private init(tabID: NSManagedObjectID) {
        self.tabID = tabID
        webView = WKWebView(frame: .zero, configuration: WebViewConfiguration())
        if !Bundle.main.isProduction {
                webView.isInspectable = true
        }
        // Bookmark fetching:
        bookmarkFetchedResultsController = NSFetchedResultsController(
            fetchRequest: Bookmark.fetchRequest(), // initially empty
            managedObjectContext: Database.shared.viewContext,
            sectionNameKeyPath: nil,
            cacheName: nil
        )
        super.init()

        bookmarkFetchedResultsController.delegate = self

        // configure web view
        webView.allowsBackForwardNavigationGestures = true
        webView.configuration.defaultWebpagePreferences.preferredContentMode = .mobile // for font adjustment to work
        jsHandlers.forEach { handler in
            webView.configuration.userContentController.removeScriptMessageHandler(forName: handler)
            webView.configuration.userContentController.add(self, name: handler)
        }
        webView.navigationDelegate = self
        webView.uiDelegate = self

        restoreBy(tabID: tabID)

        // get outline items if something is already loaded
        if webView.url != nil {
            webView.evaluateJavaScript("getOutlineItems();")
        }

        // setup web view property observers
        canGoBackObserver = webView.observe(\.canGoBack, options: .initial) { [weak self] webView, _ in
            Task { [weak self] in
                await MainActor.run { [weak self] in
                    self?.canGoBack = webView.canGoBack
                }
            }
        }
        canGoForwardObserver = webView.observe(\.canGoForward, options: .initial) { [weak self] webView, _ in
            Task { [weak self] in
                await MainActor.run { [weak self] in
                    self?.canGoForward = webView.canGoForward
                }
            }
        }
        titleURLObserver = Publishers.CombineLatest(
            webView.publisher(for: \.title, options: .initial),
            webView.publisher(for: \.url, options: .initial)
        )
        .receive(on: DispatchQueue.main)
        .sink { [weak self] title, url in
            guard let title, let url else { return }
            self?.didUpdate(title: title, url: url)
        }
        isLoadingObserver = webView.observe(\.isLoading, options: .new) { [weak self] _, change in
            Task { @MainActor [weak self] in
                if change.newValue != self?.isLoading {
                    self?.isLoading = change.newValue
                }
                if change.newValue == false {
                    BrowserTabPreloader.shared.didLoadFirstBrowserTab()
                }
            }
        }
    }
    
    deinit {
        debugPrint("🧨 BrowserViewModel deinit 🧨")
    }

    @MainActor
    func destroy() async {
        bookmarkFetchedResultsController.delegate = nil
        canGoBackObserver?.invalidate()
        canGoForwardObserver?.invalidate()
        titleURLObserver?.cancel()
        isLoadingObserver?.invalidate()
        geolocationService?.stopAll()
        let contentController = webView.configuration.userContentController
        jsHandlers.forEach { handler in
            contentController.removeScriptMessageHandler(forName: handler)
        }
        contentController.removeAllUserScripts()
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        #if os(iOS)
        webView.scrollView.delegate = nil
        #endif
        await clear()
    }

    @MainActor
    func clear() async {
        await webView.setAllMediaPlaybackSuspended(true)
        await webView.closeAllMediaPresentations()
        webView.stopLoading()
        url = nil
        articleTitle = ""
        zimFileName = ""
        outlineItems = []
        outlineItemTree = []
        // !important to make the webView disappear,
        // until new content is not starting to load
        // as complete clear of webView is not possible
        isLoading = nil
    }

    /// Get the webpage in a binary format
    /// - Returns: PDF of the current page (if text type) or binary data of the content
    /// and the file extension, if known
    func pageDataWithExtension() async -> (Data, String?)? {
        if metaData?.isTextType == true,
           let pdfData = try? await webView.pdf() {
            return (pdfData, metaData?.exportFileExtension)
        } else if let url = webView.url,
                  let contentData = await ZimFileService.shared.getURLContent(url: url)?.data {
            let pathExtesion = url.pathExtension
            let fileExtension: String?
            if !pathExtesion.isEmpty {
                fileExtension = pathExtesion
            } else {
                fileExtension = metaData?.exportFileExtension
            }
            return (contentData, fileExtension)
        }
        return nil
    }

    func forceLoadingState() {
        isLoading = true
    }

    private func didUpdate(title: String, url: URL) {
        let zimFile: ZimFile? = {
            guard let zimFileID = url.zimFileID else { return nil }
            return try? Database.shared.viewContext.fetch(ZimFile.fetchRequest(fileID: zimFileID)).first
        }()

        Task { @MainActor in
            metaData = await ZimFileService.shared.getContentMetaData(url: url)
            if title.isEmpty {
                articleTitle = metaData?.zimTitle ?? ""
            } else {
                articleTitle = title
            }
            // update view model
            zimFileName = zimFile?.name ?? ""
            self.url = url

            // update tab data
            let context = Database.shared.viewContext
            if let tab = try? context.existingObject(with: tabID) as? Tab {
                tab.title = articleTitle
#if os(iOS)
                // navigating from empty tab to a zimfile
                let isNavigatingAwayFromEmptyTab = tab.zimFile == nil && zimFile != nil
                if isNavigatingAwayFromEmptyTab {
                    // set back the date of creation of this tab to now
                    // new tabs are created with a distant future date
                    // so they always come first
                    tab.created = Date()
                }
                defer {
                    if isNavigatingAwayFromEmptyTab {
                        NotificationCenter.default.post(name: .enforceOneEmptyTab, object: nil)
                    }
                }
#endif
                tab.zimFile = zimFile
            }
            HistoryService.record(url: url, title: articleTitle, zimFile: zimFile, in: context)
            if context.hasChanges {
                try? context.save()
            }
            #if os(macOS)
            disableVideoContextMenu()
            #endif
        }
    }

    @MainActor
    func updateLastOpened() async {
        let currentTabID = tabID
        await Database.shared.viewContext.perform {
            let context = Database.shared.viewContext
            guard let tab = try? context.existingObject(with: currentTabID) as? Tab else {
                return
            }
            tab.lastOpened = Date()
            try? context.save()
        }
    }

    @MainActor
    func persistState() async {
        let webData = webView.interactionState as? Data
        let currentTabID = tabID
        await Database.shared.viewContext.perform {
            let context = Database.shared.viewContext
            guard let tab = try? context.existingObject(with: currentTabID) as? Tab else {
                return
            }
            tab.interactionState = webData
            if context.hasChanges {
                try? context.save()
            }
        }
    }

    // MARK: - Content Loading
    @MainActor
    func load(url: URL) {
        guard webView.url != url else {
            return
        }
        webView.load(URLRequest(url: url))
        self.url = url
    }
    
    private func injectCookiesFor(url: URL) {
        if let zimFileID = url.zimFileID, let jsScript = injectCookieJSScriptFor(zimFileID: zimFileID) {
            webView.evaluateJavaScript(jsScript) { _, error in
                if let error {
                    Log.Cookies.error("unable to inject zimCookies: \(error.localizedDescription, privacy: .public)")
                } else {
                    Log.Cookies.debug("injected cookies for: \(zimFileID.uuidString)\n\(jsScript)")
                }
            }
        }
    }
    
    private func injectCookieJSScriptFor(zimFileID: UUID) -> String? {
        guard let jsonValues: String = cookieStore.getAllFor(zimFileID: zimFileID) else {
            Log.Cookies.debug("no ZIM Cookies for: \(zimFileID.uuidString)")
            return nil
        }
        return "setZIMCookies(\(String(reflecting: jsonValues)));"
    }

    @MainActor
    func loadRandomArticle(zimFileID: UUID? = nil) {
        let zimFileID = zimFileID ?? webView.url?.zimFileID
        Task { @ZimActor [weak self] in
            guard let url = ZimFileService.shared.getRandomPageURL(zimFileID: zimFileID) else { return }
            await MainActor.run { [weak self] in
                self?.load(url: url)
            }
        }
    }

    @MainActor
    func loadMainArticle(zimFileID: UUID? = nil) {
        let zimFileID = zimFileID ?? webView.url?.zimFileID
        Task { @ZimActor [weak self] in
            guard let url = ZimFileService.shared.getMainPageURL(zimFileID: zimFileID) else { return }
            await MainActor.run { [weak self] in
                self?.load(url: url)
            }
        }
    }

    private func restoreBy(tabID: NSManagedObjectID) {
        if let tab = try? Database.shared.viewContext.existingObject(with: tabID) as? Tab {
            webView.interactionState = tab.interactionState
            if webView.url != nil {
                // make sure category(.list) is not displayed
                // while restoring a tab
                isLoading = true
            }
            Task { [weak self] in
                await MainActor.run { [weak self] in
                    self?.url = self?.webView.url
                    if let webURL = self?.webView.url, webURL.isKiwixURL {
                        self?.load(url: webURL)
                    }
                }
            }
        }
    }

    // MARK: - Video fixes
    func pauseVideoWhenNotInPIP() {
        // webView.pauseAllMediaPlayback() is not good enough
        // as that pauses in Picture in Picture mode as well.
        // Detecting PiP on a AVPictureInPictureController created by WKWebView
        // is currently non-trivial from the swift side
        webView.evaluateJavaScript("pauseVideoWhenNotInPIP();")
    }

    @MainActor
    func refreshVideoState() {
        Task { [weak webView] in
            await MainActor.run { [weak webView] in
                webView?.evaluateJavaScript("refreshVideoState();")
            }
        }
    }

    #if os(macOS)
    /// Disable the right-click context menu on video components
    @MainActor
    func disableVideoContextMenu() {
        webView.evaluateJavaScript("disableVideoContextMenu();")
    }
    #endif

    // MARK: - New Tab Creation

#if os(macOS)
    @MainActor
    @discardableResult func createNewWindow(with url: URL) -> Bool {
        guard let currentWindow = NSApp.keyWindow,
              let windowController = currentWindow.windowController else { return false }
        let context = Database.shared.viewContext
        // create a new Tab DB object, and a new BrowserViewModel (which creates a new WKWebView)
        // and pre-load the url into that
        let newTab = NavigationViewModel.makeTab(context: context)
        let newTabID = newTab.objectID
        BrowserViewModel.getCached(tabID: newTabID).load(url: url)

        // store the tabID statically, so that the new window can pick it up
        NavigationViewModel.tabIDToUseOnNewTab = newTabID

        windowController.newWindowForTab(nil)
        guard let newWindow = NSApp.keyWindow, currentWindow != newWindow else {
            // rather impossible case, but rolling back everything from above
            NavigationViewModel.tabIDToUseOnNewTab = nil
            context.delete(newTab)
            if context.hasChanges {
                try? context.save()
            }
            return false
        }
        currentWindow.addTabbedWindow(newWindow, ordered: .above)
        return true
    }

    /// Shows an already existing tab in a new window, eg: a reopened tab
    /// - Parameter tabID: the tab to display, its state is restored by the new window
    /// - Returns: false, if there was no window to open it next to
    @MainActor
    @discardableResult static func openInNewWindow(tabID: NSManagedObjectID) -> Bool {
        guard let currentWindow = NSApp.keyWindow,
              let windowController = currentWindow.windowController else { return false }

        // store the tabID statically, so that the new window can pick it up
        NavigationViewModel.tabIDToUseOnNewTab = tabID

        windowController.newWindowForTab(nil)
        guard let newWindow = NSApp.keyWindow, currentWindow != newWindow else {
            NavigationViewModel.tabIDToUseOnNewTab = nil
            return false
        }
        currentWindow.addTabbedWindow(newWindow, ordered: .above)
        return true
    }
#endif

    // MARK: - WKNavigationDelegate

    // swiftlint:disable:next function_body_length cyclomatic_complexity
    @MainActor func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction
    ) async -> WKNavigationActionPolicy {
        guard navigationAction.targetFrame?.isMainFrame == true else {
            if navigationAction.request.url?.isZIMURL == true {
                // Allow to load iFrame content via src-doc instead of external src
                return .allow
            } else {
                return .cancel
            }
        }
        guard let url = navigationAction.request.url else {
            return .cancel
        }

#if os(macOS)
        // detect cmd + click event
        if navigationAction.modifierFlags.contains(.command) {
            if createNewWindow(with: url) {
                return .cancel
            }
        }
#endif

        if url.isZIMURL, let redirectedURL = await ZimFileService.shared.getRedirectedURL(url: url) {
            if webView.url != redirectedURL {
                webView.load(URLRequest(url: redirectedURL))
            }
            return .cancel
        } else if url.isZIMURL {
            guard await ZimFileService.shared.getContentSize(url: url) != nil else {
                let urlString = url.absoluteString
                let path = url.contentPath
                Log.URLSchemeHandler.error(
                    "Missing content at url: \(urlString, privacy: .public) => \(path, privacy: .public)"
                )
                if navigationAction.request.mainDocumentURL == url {
                    // only show alerts for missing main document
                    NotificationCenter.default.post(
                        name: .alert,
                        object: nil,
                        userInfo: ["alert": ActiveAlert.articleFailedToLoad]
                    )
                }
                return .cancel
            }
            return .allow
        } else if url.isUnsupported {
            externalURL = url
            return .cancel
        } else if url.isGeoURL {
            if FeatureFlags.map {
                let _: CLLocation? = {
                    let parts = url.absoluteString.replacingOccurrences(of: "geo:", with: "").split(separator: ",")
                    guard let latitudeString = parts.first,
                          let longitudeString = parts.last,
                          let latitude = Double(latitudeString),
                          let longitude = Double(longitudeString) else { return nil }
                    return CLLocation(latitude: latitude, longitude: longitude)
                }()
            } else {
                let coordinate = url.absoluteString.replacingOccurrences(of: "geo:", with: "")
                if let url = URL(string: "http://maps.apple.com/?ll=\(coordinate)") {
#if os(macOS)
                    NSWorkspace.shared.open(url)
#elseif os(iOS)
                    await UIApplication.shared.open(url)
#endif
                }
            }
            return .cancel
        } else {
            return .cancel
        }
    }

    private var canShowMimeType = true

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @MainActor @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        canShowMimeType = navigationResponse.canShowMIMEType
        guard canShowMimeType else {
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        // The previous document's geolocation callbacks are gone
        geolocationService?.stopAll()
        outlineItems = []
        // Reset immerse reading on navigating to a new page
        if !Brand.disableImmersiveReading {
            NotificationCenter.default
                .post(name: .webViewDidScroll, object: webView, userInfo: ["direction": "up"])
        }
    }

    @MainActor
    func webView(_ webView: WKWebView, didFinish _: WKNavigation!) {
        webView.evaluateJavaScript("expandAllDetailTags(); getOutlineItems();")
#if os(iOS)
        // on iOS 17 on the iPhone, the video starts with a black screen
        // if there's a poster attribute
        if Device.current == .iPhone {
            webView.evaluateJavaScript("fixVideoElements();")
        }
        webView.adjustTextSize()
#else
        Task { await persistState() }
#endif
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation _: WKNavigation!,
        withError error: Error
    ) {
        let error = error as NSError
        Task { @MainActor in
            webView.stopLoading()
            (webView.configuration
                .urlSchemeHandler(forURLScheme: KiwixURLSchemeHandler.ZIMScheme) as? KiwixURLSchemeHandler)?
                .didFailProvisionalNavigation()
        }
        guard error.code != NSURLErrorCancelled else { return }
        guard canShowMimeType else {
            guard let kiwixURL = error.userInfo[NSURLErrorFailingURLErrorKey] as? URL else {
                return
            }
            NotificationCenter.saveContent(url: kiwixURL)
            return
        }
        NotificationCenter.default.post(
            name: .alert, object: nil, userInfo: ["alert": ActiveAlert.articleFailedToLoad]
        )
    }

    // MARK: - WKScriptMessageHandler

    @MainActor // swiftlint:disable:next cyclomatic_complexity
    func userContentController(_: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "headings", let headings = message.body as? [[String: String]] {
            self.generateOutlineList(headings: headings)
            self.generateOutlineTree(headings: headings)
        } else if message.name == "geolocation", let body = message.body as? [String: Any] {
            guard let request = GeolocationRequest(jsRequest: body) else { return }
            ensureGeolocationService().handle(request: request)
        } else if message.name == "zimCookies", let body = message.body as? String {
            if body == "zimCookieStoreReady" {
                Log.Cookies.debug("zimCookieStoreReady")
                if let url = webView.url {
                    injectCookiesFor(url: url)
                }
            } else if let zimFileId {
                cookieStore.save(zimFileID: zimFileId, cookies: body)
            }
        } else if !Brand.disableImmersiveReading, message.name == "scrollHandler" {
            switch message.body as? String {
            case "up": NotificationCenter.default
                    .post(name: .webViewDidScroll, object: webView, userInfo: ["direction": "up"])
            case "down": NotificationCenter.default
                    .post(name: .webViewDidScroll, object: webView, userInfo: ["direction": "down"])
            default: break
            }
        }
    }
    
    // MARK: - Geolocation
    
    private func ensureGeolocationService() -> GeolocationService {
        if let service = geolocationService { return service }
        let service = GeolocationService { [weak self] jsResponse in
            Task {
                await self?.respondToJSWithGeolocation(response: jsResponse)
            }
        }
        geolocationService = service
        return service
    }

    private func respondToJSWithGeolocation(response: JSRespondable) async {
        do {
            _ = try await webView.callAsyncJavaScript(
                "window.__kiwixGeolocationResolve(payload);",
                arguments: ["payload": response.jsResponse],
                in: nil,
                contentWorld: .page
            )
        } catch let error as NSError where error.domain == WKError.errorDomain
            && (error.code == WKError.webContentProcessTerminated.rawValue
                || error.code == WKError.webViewInvalidated.rawValue) {
            // Page is gone — expected during teardown, no signal worth keeping.
        } catch {
            let message = error.localizedDescription
            Log.Geolocation.error(
                "respondToJSWithGeolocation failed: \(message, privacy: .public)"
            )
        }
    }

    // MARK: - WKUIDelegate

#if os(macOS)
    @MainActor
    func webView(
        _: WKWebView,
        createWebViewWith _: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures _: WKWindowFeatures
    ) -> WKWebView? {
        guard navigationAction.targetFrame == nil else { return nil }
        guard let newUrl = navigationAction.request.url else { return nil }

        // open external link in default browser
        guard newUrl.isUnsupported == false else {
            externalURL = newUrl
            return nil
        }

        createNewWindow(with: newUrl)
        return nil
    }

    /// Shows an Open panel for `<input type="file">` in ZIM content.
    /// Without this, WebKit on macOS cancels the file chooser straight away.
    @MainActor
    func webView(
        _ webView: WKWebView,
        runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame _: WKFrameInfo,
        completionHandler: @MainActor @escaping ([URL]?) -> Void
    ) {
        guard let window = webView.window else {
            completionHandler(nil)
            return
        }
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.beginSheetModal(for: window) { response in
            // nil means cancelled: WebKit leaves the input's current files unchanged
            completionHandler(response == .OK ? panel.urls : nil)
        }
    }
#else
    @MainActor
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard let newURL = navigationAction.request.url else { return nil }
        if let frame = navigationAction.targetFrame, frame.isMainFrame {
            return nil
        }
        guard newURL.isUnsupported == false else {
            externalURL = newURL
            return nil
        }
        NotificationCenter.openURL(newURL, inNewTab: true)
        return nil
    }
#endif

#if os(iOS)
    
    // swiftlint:disable:next function_body_length
    func webView(
        _ webView: WKWebView,
        contextMenuConfigurationFor elementInfo: WKContextMenuElementInfo
    ) async -> UIContextMenuConfiguration? {
        guard let url = elementInfo.linkURL, url.isZIMURL else { return nil }
        let configuration = UIContextMenuConfiguration(
            previewProvider: {
                let webView = WKWebView(frame: .zero, configuration: WebViewConfiguration())
                if !Bundle.main.isProduction {
                    webView.isInspectable = true
                }
                webView.load(URLRequest(url: url))
                return WebViewController(webView: webView)
            },
            actionProvider: { [weak self] _ in
                guard let self else { return UIMenu(children: []) }
                var actions = [UIAction]()
                
                // open url
                actions.append(
                    UIAction(title: LocalString.common_dialog_button_open,
                             image: UIImage(systemName: "doc.text")) { [weak self] _ in
                                 self?.webView.load(URLRequest(url: url))
                             }
                )
                actions.append(
                    UIAction(title: LocalString.common_dialog_button_open_in_new_tab,
                             image: UIImage(systemName: "doc.badge.plus")) { _ in
                                 Task { @MainActor in
                                     NotificationCenter.openURL(url, inNewTab: true)
                                 }
                             }
                )
                
                // bookmark
                let bookmarkAction: UIAction = { [weak self] in
                    let context = Database.shared.viewContext
                    let predicate = NSPredicate(format: "articleURL == %@", url as CVarArg)
                    let request = Bookmark.fetchRequest(predicate: predicate)
                    
                    if let bookmarks = try? context.fetch(request),
                       !bookmarks.isEmpty {
                        return UIAction(title: LocalString.common_dialog_button_remove_bookmark,
                                        image: UIImage(systemName: "star.slash.fill")) { [weak self] _ in
                            self?.deleteBookmark(url: url)
                        }
                    } else {
                        return UIAction(
                            title: LocalString.common_dialog_button_bookmark,
                            image: UIImage(systemName: "star")
                        ) { [weak self] _ in
                            Task { @MainActor [weak self] in self?.createBookmark(url: url) }
                        }
                    }
                }()
                actions.append(bookmarkAction)
                
                return UIMenu(children: actions)
            }
        )
        return configuration
    }
#endif

    // MARK: - Bookmark

    nonisolated func controller(_: NSFetchedResultsController<NSFetchRequestResult>,
                                didChangeContentWith snapshot: NSDiffableDataSourceSnapshotReference) {
        let isEmpty: Bool = snapshot.itemIdentifiers.isEmpty
        Task { @MainActor in
            articleBookmarked = !isEmpty
        }
    }

    @MainActor 
    func createBookmark(url: URL? = nil) {
        guard let url = url ?? webView.url,
              let zimFileID = url.zimFileID else { return }
        let title = webView.title
        Task {
            guard let metaData = await ZimFileService.shared.getContentMetaData(url: url) else { return }
            await Database.shared.viewContext.perform {
                let context = Database.shared.viewContext
                let bookmark = Bookmark(context: context)
                bookmark.articleURL = url
                bookmark.created = Date()
                guard let zimFile = try? context.fetch(ZimFile.fetchRequest(fileID: zimFileID)).first else { return }

                bookmark.zimFile = zimFile
                bookmark.title = title ?? metaData.zimTitle
                try? context.save()
            }
        }
    }

    func deleteBookmark(url: URL? = nil) {
        guard let url = url ?? webView.url else { return }
        Task {
            await Database.shared.viewContext.perform {
                let context = Database.shared.viewContext
                let request = Bookmark.fetchRequest(predicate: NSPredicate(format: "articleURL == %@", url as CVarArg))
                guard let bookmark = try? context.fetch(request).first else { return }
                context.delete(bookmark)
                try? context.save()
            }
        }
    }

    // MARK: - Outline

    /// Scroll to an outline item
    /// - Parameter outlineItemID: ID of the outline item to scroll to
    func scrollTo(outlineItemID: String) {
        webView.evaluateJavaScript("scrollToHeading('\(outlineItemID)')")
    }

    /// Convert flattened heading element data to a list of OutlineItems.
    /// - Parameter headings: list of heading element data retrieved from webview
    @MainActor private func generateOutlineList(headings: [[String: String]]) {
        let allLevels = headings.compactMap { Int($0["tag"]?.suffix(1) ?? "") }
        let offset = allLevels.filter { $0 == 1 }.count == 1 ? 2 : allLevels.min() ?? 0
        let outlineItems: [OutlineItem] = headings.enumerated().compactMap { index, heading in
            guard let id = heading["id"],
                  let text = heading["text"],
                  let tag = heading["tag"],
                  let level = Int(tag.suffix(1)) else { return nil }
            return OutlineItem(id: id, index: index, text: text, level: max(level - offset, 0))
        }
        self.outlineItems = outlineItems
    }

    /// Convert flattened heading element data to a tree of OutlineItems.
    /// - Parameter headings: list of heading element data retrieved from webview
    @MainActor private func generateOutlineTree(headings: [[String: String]]) {
        outlineItemTree = TableOfContents.generateOutlineTree(headings: headings, articleTitle: articleTitle)
    }

    private static func bookmarksPredicateFor(url: URL?) -> NSPredicate? {
        guard let url else { return nil }
        return NSPredicate(format: "articleURL == %@", url as CVarArg)
    }
}
