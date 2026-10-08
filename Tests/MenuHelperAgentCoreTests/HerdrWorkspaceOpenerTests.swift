import Foundation
import Testing

@testable import MenuHelperAgentCore

@Suite("Opening folders as herdr workspaces")
struct HerdrWorkspaceOpenerTests {
    private let herdrExecutableLocation = URL(fileURLWithPath: "/opt/homebrew/bin/herdr")

    @Test("A folder herdr does not show yet becomes a new focused workspace")
    func folderWithoutWorkspaceIsCreatedAndFocused() async throws {
        let herdr = RecordingHerdr(workspaceList: Self.workspaceListWithRuntimeViewerCheckout)
        let opener = HerdrWorkspaceOpener(herdrExecutableLocation: herdrExecutableLocation, commandRunner: herdr)
        let projectLocation = URL(fileURLWithPath: "/Volumes/Repositories/Private/Fork/App/MenuHelper", isDirectory: true)

        try await opener.open(directoryLocations: [projectLocation])

        #expect(herdr.receivedArguments() == [
            ["workspace", "list"],
            ["workspace", "create", "--cwd", "/Volumes/Repositories/Private/Fork/App/MenuHelper", "--focus"],
        ])
    }

    @Test("A Git checkout herdr already shows is focused instead of opened twice")
    func existingCheckoutIsFocused() async throws {
        let herdr = RecordingHerdr(workspaceList: Self.workspaceListWithRuntimeViewerCheckout)
        let opener = HerdrWorkspaceOpener(herdrExecutableLocation: herdrExecutableLocation, commandRunner: herdr)
        let checkoutLocation = URL(
            fileURLWithPath: "/Volumes/Repositories/Private/Org/MxIris-Reverse-Engineering/RuntimeViewer",
            isDirectory: true
        )

        try await opener.open(directoryLocations: [checkoutLocation])

        #expect(herdr.receivedArguments().last == ["workspace", "focus", "w8"])
    }

    @Test("A checkout reached through a symbolic link still matches its workspace")
    func checkoutReachedThroughSymbolicLinkMatches() async throws {
        let testDirectory = try makeTemporaryTestDirectory()
        defer { try? FileManager.default.removeItem(at: testDirectory) }
        let checkoutLocation = testDirectory.appendingPathComponent("Checkout", isDirectory: true)
        try FileManager.default.createDirectory(at: checkoutLocation, withIntermediateDirectories: false)
        let symbolicLinkLocation = testDirectory.appendingPathComponent("Linked Checkout")
        try FileManager.default.createSymbolicLink(at: symbolicLinkLocation, withDestinationURL: checkoutLocation)
        let workspaceList = """
            {"result":{"workspaces":[{"workspace_id":"w3","worktree":{"checkout_path":"\(checkoutLocation.path)"}}]}}
            """
        let herdr = RecordingHerdr(workspaceList: workspaceList)
        let opener = HerdrWorkspaceOpener(herdrExecutableLocation: herdrExecutableLocation, commandRunner: herdr)

        try await opener.open(directoryLocations: [symbolicLinkLocation])

        #expect(herdr.receivedArguments().last == ["workspace", "focus", "w3"])
    }

    @Test("A herdr failure reports herdr's own message")
    func herdrFailureReportsHerdrMessage() async throws {
        let herdr = RecordingHerdr(
            workspaceList: "",
            failure: CommandResult(
                terminationStatus: 1,
                standardOutput: Data(),
                standardError: Data(#"{"id":"cli:workspace:list","error":{"code":"server_not_running","message":"no herdr server is running at /Users/JH/.config/herdr/herdr.sock; run `herdr` to start or attach it"}}"#.utf8)
            )
        )
        let opener = HerdrWorkspaceOpener(herdrExecutableLocation: herdrExecutableLocation, commandRunner: herdr)

        let thrownError = await #expect(throws: HerdrWorkspaceOpeningError.self) {
            try await opener.open(directoryLocations: [URL(fileURLWithPath: "/tmp", isDirectory: true)])
        }

        #expect(thrownError == .commandFailed(
            arguments: ["workspace", "list"],
            message: "no herdr server is running at /Users/JH/.config/herdr/herdr.sock; run `herdr` to start or attach it"
        ))
    }

    @Test("Every selected folder opens, in selection order")
    func everySelectedFolderOpensInOrder() async throws {
        let herdr = RecordingHerdr(workspaceList: Self.workspaceListWithRuntimeViewerCheckout)
        let opener = HerdrWorkspaceOpener(herdrExecutableLocation: herdrExecutableLocation, commandRunner: herdr)

        try await opener.open(directoryLocations: [
            URL(fileURLWithPath: "/Volumes/Projects/First", isDirectory: true),
            URL(fileURLWithPath: "/Volumes/Projects/Second", isDirectory: true),
        ])

        #expect(herdr.receivedArguments().dropFirst() == [
            ["workspace", "create", "--cwd", "/Volumes/Projects/First", "--focus"],
            ["workspace", "create", "--cwd", "/Volumes/Projects/Second", "--focus"],
        ])
    }

    // Trimmed from the output of `herdr workspace list` (herdr 0.9.3).
    private static let workspaceListWithRuntimeViewerCheckout = """
        {"id":"cli:workspace:list","result":{"type":"workspace_list","workspaces":[\
        {"active_tab_id":"w7:t1","agent_status":"working","focused":false,"label":"Home","number":1,"pane_count":2,"tab_count":1,"workspace_id":"w7"},\
        {"active_tab_id":"w8:t2","agent_status":"unknown","focused":false,"label":"RuntimeViewer","number":2,"pane_count":2,"tab_count":2,"workspace_id":"w8",\
        "worktree":{"checkout_path":"/Volumes/Repositories/Private/Org/MxIris-Reverse-Engineering/RuntimeViewer","is_linked_worktree":false,\
        "repo_key":"/Volumes/Repositories/Private/Org/MxIris-Reverse-Engineering/RuntimeViewer/.git","repo_name":"RuntimeViewer",\
        "repo_root":"/Volumes/Repositories/Private/Org/MxIris-Reverse-Engineering/RuntimeViewer"}}]}}
        """
}

