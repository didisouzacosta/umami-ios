import Foundation
import Testing
@testable import UmamiKit

@Suite("Device context")
struct DeviceContextProviderTests {

    // MARK: - Context

    @Test("describes the device with the words Umami uses, without its name")
    @MainActor
    func context() {
        let context = DeviceContextProvider.current(bundle: .main)

        #if os(macOS)
            #expect(context.device == "desktop")
            #expect(context.operatingSystem.hasPrefix("macOS "))
        #else
            #expect(["mobile", "tablet"].contains(context.device))
            #expect(context.operatingSystem.hasPrefix("iOS "))
            #expect(context.screen?.contains("x") == true)
        #endif

        #expect(context.language?.isEmpty == false)
        #expect(!String(describing: context).contains(ProcessInfo.processInfo.hostName))
    }
}
