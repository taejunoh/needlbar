import AppKit
import Testing
@testable import NeedlbarApp

@MainActor
@Test func generatedEditMenuRoutesPasteThroughTheResponderChain() throws {
    let application = NSApplication.shared
    let previousMenu = application.mainMenu
    defer { application.mainMenu = previousMenu }
    application.mainMenu = nil

    ApplicationMenuInstaller.install(in: application)

    let editMenu = try #require(application.mainMenu?.item(withTitle: "Edit")?.submenu)
    let paste = try #require(editMenu.item(withTitle: "Paste"))
    #expect(paste.action == #selector(NSText.paste(_:)))
    #expect(paste.target == nil)
    #expect(paste.keyEquivalent == "v")
    #expect(paste.keyEquivalentModifierMask == [.command])
}

@MainActor
@Test func installingMenuTwiceFromAnEmptyApplicationMenuIsIdempotent() throws {
    let application = NSApplication.shared
    let previousMenu = application.mainMenu
    defer { application.mainMenu = previousMenu }
    application.mainMenu = nil

    ApplicationMenuInstaller.install(in: application)
    ApplicationMenuInstaller.install(in: application)

    let mainMenu = try #require(application.mainMenu)
    let editMenu = try #require(mainMenu.item(withTitle: "Edit")?.submenu)
    #expect(mainMenu.items.filter { $0.title == "Edit" }.count == 1)
    #expect(editMenu.items.filter { $0.title == "Paste" }.count == 1)
}

