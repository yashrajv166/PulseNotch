import SwiftUI

enum NotchTab: String, CaseIterable, Identifiable {
    case music
    case shelf
    case clipboard
    case stats
    case timer
    case calendar

    var id: String { rawValue }

    var title: String {
        switch self {
        case .music: return "Music"
        case .shelf: return "Shelf"
        case .clipboard: return "Clips"
        case .stats: return "Stats"
        case .timer: return "Timer"
        case .calendar: return "Calendar"
        }
    }

    var symbol: String {
        switch self {
        case .music: return "music.note"
        case .shelf: return "tray.and.arrow.down.fill"
        case .clipboard: return "doc.on.clipboard"
        case .stats: return "cpu"
        case .timer: return "timer"
        case .calendar: return "calendar"
        }
    }

    var accent: Color {
        switch self {
        case .music: return Color(red: 0.98, green: 0.36, blue: 0.45)
        case .shelf: return Color(red: 0.30, green: 0.65, blue: 1.00)
        case .clipboard: return Color(red: 0.72, green: 0.52, blue: 1.00)
        case .stats: return Color(red: 0.24, green: 0.86, blue: 0.58)
        case .timer: return Color(red: 1.00, green: 0.64, blue: 0.22)
        case .calendar: return Color(red: 0.32, green: 0.82, blue: 0.98)
        }
    }
}

enum NotchMetrics {
    static let expandedWidth: CGFloat = 560
    static let expandedHeight: CGFloat = 228
    static let panelWidth: CGFloat = 640
    static let panelHeight: CGFloat = 276
    static let earHorizontalPadding: CGFloat = 54
    static let collapsedHoverPadding: CGFloat = 6
    static let expandDelay: TimeInterval = 0.08
    static let collapseDelay: TimeInterval = 0.22
}
