//
//  FinderSyncDirectories.swift
//  MenuHelper
//

import Foundation

nonisolated enum RecordedDirectoryState: Equatable, Sendable {
    case missing
    case volumeRoot
    case directory
}

/// Decides which directories Finder asks the extension about.
nonisolated enum FinderSyncDirectories {
    /// The folders the user picked together with the volumes that are mounted right now.
    ///
    /// The startup volume is left out unless the user picked it, so that the contextual menu
    /// does not appear everywhere by default.
    static func directoryURLs(
        userSelectedPaths: [String],
        visibleVolumeURLs: [URL]
    ) -> Set<URL> {
        let visibleVolumePaths = visibleVolumeURLs.map(\.path).filter { $0 != startupVolumePath }
        return Set((userSelectedPaths + visibleVolumePaths).map { URL(fileURLWithPath: $0, isDirectory: true) })
    }

    /// Removes the volumes that earlier versions added to the user's list each time one was mounted.
    ///
    /// Nothing recorded whether a person or the extension added an entry, so this goes by what the
    /// entry is: a volume, a mount point that is gone, or a place where only system tools mount.
    static func userSelectedPaths(
        inRecordedPaths recordedPaths: [String],
        homeDirectoryPath: String,
        stateOfDirectory: (String) -> RecordedDirectoryState
    ) -> [String] {
        let systemMountLocations = [
            "/System/Volumes/",
            "/Library/Developer/CoreSimulator/",
            homeDirectoryPath + "/Library/Developer/",
        ]
        return recordedPaths.filter { recordedPath in
            if recordedPath == startupVolumePath { return true }
            if systemMountLocations.contains(where: recordedPath.hasPrefix) { return false }
            switch stateOfDirectory(recordedPath) {
            case .directory:
                return true
            case .volumeRoot:
                return false
            case .missing:
                // A folder inside a volume comes back when its disk is plugged in again.
                return isInsideVolume(recordedPath)
            }
        }
    }

    static func currentState(ofDirectoryAtPath path: String) -> RecordedDirectoryState {
        guard FileManager.default.fileExists(atPath: path) else { return .missing }
        let resourceValues = try? URL(fileURLWithPath: path).resourceValues(forKeys: [.isVolumeKey])
        return resourceValues?.isVolume == true ? .volumeRoot : .directory
    }

    private static let startupVolumePath = "/"

    private static func isInsideVolume(_ path: String) -> Bool {
        let pathComponents = URL(fileURLWithPath: path).pathComponents
        return pathComponents.count > 3 && pathComponents[1] == "Volumes"
    }
}
