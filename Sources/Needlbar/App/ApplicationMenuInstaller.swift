import AppKit

/// Actions the main menu sends up the responder chain to the application delegate.
@MainActor @objc protocol ApplicationMenuActions {
    @objc func showNeedlbarSettings(_ sender: Any?)
}

@MainActor
enum ApplicationMenuInstaller {
    static let appMenuIdentifier = NSUserInterfaceItemIdentifier("needlbar.menu.app")
    static let fileMenuIdentifier = NSUserInterfaceItemIdentifier("needlbar.menu.file")

    private struct ItemSpec {
        let title: String
        let action: Selector
        let keyEquivalent: String
        let modifiers: NSEvent.ModifierFlags
        var separatorBefore = false
    }

    private static let appItems: [ItemSpec] = [
        ItemSpec(
            title: "About Needlbar",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: "", modifiers: []),
        ItemSpec(
            title: "Settings…",
            action: #selector(ApplicationMenuActions.showNeedlbarSettings(_:)),
            keyEquivalent: ",", modifiers: [.command], separatorBefore: true),
        ItemSpec(
            title: "Quit Needlbar",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q", modifiers: [.command], separatorBefore: true),
    ]

    private static let fileItems: [ItemSpec] = [
        ItemSpec(
            title: "Close Window",
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w", modifiers: [.command]),
    ]

    private static let editItems: [ItemSpec] = [
        ItemSpec(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z", modifiers: [.command]),
        ItemSpec(title: "Redo", action: Selector(("redo:")), keyEquivalent: "z", modifiers: [.command, .shift]),
        ItemSpec(
            title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x",
            modifiers: [.command], separatorBefore: true),
        ItemSpec(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c", modifiers: [.command]),
        ItemSpec(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v", modifiers: [.command]),
        ItemSpec(
            title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a",
            modifiers: [.command]),
    ]

    static func install(in application: NSApplication) {
        let mainMenu = application.mainMenu ?? NSMenu(title: "Main Menu")

        let appItem = menuItem(in: mainMenu, identifier: appMenuIdentifier, title: "Needlbar") {
            $0.identifier == appMenuIdentifier
        }
        if mainMenu.items.first !== appItem {
            mainMenu.removeItem(appItem)
            mainMenu.insertItem(appItem, at: 0)
        }
        configure(appItem.submenu!, with: appItems)

        let fileItem = menuItem(in: mainMenu, identifier: fileMenuIdentifier, title: "File") {
            $0.identifier == fileMenuIdentifier
        }
        if mainMenu.index(of: fileItem) != 1 {
            mainMenu.removeItem(fileItem)
            mainMenu.insertItem(fileItem, at: 1)
        }
        configure(fileItem.submenu!, with: fileItems)

        let editItem = menuItem(in: mainMenu, identifier: nil, title: "Edit") { $0.title == "Edit" }
        configure(editItem.submenu!, with: editItems)

        application.mainMenu = mainMenu
    }

    /// Finds the top-level item, or adds it at the end with an empty submenu.
    private static func menuItem(
        in mainMenu: NSMenu,
        identifier: NSUserInterfaceItemIdentifier?,
        title: String,
        where matches: (NSMenuItem) -> Bool
    ) -> NSMenuItem {
        let item: NSMenuItem
        if let existing = mainMenu.items.first(where: matches) {
            item = existing
        } else {
            item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            mainMenu.addItem(item)
        }
        item.identifier = identifier ?? item.identifier
        if item.submenu == nil { item.submenu = NSMenu(title: title) }
        return item
    }

    /// Adds missing items by title and sets the first match of each to the standard action.
    /// Separators are added only to a menu that has none of these items yet, so a menu that
    /// someone else already arranged keeps its layout.
    private static func configure(_ menu: NSMenu, with specs: [ItemSpec]) {
        let isNew = !specs.contains { spec in menu.items.contains { $0.title == spec.title } }
        for spec in specs {
            let item: NSMenuItem
            if let existing = menu.items.first(where: { $0.title == spec.title }) {
                item = existing
            } else {
                if isNew, spec.separatorBefore, !menu.items.isEmpty { menu.addItem(.separator()) }
                item = NSMenuItem(title: spec.title, action: spec.action, keyEquivalent: spec.keyEquivalent)
                menu.addItem(item)
            }
            item.action = spec.action
            item.target = nil
            item.keyEquivalent = spec.keyEquivalent
            item.keyEquivalentModifierMask = spec.modifiers
        }
    }
}
