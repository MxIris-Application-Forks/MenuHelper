//
//  AgentApplicationDelegate.swift
//  MenuHelperAgent
//

import AppKit
import OSToolbox
import XPC

@Loggable(subsystem: "com.JH.MenuHelper")
final class AgentApplicationDelegate: NSObject, NSApplicationDelegate {
    private var requestListener: XPCListener?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let machServiceName = AgentService.machServiceName(in: .main) else {
            #log(.fault, "The agent's Info.plist has no \(AgentService.machServiceNameInformationPropertyListKey, privacy: .public)")
            NSApp.terminate(nil)
            return
        }
        do {
            requestListener = try AgentRequestListener.makeListener(machServiceName: machServiceName)
            #log(.default, "Listening for requests on \(machServiceName, privacy: .public)")
        } catch {
            #log(.fault, "Cannot listen on \(machServiceName, privacy: .public): \(error, privacy: .public)")
            NSApp.terminate(nil)
        }
    }
}