@MainActor
@Test func installingMenuPreservesAdditionalPreexistingEditAndPasteItems() throws {
    let application = NSApplication.shared
    let previousMenu = application.mainMenu
    defer { application.mainMenu = previousMenu }

    let mainMenu = NSMenu(title: "Main Menu")
    let primaryEditMenu = NSMenu(title: "Edit")
    let primaryPaste = NSMenuItem(title: "Paste", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
    primaryEditMenu.addItem(primaryPaste)
    let extraPaste = NSMenuItem(title: "Paste", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
    primaryEditMenu.addItem(extraPaste)
    let primaryEditItem = NSMenuItem(title: "Edit", action: nil, keyEquivalent: "")
    primaryEditItem.submenu = primaryEditMenu
    mainMenu.addItem(primaryEditItem)

    let extraEditMenu = NSMenu(title: "Other Edit")
    let extraEditItemContent = NSMenuItem(title: "Custom Edit", action: #selector(NSText.deleteBackward(_:)), keyEquivalent: "")
    extraEditMenu.addItem(extraEditItemContent)
    let extraEditItem = NSMenuItem(title: "Edit", action: nil, keyEquivalent: "")
    extraEditItem.submenu = extraEditMenu
    mainMenu.addItem(extraEditItem)
    application.mainMenu = mainMenu

    ApplicationMenuInstaller.install(in: application)

    #expect(mainMenu.items.contains { $0 === primaryEditItem })
    #expect(mainMenu.items.contains { $0 === extraEditItem })
    #expect(primaryEditMenu.items.contains { $0 === primaryPaste })
    #expect(primaryEditMenu.items.contains { $0 === extraPaste })
    #expect(primaryPaste.action == #selector(NSText.paste(_:)))
    #expect(primaryPaste.target == nil)
    #expect(primaryPaste.keyEquivalent == "v")
    #expect(primaryPaste.keyEquivalentModifierMask == [.command])
    #expect(extraPaste.action == #selector(NSText.cut(_:)))
    #expect(extraPaste.keyEquivalent == "x")
    #expect(extraEditMenu.items.contains { $0 === extraEditItemContent })
}

@MainActor
private func installFreshMenu() throws -> (menu: NSMenu, restore: () -> Void) {
    let application = NSApplication.shared
    let previousMenu = application.mainMenu
    application.mainMenu = nil
    ApplicationMenuInstaller.install(in: application)
    return (try #require(application.mainMenu), { application.mainMenu = previousMenu })
}

@MainActor
@Test func appMenuIsFirstAndOffersAboutSettingsAndQuit() throws {
    let (mainMenu, restore) = try installFreshMenu()
    defer { restore() }

    #expect(mainMenu.items.first?.identifier == ApplicationMenuInstaller.appMenuIdentifier)
    let appMenu = try #require(mainMenu.items.first?.submenu)

    let about = try #require(appMenu.item(withTitle: "About Needlbar"))
    #expect(about.action == #selector(NSApplication.orderFrontStandardAboutPanel(_:)))
    #expect(about.target == nil)

    let settings = try #require(appMenu.item(withTitle: "Settings…"))
    #expect(settings.action == #selector(ApplicationMenuActions.showNeedlbarSettings(_:)))
    #expect(settings.target == nil)
    #expect(settings.keyEquivalent == ",")
    #expect(settings.keyEquivalentModifierMask == [.command])

    let quit = try #require(appMenu.item(withTitle: "Quit Needlbar"))
    #expect(quit.action == #selector(NSApplication.terminate(_:)))
    #expect(quit.target == nil)
    #expect(quit.keyEquivalent == "q")
    #expect(quit.keyEquivalentModifierMask == [.command])
}

@MainActor
@Test func fileMenuClosesTheKeyWindowWithCommandW() throws {
    let (mainMenu, restore) = try installFreshMenu()
    defer { restore() }

    let fileMenu = try #require(mainMenu.item(withTitle: "File")?.submenu)
    let close = try #require(fileMenu.item(withTitle: "Close Window"))
    #expect(close.action == #selector(NSWindow.performClose(_:)))
    #expect(close.target == nil)
    #expect(close.keyEquivalent == "w")
    #expect(close.keyEquivalentModifierMask == [.command])
    #expect(Array(mainMenu.items.map(\.title).dropFirst()) == ["File", "Edit"])
}

@MainActor
@Test func editMenuUsesStandardSelectorsAndKeyEquivalents() throws {
    let (mainMenu, restore) = try installFreshMenu()
    defer { restore() }

    let editMenu = try #require(mainMenu.item(withTitle: "Edit")?.submenu)
    let expected: [(String, Selector, String, NSEvent.ModifierFlags)] = [
        ("Undo", Selector(("undo:")), "z", [.command]),
        ("Redo", Selector(("redo:")), "z", [.command, .shift]),
        ("Cut", #selector(NSText.cut(_:)), "x", [.command]),
        ("Copy", #selector(NSText.copy(_:)), "c", [.command]),
        ("Paste", #selector(NSText.paste(_:)), "v", [.command]),
        ("Select All", #selector(NSText.selectAll(_:)), "a", [.command]),
    ]
    for (title, action, key, modifiers) in expected {
        let item = try #require(editMenu.item(withTitle: title), "missing \(title)")
        #expect(item.action == action, "\(title) action")
        #expect(item.target == nil, "\(title) target")
        #expect(item.keyEquivalent == key, "\(title) key")
        #expect(item.keyEquivalentModifierMask == modifiers, "\(title) modifiers")
    }
}

@MainActor
@Test func installingTwiceKeepsOneOfEachMenuAndItem() throws {
    let (mainMenu, restore) = try installFreshMenu()
    defer { restore() }
    ApplicationMenuInstaller.install(in: NSApplication.shared)

    #expect(mainMenu.items.count == 3)
    #expect(mainMenu.items.filter { $0.identifier == ApplicationMenuInstaller.appMenuIdentifier }.count == 1)
    #expect(mainMenu.items.filter { $0.title == "File" }.count == 1)
    for (menuTitle, itemTitle) in [("File", "Close Window"), ("Edit", "Undo"), ("Edit", "Select All")] {
        let menu = try #require(mainMenu.item(withTitle: menuTitle)?.submenu)
        #expect(menu.items.filter { $0.title == itemTitle }.count == 1)
    }
    let appMenu = try #require(mainMenu.items.first?.submenu)
    #expect(appMenu.items.filter { $0.title == "Quit Needlbar" }.count == 1)
}

@MainActor
@Test func appMenuIsInsertedFirstEvenWhenAnEditMenuAlreadyExists() throws {
    let application = NSApplication.shared
    let previousMenu = application.mainMenu
    defer { application.mainMenu = previousMenu }

    let mainMenu = NSMenu(title: "Main Menu")
    let editItem = NSMenuItem(title: "Edit", action: nil, keyEquivalent: "")
    editItem.submenu = NSMenu(title: "Edit")
    mainMenu.addItem(editItem)
    application.mainMenu = mainMenu

    ApplicationMenuInstaller.install(in: application)

    #expect(mainMenu.items.first?.identifier == ApplicationMenuInstaller.appMenuIdentifier)
    #expect(mainMenu.items.contains { $0 === editItem })
    #expect(mainMenu.items.filter { $0.title == "Edit" }.count == 1)
}
