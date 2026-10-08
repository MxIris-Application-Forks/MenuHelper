//
//  CommandRunner.swift
//  MenuHelper
//

import Foundation

nonisolated struct CommandResult: Equatable, Sendable {
    var terminationStatus: Int32
    var standardOutput: Data
    var standardError: Data
}

nonisolated protocol CommandRunning: Sendable {
    func run(executableLocation: URL, arguments: [String]) async throws -> CommandResult
}

/// Runs a command with `Process` and collects both output streams.
nonisolated struct ProcessCommandRunner: CommandRunning {
    func run(executableLocation: URL, arguments: [String]) async throws -> CommandResult {
        // The blocking reads and the wait run on a dispatch queue rather than the Swift concurrency thread pool.
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(with: Result {
                    try Self.runToCompletion(executableLocation: executableLocation, arguments: arguments)
                })
            }
        }
    }

    private static func runToCompletion(executableLocation: URL, arguments: [String]) throws -> CommandResult {
        let process = Process()
        process.executableURL = executableLocation
        process.arguments = arguments
        let standardOutputPipe = Pipe()
        let standardErrorPipe = Pipe()
        process.standardOutput = standardOutputPipe
        process.standardError = standardErrorPipe
        process.standardInput = FileHandle.nullDevice
        try process.run()

        // Both pipes are drained at the same time: a child that fills one pipe's buffer
        // while the other is being read would otherwise block forever.
        let standardErrorReader = BackgroundPipeReader(fileHandle: standardErrorPipe.fileHandleForReading)
        let standardOutput = standardOutputPipe.fileHandleForReading.readDataToEndOfFile()
        let standardError = standardErrorReader.waitForData()
        process.waitUntilExit()
        return CommandResult(
            terminationStatus: process.terminationStatus,
            standardOutput: standardOutput,
            standardError: standardError
        )
    }
}

nonisolated private final class BackgroundPipeReader: @unchecked Sendable {
    // `data` is written once before `completion` is signalled and read only after waiting on it.
    private let completion = DispatchSemaphore(value: 0)
    private var data = Data()

    init(fileHandle: FileHandle) {
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            data = fileHandle.readDataToEndOfFile()
            completion.signal()
        }
    }

    func waitForData() -> Data {
        completion.wait()
        return data
    }
}
