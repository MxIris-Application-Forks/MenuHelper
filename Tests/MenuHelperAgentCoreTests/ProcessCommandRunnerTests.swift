import Foundation
import Testing

@testable import MenuHelperAgentCore

@Suite("Running a command")
struct ProcessCommandRunnerTests {
    private let shellLocation = URL(fileURLWithPath: "/bin/sh")

    @Test("Standard output, standard error and the exit status come back separately")
    func outputStreamsAndStatusAreSeparate() async throws {
        let commandResult = try await ProcessCommandRunner().run(
            executableLocation: shellLocation,
            arguments: ["-c", "printf out; printf err >&2; exit 3"]
        )

        #expect(commandResult == CommandResult(
            terminationStatus: 3,
            standardOutput: Data("out".utf8),
            standardError: Data("err".utf8)
        ))
    }

    @Test("A command that writes more than a pipe buffer to both streams still finishes")
    func largeOutputOnBothStreamsFinishes() async throws {
        // 256 KiB per stream, four times the 64 KiB pipe buffer.
        let commandResult = try await ProcessCommandRunner().run(
            executableLocation: shellLocation,
            arguments: ["-c", "head -c 262144 /dev/zero >&2; head -c 262144 /dev/zero"]
        )

        #expect(commandResult.standardOutput.count == 262_144)
        #expect(commandResult.standardError.count == 262_144)
    }
}
