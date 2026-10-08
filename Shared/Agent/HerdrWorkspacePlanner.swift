//
//  HerdrWorkspacePlanner.swift
//  MenuHelper
//

import Foundation

/// A workspace reported by `herdr workspace list`.
nonisolated struct HerdrWorkspace: Equatable, Sendable {
    var workspaceIdentifier: String
    /// Present only for workspaces herdr recognised as a Git checkout.
    var checkoutLocation: URL?
}

/// One herdr CLI invocation that brings a folder into view.
nonisolated enum HerdrWorkspaceCommand: Equatable, Sendable {
    case focus(workspaceIdentifier: String)
    case create(directoryLocation: URL)

    var arguments: [String] {
        switch self {
        case let .focus(workspaceIdentifier):
            ["workspace", "focus", workspaceIdentifier]
        case let .create(directoryLocation):
            ["workspace", "create", "--cwd", directoryLocation.path, "--focus"]
        }
    }
}

nonisolated enum HerdrWorkspacePlanner {
    static let workspaceListArguments = ["workspace", "list"]

    /// Folders open as themselves and files open their containing folder.
    /// A folder reached more than once keeps only its first position.
    static func directoryLocations(
        for fileLocations: [URL],
        isDirectory: (URL) -> Bool
    ) -> [URL] {
        var seenPaths: Set<String> = []
        var directoryLocations: [URL] = []
        for fileLocation in fileLocations {
            let standardizedLocation = fileLocation.standardizedFileURL
            let directoryLocation = isDirectory(standardizedLocation)
                ? standardizedLocation
                : standardizedLocation.deletingLastPathComponent()
            if seenPaths.insert(comparablePath(of: directoryLocation)).inserted {
                directoryLocations.append(directoryLocation)
            }
        }
        return directoryLocations
    }

    static func workspaces(fromWorkspaceListOutput workspaceListOutput: Data) throws -> [HerdrWorkspace] {
        let response = try JSONDecoder().decode(WorkspaceListResponse.self, from: workspaceListOutput)
        return response.result.workspaces.map { workspace in
            HerdrWorkspace(
                workspaceIdentifier: workspace.workspaceIdentifier,
                checkoutLocation: workspace.worktree.map { worktree in
                    URL(fileURLWithPath: worktree.checkoutPath, isDirectory: true)
                }
            )
        }
    }

    /// Focuses the workspace that already shows this checkout; otherwise creates a new one.
    /// herdr reports no working directory for workspaces outside Git, so those are always created anew.
    static func command(
        for directoryLocation: URL,
        existingWorkspaces: [HerdrWorkspace]
    ) -> HerdrWorkspaceCommand {
        let directoryPath = comparablePath(of: directoryLocation)
        let matchingWorkspace = existingWorkspaces.first { workspace in
            workspace.checkoutLocation.map(comparablePath(of:)) == directoryPath
        }
        if let matchingWorkspace {
            return .focus(workspaceIdentifier: matchingWorkspace.workspaceIdentifier)
        }
        return .create(directoryLocation: directoryLocation)
    }

    /// Processes launched by launchd get a minimal `PATH`, so the usual install locations are searched explicitly.
    static func herdrExecutableCandidateLocations(homeDirectoryLocation: URL) -> [URL] {
        [
            URL(fileURLWithPath: "/opt/homebrew/bin/herdr"),
            URL(fileURLWithPath: "/usr/local/bin/herdr"),
            homeDirectoryLocation.appendingPathComponent(".local/bin/herdr"),
        ]
    }

    static func herdrExecutableLocation(
        homeDirectoryLocation: URL,
        isExecutableFile: (String) -> Bool
    ) -> URL? {
        herdrExecutableCandidateLocations(homeDirectoryLocation: homeDirectoryLocation)
            .first { candidateLocation in isExecutableFile(candidateLocation.path) }
    }

    /// herdr prints failures as `{"error":{"code":…,"message":…}}` on standard error.
    static func failureMessage(fromStandardError standardError: Data) -> String {
        if let failureResponse = try? JSONDecoder().decode(FailureResponse.self, from: standardError) {
            return failureResponse.error.message
        }
        return String(decoding: standardError, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func comparablePath(of location: URL) -> String {
        location.standardizedFileURL.resolvingSymlinksInPath().path
    }
}

nonisolated private struct WorkspaceListResponse: Decodable {
    struct Result: Decodable {
        var workspaces: [Workspace]
    }

    struct Workspace: Decodable {
        var workspaceIdentifier: String
        var worktree: Worktree?

        enum CodingKeys: String, CodingKey {
            case workspaceIdentifier = "workspace_id"
            case worktree
        }
    }

    struct Worktree: Decodable {
        var checkoutPath: String

        enum CodingKeys: String, CodingKey {
            case checkoutPath = "checkout_path"
        }
    }

    var result: Result
}

nonisolated private struct FailureResponse: Decodable {
    struct Failure: Decodable {
        var message: String
    }

    var error: Failure
}
