//
//  AgentRequestListener.swift
//  MenuHelperAgent
//

import Foundation
import OSToolbox
import XPC

/// Accepts requests from the Finder extension. Each request is acknowledged as soon as it decodes
/// and then performed on the main actor, so the extension never waits for herdr or for an alert.
@Loggable(subsystem: "com.JH.MenuHelper")
nonisolated enum AgentRequestListener {
    /// Callers are not checked against a code signing requirement: a sandboxed process can reach this service
    /// only through a Mach lookup exception, and any process outside the sandbox could run herdr itself.
    static func makeListener(machServiceName: String) throws -> XPCListener {
        try XPCListener(
            service: machServiceName,
            incomingSessionHandler: { sessionRequest in acceptSession(sessionRequest) }
        )
    }

    private static func acceptSession(
        _ sessionRequest: XPCListener.IncomingSessionRequest
    ) -> XPCListener.IncomingSessionRequest.Decision {
        sessionRequest.accept { (request: AgentRequest) -> (any Encodable)? in
            #log(.info, "Received \(request.action.rawValue, privacy: .public) for \(request.fileLocations.count) items")
            Task { @MainActor in
                await AgentRequestPerformer.shared.perform(request)
            }
            return AgentRequestAcknowledgement()
        }
    }
}
