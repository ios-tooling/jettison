import Foundation

/// A short annotation on a review item explaining why it's a deletion candidate.
public struct SuggestionChip: Hashable, Sendable, Codable {
    public enum Kind: String, CaseIterable, Codable, Sendable {
        case supersededBuild
        case stale
        case installer
        case duplicateDevice
        case neverUsed
        case orphaned
        case devCache
        case buildCacheLever
    }

    public let kind: Kind
    public let detail: String?

    public init(_ kind: Kind, detail: String? = nil) {
        self.kind = kind
        self.detail = detail
    }

    public var label: String {
        switch kind {
        case .supersededBuild: "superseded"
        case .stale: "stale"
        case .installer: "installer"
        case .duplicateDevice: "duplicate"
        case .neverUsed: "never used"
        case .orphaned: "orphaned"
        case .devCache: "dev cache"
        case .buildCacheLever: "slows next build"
        }
    }
}