@Suite("Choosing which folders to open")
struct HerdrDirectorySelectionTests {
    @Test("A selected file opens the folder that contains it")
    func selectedFileOpensContainingFolder() throws {
        let testDirectory = try makeTemporaryTestDirectory()
        defer { try? FileManager.default.removeItem(at: testDirectory) }
        let fileLocation = testDirectory.appendingPathComponent("Package.swift")
        try Data().write(to: fileLocation)

        let directoryLocations = HerdrWorkspacePlanner.directoryLocations(
            for: [fileLocation],
            isDirectory: Self.isExistingDirectory
        )

        #expect(directoryLocations.map(\.path) == [testDirectory.path])
    }

    @Test("A folder and a file inside it open that folder once")
    func folderAndItsFileOpenFolderOnce() throws {
        let testDirectory = try makeTemporaryTestDirectory()
        defer { try? FileManager.default.removeItem(at: testDirectory) }
        let fileLocation = testDirectory.appendingPathComponent("README.md")
        try Data().write(to: fileLocation)

        let directoryLocations = HerdrWorkspacePlanner.directoryLocations(
            for: [testDirectory, fileLocation],
            isDirectory: Self.isExistingDirectory
        )

        #expect(directoryLocations.map(\.path) == [testDirectory.path])
    }

    private static func isExistingDirectory(_ location: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: location.path, isDirectory: &isDirectory) && isDirectory.boolValue
    }
}

@Suite("Finding the herdr command")
struct HerdrExecutableLookupTests {
    private let homeDirectoryLocation = URL(fileURLWithPath: "/Users/someone", isDirectory: true)

    @Test("Homebrew's herdr wins over the other install locations")
    func homebrewInstallationWins() {
        let installedPaths: Set<String> = [
            "/opt/homebrew/bin/herdr",
            "/usr/local/bin/herdr",
            "/Users/someone/.local/bin/herdr",
        ]

        let herdrLocation = HerdrWorkspacePlanner.herdrExecutableLocation(
            homeDirectoryLocation: homeDirectoryLocation,
            isExecutableFile: installedPaths.contains
        )

        #expect(herdrLocation?.path == "/opt/homebrew/bin/herdr")
    }

    @Test("A herdr installed only under ~/.local/bin is found")
    func userLocalInstallationIsFound() {
        let herdrLocation = HerdrWorkspacePlanner.herdrExecutableLocation(
            homeDirectoryLocation: homeDirectoryLocation,
            isExecutableFile: { path in path == "/Users/someone/.local/bin/herdr" }
        )

        #expect(herdrLocation?.path == "/Users/someone/.local/bin/herdr")
    }

    @Test("No installed herdr gives no location")
    func missingInstallationGivesNothing() {
        let herdrLocation = HerdrWorkspacePlanner.herdrExecutableLocation(
            homeDirectoryLocation: homeDirectoryLocation,
            isExecutableFile: { _ in false }
        )

        #expect(herdrLocation == nil)
    }
}

/// Stands in for the herdr executable, which is the system boundary of the opener.
private final class RecordingHerdr: CommandRunning, @unchecked Sendable {
    private let accessLock = NSLock()
    private var invocations: [[String]] = []
    private let workspaceList: String
    private let failure: CommandResult?

    init(workspaceList: String, failure: CommandResult? = nil) {
        self.workspaceList = workspaceList
        self.failure = failure
    }

    func run(executableLocation: URL, arguments: [String]) async throws -> CommandResult {
        accessLock.withLock { invocations.append(arguments) }
        if let failure {
            return failure
        }
        let standardOutput = arguments == HerdrWorkspacePlanner.workspaceListArguments
            ? Data(workspaceList.utf8)
            : Data(#"{"result":{}}"#.utf8)
        return CommandResult(terminationStatus: 0, standardOutput: standardOutput, standardError: Data())
    }

    func receivedArguments() -> [[String]] {
        accessLock.withLock { invocations }
    }
}

func makeTemporaryTestDirectory() throws -> URL {
    let testDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(
        "MenuHelperAgentCoreTests-" + UUID().uuidString,
        isDirectory: true
    )
    try FileManager.default.createDirectory(at: testDirectory, withIntermediateDirectories: false)
    return testDirectory
}
