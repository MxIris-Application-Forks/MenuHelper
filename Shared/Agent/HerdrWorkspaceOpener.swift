//
//  HerdrWorkspaceOpener.swift
//  MenuHelper
//

import Foundation

nonisolated enum HerdrWorkspaceOpeningError: Error, Equatable, LocalizedError {
    case herdrNotFound(searchedLocations: [URL])
    case commandFailed(arguments: [String], message: String)
    case unreadableWorkspaceList(String)

    var errorDescription: String? {
        switch self {
        case .herdrNotFound:
            String(
                localized: "Cannot find the herdr command.",
                comment: "Open in herdr failure when no herdr executable is installed in a known location"
            )
        case .commandFailed:
            String(
                localized: "herdr could not open the folder.",
                comment: "Open in herdr failure when a herdr command exits with an error"
            )
        case .unreadableWorkspaceList:
            String(
                localized: "herdr returned a workspace list MenuHelper cannot read.",
                comment: "Open in herdr failure when herdr workspace list output cannot be decoded"
            )
        }
    }

    var failureReason: String? {
        switch self {
        case let .herdrNotFound(searchedLocations):
            String(
                format: String(
                    localized: "Searched:\n%@",
                    comment: "Locations searched for the herdr command, one per line"
                ),
                searchedLocations.map(\.path).joined(separator: "\n")
            )
        case let .commandFailed(arguments, message):
            "herdr \(arguments.joined(separator: " "))\n\(message)"
        case let .unreadableWorkspaceList(description):
            description
        }
    }
}

/// Opens folders as herdr workspaces through the herdr CLI.
nonisolated struct HerdrWorkspaceOpener: Sendable {
    var herdrExecutableLocation: URL
    var commandRunner: any CommandRunning

    /// Returns the workspace commands that ran, in order.
    @discardableResult
    func open(directoryLocations: [URL]) async throws -> [HerdrWorkspaceCommand] {
        let workspaceListResult = try await runHerdr(arguments: HerdrWorkspacePlanner.workspaceListArguments)
        let existingWorkspaces: [HerdrWorkspace]
        do {
            existingWorkspaces = try HerdrWorkspacePlanner.workspaces(
                fromWorkspaceListOutput: workspaceListResult.standardOutput
            )
        } catch {
            throw HerdrWorkspaceOpeningError.unreadableWorkspaceList(String(describing: error))
        }

        var executedCommands: [HerdrWorkspaceCommand] = []
        for directoryLocation in directoryLocations {
            let workspaceCommand = HerdrWorkspacePlanner.command(
                for: directoryLocation,
                existingWorkspaces: existingWorkspaces
            )
            try await runHerdr(arguments: workspaceCommand.arguments)
            executedCommands.append(workspaceCommand)
        }
        return executedCommands
    }

    @discardableResult
    private func runHerdr(arguments: [String]) async throws -> CommandResult {
        let commandResult = try await commandRunner.run(
            executableLocation: herdrExecutableLocation,
            arguments: arguments
        )
        guard commandResult.terminationStatus == 0 else {
            throw HerdrWorkspaceOpeningError.commandFailed(
                arguments: arguments,
                message: HerdrWorkspacePlanner.failureMessage(fromStandardError: commandResult.standardError)
            )
        }
        return commandResult
    }
}
