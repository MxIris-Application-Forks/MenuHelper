//
//  AgentRequest.swift
//  MenuHelper
//

import Foundation

/// An action the Finder extension asks MenuHelperAgent to perform.
nonisolated enum AgentAction: String, Codable, Sendable {
    case openInHerdr
}

/// The message the Finder extension sends to MenuHelperAgent for one menu click.
nonisolated struct AgentRequest: Codable, Equatable, Sendable {
    var action: AgentAction
    var fileLocations: [URL]
}

/// The agent's reply. It is sent as soon as the agent accepts a request, before the action runs,
/// so the extension never waits on user interaction that happens inside the agent.
nonisolated struct AgentRequestAcknowledgement: Codable, Equatable, Sendable {
    var accepted = true
}

nonisolated enum AgentService {
    /// Info.plist key that carries the agent's Mach service name into every target.
    /// The value comes from the `MENUHELPER_AGENT_MACH_SERVICE_NAME` build setting, so Debug and Release builds never share it.
    static let machServiceNameInformationPropertyListKey = "MenuHelperAgentMachServiceName"

    static func machServiceName(in bundle: Bundle) -> String? {
        bundle.object(forInfoDictionaryKey: machServiceNameInformationPropertyListKey) as? String
    }

    /// The launchd property list inside `Contents/Library/LaunchAgents/` is named after the Mach service it vends.
    static func launchdPropertyListName(forMachServiceName machServiceName: String) -> String {
        machServiceName + ".plist"
    }
}
