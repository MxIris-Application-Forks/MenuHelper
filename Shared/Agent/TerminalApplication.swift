//
//  TerminalApplication.swift
//  MenuHelper
//

import Foundation

/// A terminal app MenuHelperAgent brings forward after herdr switches workspaces.
nonisolated struct TerminalApplication: Equatable, Identifiable, Sendable {
    var name: String
    var bundleIdentifier: String

    var id: String { bundleIdentifier }

    static let iTerm = TerminalApplication(name: "iTerm", bundleIdentifier: "com.googlecode.iterm2")
    static let terminal = TerminalApplication(name: "Terminal", bundleIdentifier: "com.apple.Terminal")

    static let knownApplications: [TerminalApplication] = [
        .iTerm,
        TerminalApplication(name: "Ghostty", bundleIdentifier: "com.mitchellh.ghostty"),
        .terminal,
        TerminalApplication(name: "WezTerm", bundleIdentifier: "com.github.wez.wezterm"),
        TerminalApplication(name: "kitty", bundleIdentifier: "net.kovidgoyal.kitty"),
        TerminalApplication(name: "Alacritty", bundleIdentifier: "org.alacritty"),
        TerminalApplication(name: "Warp", bundleIdentifier: "dev.warp.Warp-Stable"),
    ]

    /// The stored choice when it is still installed, otherwise iTerm, otherwise Terminal.
    static func resolvedBundleIdentifier(
        storedBundleIdentifier: String?,
        isInstalled: (String) -> Bool
    ) -> String {
        if let storedBundleIdentifier, !storedBundleIdentifier.isEmpty, isInstalled(storedBundleIdentifier) {
            return storedBundleIdentifier
        }
        if isInstalled(iTerm.bundleIdentifier) {
            return iTerm.bundleIdentifier
        }
        return terminal.bundleIdentifier
    }
}
