//
//  FolderItemStore.swift
//  FolderItemStore
//
//  Created by Kyle on 2021/10/10.
//

import FinderSync
import OrderedCollections
import os.log
import SwiftUI

private let logger = Logger(subsystem: subsystem, category: "folder_item_store")

@MainActor
@Observable
final class FolderItemStore {
    private(set) var bookmarkItems: [BookmarkFolderItem] = []
    /// Folders the user picked. Mounted volumes are looked up when needed and never stored here.
    private(set) var syncItems: [SyncFolderItem] = []
    @ObservationIgnored private var appliedDirectoryURLs: Set<URL>?

    // MARK: - Init

    init() {
        try? load()
    }

    func refresh() {
        try? load()
    }

    // MARK: - Finder Sync Directories

    /// Hands Finder the user's folders together with the volumes that are mounted right now.
    func applyFinderSyncDirectories() {
        let visibleVolumeURLs = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: nil,
            options: .skipHiddenVolumes
        ) ?? []
        let directoryURLs = FinderSyncDirectories.directoryURLs(
            userSelectedPaths: syncItems.map(\.path),
            visibleVolumeURLs: visibleVolumeURLs
        )
        // Hidden volumes come and go all the time; Finder only needs to hear about real changes.
        guard directoryURLs != appliedDirectoryURLs else { return }
        appliedDirectoryURLs = directoryURLs
        FIFinderSyncController.default().directoryURLs = directoryURLs
        logger.notice("Sync directory set to \(directoryURLs.map(\.path).sorted().joined(separator: "\n"), privacy: .public)")
    }

    // MARK: - Append Item

    @MainActor func appendItems(_ items: [BookmarkFolderItem]) {
        bookmarkItems.append(contentsOf: items.filter { !bookmarkItems.contains($0) })
        try? save()
    }

    @MainActor func appendItems(_ items: [SyncFolderItem]) {
        syncItems.append(contentsOf: items.filter { !syncItems.contains($0) })
        try? save()
    }

    @MainActor func insertItems(_ items: [BookmarkFolderItem], at index: Int) {
        bookmarkItems.insert(contentsOf: items.filter { !bookmarkItems.contains($0) }, at: index)
        try? save()
    }

    @MainActor func insertItems(_ items: [SyncFolderItem], at index: Int) {
        syncItems.insert(contentsOf: items.filter { !syncItems.contains($0) }, at: index)
        try? save()
    }

    @MainActor func appendItem(_ item: BookmarkFolderItem) {
        if !bookmarkItems.contains(item) {
            bookmarkItems.append(item)
        }
        try? save()
    }

    // MARK: - Delete Items

    @MainActor func deleteBookmarkItems(offsets: IndexSet) {
        withAnimation {
            bookmarkItems.remove(atOffsets: offsets)
        }
        try? save()
    }

    @MainActor func deleteSyncItems(offsets: IndexSet) {
        withAnimation {
            syncItems.remove(atOffsets: offsets)
        }
        try? save()
    }

    func deleteAllBookmarkItems() {
        withAnimation {
            bookmarkItems.removeAll()
        }
        try? save()
    }

    func deleteAllSyncItems() {
        withAnimation {
            syncItems.removeAll()
        }
        try? save()
    }

    // MARK: - UserDefaults

    @MainActor
    private func load() throws {
        if let bookmarkItemData = UserDefaults.group.data(forKey: "BOOKMARK_ITEMS"),
           let syncItemData = UserDefaults.group.data(forKey: "SYNC_ITEMS") {
            let decoder = PropertyListDecoder()
            bookmarkItems = try decoder.decode([BookmarkFolderItem].self, from: bookmarkItemData)
            syncItems = try decoder.decode([SyncFolderItem].self, from: syncItemData)
        } else {
            syncItems = SyncFolderItem.defaultFolders
        }
        applyFinderSyncDirectories()
    }

    @MainActor
    private func save() throws {
        let encoder = PropertyListEncoder()
        let bookmarkItemData = try encoder.encode(OrderedSet(bookmarkItems))
        let syncItemData = try encoder.encode(OrderedSet(syncItems))
        UserDefaults.group.set(bookmarkItemData, forKey: "BOOKMARK_ITEMS")
        UserDefaults.group.set(syncItemData, forKey: "SYNC_ITEMS")
        channel.send(name: "RefreshFolderItems")
    }

    /// Earlier versions stored every volume that was ever mounted. Removes those entries once and
    /// keeps the original list under `SYNC_ITEMS_BEFORE_VOLUME_REMOVAL`.
    ///
    /// Call this from the app before any store loads: a store that already holds the old list
    /// would write it back on its next save.
    static func removeRecordedVolumesIfNeeded() {
        let userDefaults = UserDefaults.group
        guard !userDefaults.bool(forKey: "REMOVED_RECORDED_VOLUMES") else { return }

        if let recordedItemData = userDefaults.data(forKey: "SYNC_ITEMS") {
            do {
                let recordedPaths = try PropertyListDecoder()
                    .decode([SyncFolderItem].self, from: recordedItemData)
                    .map(\.path)
                let userSelectedPaths = FinderSyncDirectories.userSelectedPaths(
                    inRecordedPaths: recordedPaths,
                    homeDirectoryPath: SyncFolderItem.home?.path ?? NSHomeDirectory(),
                    stateOfDirectory: FinderSyncDirectories.currentState(ofDirectoryAtPath:)
                )
                let userSelectedItems = userSelectedPaths.map { SyncFolderItem(URL(fileURLWithPath: $0)) }
                let userSelectedItemData = try PropertyListEncoder().encode(userSelectedItems)
                userDefaults.set(recordedItemData, forKey: "SYNC_ITEMS_BEFORE_VOLUME_REMOVAL")
                userDefaults.set(userSelectedItemData, forKey: "SYNC_ITEMS")
                logger.notice("Removed \(recordedPaths.count - userSelectedPaths.count) recorded volumes, kept \(userSelectedPaths.count) folders")
            } catch {
                logger.error("Failed to remove recorded volumes: \(error.localizedDescription, privacy: .public)")
                return
            }
        }
        userDefaults.set(true, forKey: "REMOVED_RECORDED_VOLUMES")
        channel.send(name: "RefreshFolderItems")
    }
}
