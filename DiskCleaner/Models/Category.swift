import Foundation

enum Category: String, CaseIterable, Identifiable {
    case cache = "System Cache"
    case logs = "Log Files"
    case temp = "Temp Files"
    case trash = "Trash"
    case devArtifacts = "Dev Artifacts"
    case largeFiles = "Large Files"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .cache: return "🗂️"
        case .logs: return "📋"
        case .temp: return "🧹"
        case .trash: return "🗑️"
        case .devArtifacts: return "⚙️"
        case .largeFiles: return "📦"
        }
    }

    var badge: String {
        switch self {
        case .cache: return "Cache"
        case .logs: return "Logs"
        case .temp: return "Temp"
        case .trash: return "Trash"
        case .devArtifacts: return "Dev"
        case .largeFiles: return "Large"
        }
    }
}
