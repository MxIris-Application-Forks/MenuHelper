import Foundation
import Testing

@testable import MenuHelperFileOperations

@Suite("Directories handed to Finder Sync")
struct FinderSyncDirectoriesTests {
    private static let homeDirectoryPath = "/Users/tester"

    @Test("Mounted volumes join the folders the user picked")
    func mountedVolumesJoinUserSelectedFolders() {
        let directoryURLs = FinderSyncDirectories.directoryURLs(
            userSelectedPaths: ["/Users/tester", "/Volumes/Code"],
            visibleVolumeURLs: [
                URL(fileURLWithPath: "/Volumes/Code", isDirectory: true),
                URL(fileURLWithPath: "/Volumes/Backup", isDirectory: true),
            ]
        )

        #expect(Set(directoryURLs.map(\.path)) == ["/Users/tester", "/Volumes/Code", "/Volumes/Backup"])
        #expect(directoryURLs.count == 3)
    }

    @Test("The startup volume is included only when the user picked it")
    func startupVolumeNeedsToBePicked() {
        let startupVolumeURL = URL(fileURLWithPath: "/", isDirectory: true)

        let withoutStartupVolume = FinderSyncDirectories.directoryURLs(
            userSelectedPaths: ["/Users/tester"],
            visibleVolumeURLs: [startupVolumeURL]
        )
        let withStartupVolume = FinderSyncDirectories.directoryURLs(
            userSelectedPaths: ["/"],
            visibleVolumeURLs: [startupVolumeURL]
        )

        #expect(withoutStartupVolume.map(\.path) == ["/Users/tester"])
        #expect(withStartupVolume.map(\.path) == ["/"])
    }

    @Test("Recorded volumes and system mount points are dropped", arguments: [
        ("/Volumes/Code", RecordedDirectoryState.volumeRoot),
        ("/Volumes/Some Installer", .missing),
        ("/private/tmp/tmp-mount-0Z7pPo", .missing),
        ("/private/var/run/com.apple.security.cryptexd/mnt/Runtime", .volumeRoot),
        ("/System/Volumes/Update/mnt1", .directory),
        ("/Library/Developer/CoreSimulator/Cryptex/Images/bundle/SimRuntimeBundle-1", .directory),
        ("/Users/tester/Library/Developer/DVTDownloads/MetalToolchain/mounts/1", .directory),
    ])
    func recordedVolumeIsDropped(path: String, state: RecordedDirectoryState) {
        #expect(userSelectedPaths(in: [path: state]).isEmpty)
    }

    @Test("Folders the user picked are kept", arguments: [
        ("/", RecordedDirectoryState.volumeRoot),
        ("/Applications", .directory),
        ("/Users/tester", .directory),
        ("/Users/tester/Library/Mobile Documents/com~apple~CloudDocs", .directory),
        ("/Volumes/Code/Projects", .directory),
        // The disk holding this folder may just be unplugged.
        ("/Volumes/Backup/Photos", .missing),
        // A plain folder someone created in /Volumes is not covered by the mounted volumes.
        ("/Volumes/NotAVolume", .directory),
    ])
    func userSelectedFolderIsKept(path: String, state: RecordedDirectoryState) {
        #expect(userSelectedPaths(in: [path: state]) == [path])
    }

    @Test("Kept folders stay in the order the user arranged")
    func keptFoldersStayInOrder() {
        let userSelectedPaths = FinderSyncDirectories.userSelectedPaths(
            inRecordedPaths: ["/Users/tester", "/Volumes/Gone", "/Applications", "/"],
            homeDirectoryPath: Self.homeDirectoryPath,
            stateOfDirectory: { $0 == "/Volumes/Gone" ? .missing : .directory }
        )

        #expect(userSelectedPaths == ["/Users/tester", "/Applications", "/"])
    }

    @Test("The state of a directory is read from disk")
    func stateIsReadFromDisk() throws {
        let temporaryDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        #expect(FinderSyncDirectories.currentState(ofDirectoryAtPath: temporaryDirectory.path) == .missing)

        try FileManager.default.createDirectory(at: temporaryDirectory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: temporaryDirectory) }

        #expect(FinderSyncDirectories.currentState(ofDirectoryAtPath: temporaryDirectory.path) == .directory)
        #expect(FinderSyncDirectories.currentState(ofDirectoryAtPath: "/") == .volumeRoot)
    }

    private func userSelectedPaths(in recordedDirectories: [String: RecordedDirectoryState]) -> [String] {
        FinderSyncDirectories.userSelectedPaths(
            inRecordedPaths: Array(recordedDirectories.keys),
            homeDirectoryPath: Self.homeDirectoryPath,
            stateOfDirectory: { recordedDirectories[$0] ?? .missing }
        )
    }
}
