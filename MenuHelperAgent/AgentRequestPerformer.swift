//
//  AgentRequestPerformer.swift
//  MenuHelperAgent
//

import AppKit
import OSToolbox

/// Performs agent requests and owns everything the user sees as a result.
@Loggable(subsystem: "com.JH.MenuHelper")
final class AgentRequestPerformer {
    static let shared = AgentRequestPerformer()

    private init() {}

    func perform(_ request: AgentRequest) async {
        switch request.action {
        case .openInHerdr:
            await openInHerdr(fileLocations: request.fileLocations)
        }
    }

    private func openInHerdr(fileLocations: [URL]) async {
        let directoryLocations = HerdrWorkspacePlanner.directoryLocations(for: fileLocations) { fileLocation in
            // A symbolic link to a folder opens that folder rather than the folder containing the link.
            let resourceValues = try? fileLocation.resolvingSymlinksInPath().resourceValues(forKeys: [.isDirectoryKey])
            return resourceValues?.isDirectory ?? false
        }
        guard !directoryLocations.isEmpty else {
            #log(.error, "Open in herdr received no file locations")
            return
        }

        let homeDirectoryLocation = FileManager.default.homeDirectoryForCurrentUser
        do {
            guard let herdrExecutableLocation = HerdrWorkspacePlanner.herdrExecutableLocation(
                homeDirectoryLocation: homeDirectoryLocation,
                isExecutableFile: FileManager.default.isExecutableFile(atPath:)
            ) else {
                throw HerdrWorkspaceOpeningError.herdrNotFound(
                    searchedLocations: HerdrWorkspacePlanner.herdrExecutableCandidateLocations(
                        homeDirectoryLocation: homeDirectoryLocation
                    )
                )
            }
            let workspaceOpener = HerdrWorkspaceOpener(
                herdrExecutableLocation: herdrExecutableLocation,
                commandRunner: ProcessCommandRunner()
            )
            let executedCommands = try await workspaceOpener.open(directoryLocations: directoryLocations)
            #log(.default, "Ran \(executedCommands.count) herdr workspace commands")
            bringTerminalApplicationForward()
        } catch {
            #log(.error, "Open in herdr failed: \(error, privacy: .public)")
            presentFailure(error)
        }
    }

    /// herdr focuses the workspace inside its own clients; the terminal hosting them still has to come forward.
    private func bringTerminalApplicationForward() {
        let terminalBundleIdentifier = TerminalApplication.resolvedBundleIdentifier(
            storedBundleIdentifier: UserDefaults.group.string(forKey: Key.herdrTerminalApplicationBundleIdentifier),
            isInstalled: { bundleIdentifier in
                NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) != nil
            }
        )
        guard let terminalApplicationLocation = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: terminalBundleIdentifier
        ) else {
            #log(.error, "No terminal app is installed for \(terminalBundleIdentifier, privacy: .public)")
            return
        }
        NSWorkspace.shared.openApplication(
            at: terminalApplicationLocation,
            configuration: NSWorkspace.OpenConfiguration()
        ) { _, error in
            if let error {
                #log(.error, "Cannot bring \(terminalBundleIdentifier, privacy: .public) forward: \(error, privacy: .public)")
            }
        }
    }

    private func presentFailure(_ error: any Error) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.icon = containingApplicationIcon
        alert.messageText = error.localizedDescription
        alert.informativeText = (error as? any LocalizedError)?.failureReason ?? ""
        NSApp.activate()
        alert.runModal()
    }

    /// The agent ships inside `MenuHelper.app/Contents/Helpers/`, so its alerts carry MenuHelper's icon.
    private var containingApplicationIcon: NSImage {
        let containingApplicationLocation = Bundle.main.bundleURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return NSWorkspace.shared.icon(forFile: containingApplicationLocation.path)
    }
}
