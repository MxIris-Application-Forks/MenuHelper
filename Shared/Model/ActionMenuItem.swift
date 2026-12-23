//
//  ActionMenuItem.swift
//  ActionMenuItem
//
//  Created by Kyle on 2021/10/9.
//

import AppKit
import Foundation

nonisolated struct ActionMenuItem: MenuItem {
    /// MenuHelper itself. Its icon comes from the system, like every other icon in the menu,
    /// so it follows the icon style chosen in Appearance settings.
    static let iconApplicationLocation: URL = {
        var location = Bundle.main.bundleURL
        while location.pathExtension != "app", location.path != "/" {
            location.deleteLastPathComponent()
        }
        return location
    }()

    static func == (leftItem: ActionMenuItem, rightItem: ActionMenuItem) -> Bool {
        leftItem.name == rightItem.name
    }

    var key: String
    var name: String { String(localized: String.LocalizationValue(key)) }
    var enabled = true
    var actionIndex: Int

    var icon: NSImage { AppIconCache.shared.displayIcon(for: Self.iconApplicationLocation) }
    var menuIcon: NSImage { AppIconCache.shared.menuIcon(for: Self.iconApplicationLocation) }
}

extension ActionMenuItem {
    static let all: [ActionMenuItem] = [
        .copyPath,
        copyFileName,
        .goParent,
        .newFile,
        .changeSymbolicLinkTarget,
        .openInHerdr,
    ]

    static let copyPath = ActionMenuItem(key: "Copy Path", actionIndex: 0)
    static let copyFileName = ActionMenuItem(key: "Copy File Name", actionIndex: 1)
    static let goParent = ActionMenuItem(key: "Go Parent Directory", actionIndex: 2)
    static let newFile = ActionMenuItem(key: "New File", actionIndex: 3)
    static let changeSymbolicLinkTarget = ActionMenuItem(
        key: "Change Symbolic Link Target",
        actionIndex: 4
    )
    static let openInHerdr = ActionMenuItem(key: "Open in herdr", actionIndex: 5)

    // MARK: - Making the compiler to extract Localized key

    #if DEBUG
    // FIXME: - Refactor this when compiler time const is introduced to Swift
    private static let copyPathString = NSLocalizedString("Copy Path", comment: "Copy Path")
    private static let copyFileNameString = NSLocalizedString("Copy File Name", comment: "Copy File Name")
    private static let goParentString = NSLocalizedString("Go Parent Directory", comment: "Go Parent Directory")
    private static let newFileString = NSLocalizedString("New File", comment: "New File")
    private static let changeSymbolicLinkTargetString = NSLocalizedString(
        "Change Symbolic Link Target",
        comment: "Change Symbolic Link Target"
    )
    private static let openInHerdrString = NSLocalizedString("Open in herdr", comment: "Open in herdr")
    #endif
}
