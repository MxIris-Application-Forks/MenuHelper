//
//  GroupUserDefaults.swift
//  MenuHelper
//

import Foundation

// Shared by the app, the Finder extension and MenuHelperAgent, so it lives apart from the menu model.
extension UserDefaults {

    nonisolated static var teamIdentifierPrefix: String {
        (Bundle.main.infoDictionary?["TEAM_ID_PREFIX"] as? String) ?? "VB7MJ8R223"
    }

    // UserDefaults is documented by Apple as safe to share across threads.
    nonisolated(unsafe) static let group: UserDefaults = {
        #if DEBUG
        UserDefaults(suiteName: "\(teamIdentifierPrefix)com.JH.MenuHelperDebug")!
        #else
        UserDefaults(suiteName: "\(teamIdentifierPrefix)com.JH.MenuHelper")!
        #endif
    }()
}
