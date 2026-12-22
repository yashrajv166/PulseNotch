import AppKit
import Foundation

struct ClipboardEntry: Identifiable, Equatable {
    let id: UUID
    let text: String
    let copiedAt: Date
    var isPinned: Bool = false

    var preview: String {
        text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: "")
    }

    var relativeTime: String {
        let seconds = Int(Date().timeIntervalSince(copiedAt))
        if seconds < 10 { return "now" }
        if seconds < 60 { return "\(seconds)s" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes)m" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours)h" }
        return "\(hours / 24)d"
    }
}

@MainActor
final class ClipboardService: ObservableObject {
    @Published var entries: [ClipboardEntry] = []
    @Published var lastCopiedID: UUID?

    private let maxItems = 30
    private var lastChangeCount: Int
    private var ignoreNextChange: Bool = false
    private var timer: Timer?

    init() {
        self.lastChangeCount = NSPasteboard.general.changeCount
        captureCurrentIfText()
        timer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.checkPasteboard()
            }
        }
    }

    deinit {
        timer?.invalidate()
    }

    func copy(_ entry: ClipboardEntry) {
        ignoreNextChange = true
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(entry.text, forType: .string)
        lastChangeCount = NSPasteboard.general.changeCount
        lastCopiedID = entry.id

        // Move unpinned item to top
        if let idx = entries.firstIndex(where: { $0.id == entry.id }) {
            let item = entries.remove(at: idx)
            entries.insert(ClipboardEntry(id: item.id, text: item.text, copiedAt: Date(), isPinned: item.isPinned), at: 0)
            sortEntries()
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            if self?.lastCopiedID == entry.id {
                self?.lastCopiedID = nil
            }
        }
    }

    func togglePin(_ entry: ClipboardEntry) {
        guard let idx = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[idx].isPinned.toggle()
        sortEntries()
    }

    func delete(_ entry: ClipboardEntry) {
        entries.removeAll { $0.id == entry.id }
    }

    func clearUnpinned() {
        entries.removeAll { !$0.isPinned }
    }

    private func checkPasteboard() {
        let current = NSPasteboard.general.changeCount
        guard current != lastChangeCount else { return }
        lastChangeCount = current
        if ignoreNextChange {
            ignoreNextChange = false
            return
        }
        captureCurrentIfText()
    }

    private func captureCurrentIfText() {
        guard let raw = NSPasteboard.general.string(forType: .string) else { return }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if let existingIdx = entries.firstIndex(where: { $0.text == raw }) {
            let existing = entries.remove(at: existingIdx)
            entries.insert(
                ClipboardEntry(id: existing.id, text: raw, copiedAt: Date(), isPinned: existing.isPinned),
                at: 0
            )
        } else {
            entries.insert(ClipboardEntry(id: UUID(), text: raw, copiedAt: Date()), at: 0)
        }
        sortEntries()
        trimOverflow()
    }

    private func sortEntries() {
        entries.sort { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned && !rhs.isPinned }
            return lhs.copiedAt > rhs.copiedAt
        }
    }

    private func trimOverflow() {
        while entries.count > maxItems {
            if let lastUnpinned = entries.lastIndex(where: { !$0.isPinned }) {
                entries.remove(at: lastUnpinned)
            } else {
                break
            }
        }
    }
}
