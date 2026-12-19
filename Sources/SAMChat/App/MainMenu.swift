import AppKit

@MainActor
enum MainMenu {
    static func install() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu(title: "SAM Chat")
        appMenuItem.submenu = appMenu

        let about = appMenu.addItem(
            withTitle: "关于 SAM Chat",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        about.target = NSApp
        appMenu.addItem(.separator())

        let hide = appMenu.addItem(
            withTitle: "隐藏 SAM Chat",
            action: #selector(NSApplication.hide(_:)),
            keyEquivalent: "h"
        )
        hide.target = NSApp

        appMenu.addItem(.separator())
        let quit = appMenu.addItem(
            withTitle: "退出 SAM Chat",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        quit.target = NSApp

        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "编辑")
        editMenuItem.submenu = editMenu

        editMenu.addItem(
            withTitle: "撤销",
            action: Selector(("undo:")),
            keyEquivalent: "z"
        )
        let redo = editMenu.addItem(
            withTitle: "重做",
            action: Selector(("redo:")),
            keyEquivalent: "z"
        )
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(
            withTitle: "剪切",
            action: Selector(("cut:")),
            keyEquivalent: "x"
        )
        editMenu.addItem(
            withTitle: "复制",
            action: Selector(("copy:")),
            keyEquivalent: "c"
        )
        editMenu.addItem(
            withTitle: "粘贴",
            action: Selector(("paste:")),
            keyEquivalent: "v"
        )
        editMenu.addItem(
            withTitle: "全选",
            action: Selector(("selectAll:")),
            keyEquivalent: "a"
        )

        NSApp.mainMenu = mainMenu
    }
}
