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
        case .music: return Color(red: 0.99, green: 0.37, blue: 0.48)
        case .shelf: return Color(red: 0.33, green: 0.67, blue: 1.00)
        case .clipboard: return Color(red: 0.72, green: 0.54, blue: 1.00)
        case .stats: return Color(red: 0.25, green: 0.88, blue: 0.59)
        case .timer: return Color(red: 1.00, green: 0.65, blue: 0.24)
        case .calendar: return Color(red: 0.33, green: 0.83, blue: 0.99)
        }
    }

    var shortcutIndex: Int {
        switch self {
        case .music: return 1
        case .shelf: return 2
        case .clipboard: return 3
        case .stats: return 4
        case .timer: return 5
        case .calendar: return 6
        }
    }

    static func fromShortcut(_ digit: Int) -> NotchTab? {
        allCases.first { $0.shortcutIndex == digit }
    }
}

enum NotchMetrics {
    static let expandedWidth: CGFloat = 640
    static let expandedHeight: CGFloat = 276
    static let panelWidth: CGFloat = 768
    static let panelHeight: CGFloat = 348
    static let earHorizontalPadding: CGFloat = 58
    static let collapsedHoverPadding: CGFloat = 10
    static let expandDelay: TimeInterval = 0.02
    static let collapseDelay: TimeInterval = 0.18
}
