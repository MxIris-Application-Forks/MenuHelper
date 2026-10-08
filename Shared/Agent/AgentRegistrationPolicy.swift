//
//  AgentRegistrationPolicy.swift
//  MenuHelper
//

import Foundation

/// Mirrors `SMAppService.Status` so the launch decision can be tested without ServiceManagement.
nonisolated enum AgentRegistrationState: Equatable, Sendable {
    case notRegistered
    case enabled
    case requiresApproval
    case notFound
}

/// What was registered last time. launchd keeps running whatever program the property list named
/// at registration, so a change to either the property list or the app's location needs a fresh registration.
nonisolated struct AgentRegistrationFingerprint: Codable, Equatable, Sendable {
    var launchdPropertyList: Data
    var applicationBundlePath: String
}

nonisolated enum AgentRegistrationStep: Equatable, Sendable {
    case register
    /// `SMAppService.register()` does nothing for an agent that is already registered,
    /// so an outdated registration has to be removed first.
    case unregisterThenRegister
    case leaveUnchanged
}

nonisolated enum AgentRegistrationPolicy {
    static func launchStep(
        for registrationState: AgentRegistrationState,
        registeredFingerprint: AgentRegistrationFingerprint?,
        currentFingerprint: AgentRegistrationFingerprint
    ) -> AgentRegistrationStep {
        switch registrationState {
        case .notRegistered, .notFound:
            // `.notFound` is not a registration: unregistering an agent the system cannot find fails.
            .register
        case .enabled:
            registeredFingerprint == currentFingerprint ? .leaveUnchanged : .unregisterThenRegister
        case .requiresApproval:
            // The user turned the agent off in System Settings; keep that choice.
            .leaveUnchanged
        }
    }
}
