import Foundation
import Testing

@testable import MenuHelperAgentCore

@Suite("Registering the agent at launch")
struct AgentRegistrationPolicyTests {
    private static let currentFingerprint = AgentRegistrationFingerprint(
        launchdPropertyList: Data("current".utf8),
        applicationBundlePath: "/Applications/MenuHelper.app"
    )

    @Test("An agent the system does not know about is registered", arguments: [
        AgentRegistrationState.notRegistered,
        AgentRegistrationState.notFound,
    ])
    func unknownAgentIsRegistered(registrationState: AgentRegistrationState) {
        let step = AgentRegistrationPolicy.launchStep(
            for: registrationState,
            registeredFingerprint: Self.currentFingerprint,
            currentFingerprint: Self.currentFingerprint
        )

        #expect(step == .register)
    }

    @Test("An enabled agent registered from this exact property list and app is left alone")
    func upToDateAgentIsLeftAlone() {
        let step = AgentRegistrationPolicy.launchStep(
            for: .enabled,
            registeredFingerprint: Self.currentFingerprint,
            currentFingerprint: Self.currentFingerprint
        )

        #expect(step == .leaveUnchanged)
    }

    @Test("An enabled agent registered from something else is replaced", arguments: [
        // Registered before fingerprints were stored.
        nil,
        // The launchd property list changed.
        AgentRegistrationFingerprint(
            launchdPropertyList: Data("previous".utf8),
            applicationBundlePath: "/Applications/MenuHelper.app"
        ),
        // The app moved since it registered.
        AgentRegistrationFingerprint(
            launchdPropertyList: Data("current".utf8),
            applicationBundlePath: "/Users/someone/Downloads/MenuHelper.app"
        ),
    ] as [AgentRegistrationFingerprint?])
    func outdatedAgentIsReplaced(registeredFingerprint: AgentRegistrationFingerprint?) {
        let step = AgentRegistrationPolicy.launchStep(
            for: .enabled,
            registeredFingerprint: registeredFingerprint,
            currentFingerprint: Self.currentFingerprint
        )

        #expect(step == .unregisterThenRegister)
    }

    @Test("An agent the user turned off stays off, even when outdated")
    func agentTurnedOffByUserStaysOff() {
        let step = AgentRegistrationPolicy.launchStep(
            for: .requiresApproval,
            registeredFingerprint: nil,
            currentFingerprint: Self.currentFingerprint
        )

        #expect(step == .leaveUnchanged)
    }
}

@Suite("Choosing the terminal to bring forward")
struct TerminalApplicationTests {
    @Test("The stored terminal is used while it is installed")
    func storedTerminalIsUsed() {
        let bundleIdentifier = TerminalApplication.resolvedBundleIdentifier(
            storedBundleIdentifier: "com.mitchellh.ghostty",
            isInstalled: { _ in true }
        )

        #expect(bundleIdentifier == "com.mitchellh.ghostty")
    }

    @Test("Without a usable stored choice iTerm is used when installed")
    func iTermIsTheDefault() {
        let bundleIdentifier = TerminalApplication.resolvedBundleIdentifier(
            storedBundleIdentifier: "com.mitchellh.ghostty",
            isInstalled: { bundleIdentifier in bundleIdentifier == "com.googlecode.iterm2" }
        )

        #expect(bundleIdentifier == "com.googlecode.iterm2")
    }

    @Test("Terminal is the last resort")
    func terminalIsTheLastResort() {
        let bundleIdentifier = TerminalApplication.resolvedBundleIdentifier(
            storedBundleIdentifier: nil,
            isInstalled: { _ in false }
        )

        #expect(bundleIdentifier == "com.apple.Terminal")
    }
}
