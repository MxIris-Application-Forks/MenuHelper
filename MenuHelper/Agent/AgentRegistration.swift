//
//  AgentRegistration.swift
//  MenuHelper
//

import Foundation
import Observation
import OSToolbox
import ServiceManagement

/// Registers MenuHelperAgent with launchd and reports its state to the settings window.
@Loggable(subsystem: "com.JH.MenuHelper")
@MainActor
@Observable
final class AgentRegistration {
    static let shared = AgentRegistration()

    private(set) var registrationState: AgentRegistrationState = .notRegistered
    private(set) var failureDescription: String?

    private static let registeredFingerprintDefaultsKey = "AGENT_REGISTERED_FINGERPRINT"

    private init() {}

    /// Registers the agent when the system does not know it, and replaces a registration
    /// made from another property list or another copy of the app. Leaves an agent the user turned off alone.
    func updateAtLaunch() async {
        guard let launchdPropertyListName = Self.launchdPropertyListName() else {
            #log(.fault, "The app's Info.plist has no \(AgentService.machServiceNameInformationPropertyListKey, privacy: .public)")
            return
        }
        let launchdPropertyListLocation = Bundle.main.bundleURL
            .appending(path: "Contents/Library/LaunchAgents", directoryHint: .isDirectory)
            .appending(path: launchdPropertyListName, directoryHint: .notDirectory)
        let launchdPropertyList: Data
        do {
            launchdPropertyList = try Data(contentsOf: launchdPropertyListLocation)
        } catch {
            #log(.fault, "Cannot read the agent's launchd property list at \(launchdPropertyListLocation.path, privacy: .public): \(error, privacy: .public)")
            return
        }
        let currentFingerprint = AgentRegistrationFingerprint(
            launchdPropertyList: launchdPropertyList,
            applicationBundlePath: Bundle.main.bundlePath
        )

        let launchStep = AgentRegistrationPolicy.launchStep(
            for: Self.registrationState(of: SMAppService.agent(plistName: launchdPropertyListName)),
            registeredFingerprint: Self.registeredFingerprint(),
            currentFingerprint: currentFingerprint
        )
        do {
            switch launchStep {
            case .leaveUnchanged:
                break
            case .register:
                try SMAppService.agent(plistName: launchdPropertyListName).register()
                Self.storeRegisteredFingerprint(currentFingerprint)
                #log(.default, "Registered MenuHelperAgent")
            case .unregisterThenRegister:
                // The async variant returns only after launchd has stopped the running agent.
                // `SMAppService` is not Sendable, so every call gets its own instance.
                try await SMAppService.agent(plistName: launchdPropertyListName).unregister()
                try SMAppService.agent(plistName: launchdPropertyListName).register()
                Self.storeRegisteredFingerprint(currentFingerprint)
                #log(.default, "Replaced an outdated MenuHelperAgent registration")
            }
            failureDescription = nil
        } catch {
            failureDescription = error.localizedDescription
            #log(.error, "Cannot register MenuHelperAgent: \(error, privacy: .public)")
        }
        refreshState()
    }

    func refreshState() {
        guard let launchdPropertyListName = Self.launchdPropertyListName() else { return }
        registrationState = Self.registrationState(of: SMAppService.agent(plistName: launchdPropertyListName))
    }

    func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    private static func launchdPropertyListName() -> String? {
        AgentService.machServiceName(in: .main).map(AgentService.launchdPropertyListName(forMachServiceName:))
    }

    private static func registrationState(of service: SMAppService) -> AgentRegistrationState {
        switch service.status {
        case .notRegistered:
            .notRegistered
        case .enabled:
            .enabled
        case .requiresApproval:
            .requiresApproval
        case .notFound:
            .notFound
        @unknown default:
            .notFound
        }
    }

    private static func registeredFingerprint() -> AgentRegistrationFingerprint? {
        guard let fingerprintData = UserDefaults.standard.data(forKey: registeredFingerprintDefaultsKey) else {
            return nil
        }
        return try? JSONDecoder().decode(AgentRegistrationFingerprint.self, from: fingerprintData)
    }

    private static func storeRegisteredFingerprint(_ fingerprint: AgentRegistrationFingerprint) {
        guard let fingerprintData = try? JSONEncoder().encode(fingerprint) else { return }
        UserDefaults.standard.set(fingerprintData, forKey: registeredFingerprintDefaultsKey)
    }
}
