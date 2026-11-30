import AppKit

/// A folder or a space in a link. `https://flux-browser.com/share#…` shows its tabs in any browser,
/// and `flux://add#…` adds it to Flux. The content is compressed into the part after `#`, which
/// browsers never send to the server: nothing is stored anywhere, and the link is a copy that
/// doesn't follow later changes.
enum SharedLink {
    static let page = URL(string: "https://flux-browser.com/share")!
    static let scheme = "flux"

    /// The content is the export's JSON, compressed with raw DEFLATE, which the page decompresses
    /// with the browser's DecompressionStream, in base64url.
    static func url(for export: SpaceExport) throws -> URL {
        let json = try JSONEncoder().encode(export.withoutIcons())
        let compressed = try (json as NSData).compressed(using: .zlib) as Data
        let payload = compressed.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        var components = URLComponents(url: page, resolvingAgainstBaseURL: false)!
        components.fragment = payload
        return components.url!
    }

    /// From the page's link or from Flux's own.
    static func export(from url: URL) throws -> SpaceExport {
        guard let payload = url.fragment, !payload.isEmpty else { throw LinkError.unreadable }
        var base64 = payload.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        guard let compressed = Data(base64Encoded: base64),
              let json = try? (compressed as NSData).decompressed(using: .zlib) as Data else { throw LinkError.unreadable }
        return try SpaceExport.decoded(from: json)
    }

    enum LinkError: LocalizedError {
        case unreadable

        var errorDescription: String? {
            String(localized: "The link isn't complete. Ask for it again, or copy all of it.")
        }
    }
}

/// Share… and Copy Links in the sidebar's menus, and the links that come back to Flux.
@MainActor
enum Sharing {
    /// Past this, some apps cut links.
    private static let longLink = 8000

    static func share(_ export: SpaceExport, named name: String) {
        guard let url = try? SharedLink.url(for: export) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
        let alert = NSAlert()
        alert.messageText = String(localized: "The link to “\(name)” is copied.")
        var details = String(localized: "Anyone with the link sees its tabs on flux-browser.com and can add them to Flux. The tabs travel in the link itself, the site keeps nothing. Later changes don't follow.")
        if url.absoluteString.count > longLink {
            details += "\n\n" + String(localized: "The link is long, and some apps may cut it. For many tabs, export them to a file instead.")
        }
        alert.informativeText = details
        alert.runModal()
    }

    /// As text, and as HTML for the apps that keep links, such as Notes or Mail.
    static func copyLinks(of item: SpaceExport.Item) {
        var text: [String] = []
        var html = ""
        func add(_ item: SpaceExport.Item, depth: Int) {
            switch item.kind {
            case .tab:
                guard let url = item.url else { return }
                let title = item.name ?? item.title
                text.append("\(String(repeating: "  ", count: max(depth - 1, 0)))- [\(title.isEmpty ? url : title)](\(url))")
                html += "<li><a href=\"\(escaped(url))\">\(escaped(title.isEmpty ? url : title))</a></li>"
            case .folder, .liveFolder, .split:
                if item.kind != .split, depth > 0 {
                    text.append("\(String(repeating: "  ", count: depth - 1))- \(item.title)")
                    html += "<li>\(escaped(item.title))<ul>"
                }
                (item.items ?? []).forEach { add($0, depth: depth + 1) }
                if item.kind != .split, depth > 0 { html += "</ul></li>" }
            }
        }
        (item.items ?? []).forEach { add($0, depth: 1) }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text.joined(separator: "\n"), forType: .string)
        pasteboard.setString("<h3>\(escaped(item.title))</h3><ul>\(html)</ul>", forType: .html)
    }

    private static func escaped(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }

    /// A `flux://add#…` link from the share page. Flux asks first, and opens none of the tabs.
    static func open(_ url: URL, into state: BrowserState) {
        let export: SpaceExport
        do {
            export = try SharedLink.export(from: url)
        } catch {
            let alert = NSAlert()
            alert.messageText = String(localized: "This link can't be added.")
            alert.informativeText = (error as? LocalizedError)?.errorDescription ?? ""
            alert.runModal()
            return
        }
        if let folder = export.folder {
            confirm(folder, into: state)
        } else {
            SpaceExportPanel.confirm(export, into: state)
        }
    }

    private static func confirm(_ folder: SpaceExport.Item, into state: BrowserState) {
        let alert = NSAlert()
        alert.messageText = String(localized: "Add the folder “\(folder.title)” to Flux?")
        let count = folder.imported.tabs.count
        alert.informativeText = folder.kind == .liveFolder
            ? String(localized: "It fills itself from its source, among the favorites of the space you choose.")
            : String(localized: "Its \(count) tabs go among the favorites of the space you choose.")
        let spaces = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 240, height: 26), pullsDown: false)
        for space in state.spaces {
            spaces.addItem(withTitle: [space.icon, space.name].compactMap { $0 }.joined(separator: " "))
        }
        spaces.selectItem(at: state.spaces.firstIndex { $0.id == state.selectedSpaceID } ?? 0)
        alert.accessoryView = spaces
        alert.addButton(withTitle: String(localized: "Add Folder"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        guard alert.runModal() == .alertFirstButtonReturn, state.spaces.indices.contains(spaces.indexOfSelectedItem) else { return }
        state.addFolder(folder, to: state.spaces[spaces.indexOfSelectedItem].id)
    }
}
