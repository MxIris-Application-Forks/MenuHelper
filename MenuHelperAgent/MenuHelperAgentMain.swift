//
//  MenuHelperAgentMain.swift
//  MenuHelperAgent
//

import AppKit

/// MenuHelperAgent is a launchd agent that runs outside the App Sandbox
/// and performs the actions the Finder extension requests over XPC.
@main
enum MenuHelperAgentMain {
    static func main() {
        let application = NSApplication.shared
        let applicationDelegate = AgentApplicationDelegate()
        application.delegate = applicationDelegate
        // `NSApplication.delegate` is weak, so the delegate is kept alive for the whole run loop.
        withExtendedLifetime(applicationDelegate) {
            application.run()
        }
    }
}
