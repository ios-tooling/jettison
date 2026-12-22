import Foundation

public enum CleanupCategory: String, CaseIterable, Codable, Sendable, Identifiable {
    case simulatorRuntimes
    case deviceSupport
    case derivedData
    case simulatorDevices
    case archives
    case downloads
    case largeData
    case janitor

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .simulatorRuntimes: "Simulator Runtimes"
        case .deviceSupport: "Device Support"
        case .derivedData: "Derived Data & Build Folders"
        case .simulatorDevices: "Simulator Devices"
        case .archives: "Archives"
        case .downloads: "Downloads"
        case .largeData: "Large Data"
        case .janitor: "Caches & Logs"
        }
    }

    public var symbolName: String {
        switch self {
        case .simulatorRuntimes: "iphone.gen3"
        case .deviceSupport: "cable.connector"
        case .derivedData: "hammer"
        case .simulatorDevices: "ipad.and.iphone"
        case .archives: "shippingbox"
        case .downloads: "arrow.down.circle"
        case .largeData: "externaldrive"
        case .janitor: "paintbrush"
        }
    }
}
