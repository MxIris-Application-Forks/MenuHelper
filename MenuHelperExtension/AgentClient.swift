//
//  AgentClient.swift
//  MenuHelperExtension
//

import Foundation
import OSToolbox
import XPC

/// Hands a menu click to MenuHelperAgent. The extension only delivers requests;
/// the agent performs the action and owns everything the user sees.
@Loggable(subsystem: "com.JH.MenuHelper")
nonisolated enum AgentClient {
    static func send(_ request: AgentRequest) {
        guard let machServiceName = AgentService.machServiceName(in: .main) else {
            #log(.fault, "The extension's Info.plist has no \(AgentService.machServiceNameInformationPropertyListKey, privacy: .public)")
            return
        }
        do {
            // A new session per request: a session opened before the agent was registered stays invalid
            // for good, and the extension process lives as long as Finder.
            let session = try XPCSession(
                machService: machServiceName,
                targetQueue: nil,
                options: .none,
                cancellationHandler: nil
            )
            // The reply handler keeps the session alive until the agent acknowledges the request.
            try session.send(request) { (result: Result<AgentRequestAcknowledgement, any Error>) in
                switch result {
                case .success:
                    #log(.info, "MenuHelperAgent accepted \(request.action.rawValue, privacy: .public)")
                case let .failure(error):
                    #log(.error, "MenuHelperAgent did not accept \(request.action.rawValue, privacy: .public): \(error, privacy: .public)")
                }
                session.cancel(reason: "Request delivered")
            }
        } catch {
            #log(.error, "Cannot reach MenuHelperAgent at \(machServiceName, privacy: .public): \(error, privacy: .public)")
        }
    }
}
