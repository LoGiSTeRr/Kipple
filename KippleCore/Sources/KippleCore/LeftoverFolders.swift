import Foundation

/// Folders in Application Support that carry an app's everyday name instead of its bundle ID. On a test Mac, 13 deleted
/// apps left 4 GB, and no folder that mattered was called "com.company.app".
///
/// Only apps that keep their data online, or make it again. Apps whose folder can be the only copy of something stay out,
/// even though they get big: Signal and Viber (messages), Steam (saved games), browsers (bookmarks, passwords), Evernote and
/// Anki (notes), OBS (scenes), Element (keys), wallets. Names and IDs come from Homebrew's cask lists (Dec 2026).
enum LeftoverFolders {
    struct App: Sendable {
        /// What people call it, shown as the item's title.
        let name: String
        /// Every app that may use the folder. One of them installed: not a leftover.
        let bundleIDs: [String]
    }

    static let known: [String: App] = {
        let apps: [(folder: String, name: String, ids: [String])] = [
            ("Asana", "Asana", ["com.electron.asana"]),
            ("Canva", "Canva", ["com.canva.CanvaDesktop"]),
            ("ClickUp", "ClickUp", ["com.clickup.desktop-app"]),
            ("Code", "Visual Studio Code", ["com.microsoft.VSCode"]),
            ("Deezer", "Deezer", ["com.deezer.deezer-desktop"]),
            ("deezer-desktop", "Deezer", ["com.deezer.deezer-desktop"]),
            ("discord", "Discord", ["com.hnc.Discord"]),
            ("Dropbox", "Dropbox", ["com.getdropbox.dropbox"]),
            ("Figma", "Figma", ["com.figma.Desktop"]),
            ("Framer", "Framer", ["com.framer.electron"]),
            ("GitHub Desktop", "GitHub Desktop", ["com.github.GitHubClient"]),
            ("GitKraken", "GitKraken", ["com.axosoft.gitkraken"]),
            ("Loom", "Loom", ["com.loom.desktop", "com.loom.desktop.native"]),
            ("Mattermost", "Mattermost", ["Mattermost.Desktop"]),
            ("Notion", "Notion", ["notion.id"]),
            ("RealtimeBoard", "Miro", ["com.electron.realtimeboard"]),
            ("Slack", "Slack", ["com.tinyspeck.slackmacgap"]),
            ("Spotify", "Spotify", ["com.spotify.client"]),
            ("Todoist", "Todoist", ["com.todoist.mac.Todoist"]),
            ("zoom.us", "Zoom", ["us.zoom.xos"]),
        ]
        return Dictionary(uniqueKeysWithValues: apps.map { ($0.folder.lowercased(), App(name: $0.name, bundleIDs: $0.ids)) })
    }()

    /// The deleted app this folder belonged to, or nil: not a folder we know, or the app may still be here.
    static func deletedApp(folder: String, installed: InstalledAppIndex) -> App? {
        guard let app = known[folder.lowercased()],
              // By name too: a version from the App Store or a beta can have another bundle ID.
              installed.bundleID(forName: app.name) == nil, installed.bundleID(forName: folder) == nil,
              !app.bundleIDs.contains(where: installed.isInstalled) else { return nil }
        return app
    }
}
