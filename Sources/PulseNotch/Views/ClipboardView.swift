import SwiftUI

private final class ClipboardViewState: ObservableObject {
    @Published var query: String = ""
}

private final class ClipboardRowState: ObservableObject {
    @Published var isHovering: Bool = false
}

struct ClipboardView: View {
    @EnvironmentObject var clipboard: ClipboardService
    @StateObject private var viewState = ClipboardViewState()

    private var filteredEntries: [ClipboardEntry] {
        let trimmed = viewState.query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return clipboard.entries }
        return clipboard.entries.filter { $0.text.localizedCaseInsensitiveContains(trimmed) }
    }

    var body: some View {
        VStack(spacing: 8) {
            // Search & clear row
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.45))
                    TextField("Search clipboard...", text: $viewState.query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.white)
                    if !viewState.query.isEmpty {
                        Button { viewState.query = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.white.opacity(0.45))
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.white.opacity(0.09), lineWidth: 0.75)
                        )
                )

                Button("Clear") {
                    withAnimation(.easeOut(duration: 0.16)) {
                        clipboard.clearUnpinned()
                    }
                }
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color.white.opacity(0.06)))
                .contentShape(Capsule())
                .buttonStyle(.plain)
                .help("Clear unpinned items")
            }

            if filteredEntries.isEmpty {
                Spacer()
                Text(clipboard.entries.isEmpty ? "Copy any text to start building history." : "No matching clips.")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.48))
                Spacer()
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 5) {
                        ForEach(filteredEntries) { entry in
                            ClipboardRow(entry: entry)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

private struct ClipboardRow: View {
    @EnvironmentObject var clipboard: ClipboardService
    let entry: ClipboardEntry
    @StateObject private var rowState = ClipboardRowState()

    private var justCopied: Bool {
        clipboard.lastCopiedID == entry.id
    }

    var body: some View {
        HStack(spacing: 8) {
            Button {
                clipboard.togglePin(entry)
            } label: {
                Image(systemName: entry.isPinned ? "pin.fill" : "pin")
                    .font(.system(size: 10))
                    .foregroundStyle(entry.isPinned ? NotchTab.clipboard.accent : .white.opacity(rowState.isHovering ? 0.5 : 0.22))
                    .frame(width: 16)
            }
            .buttonStyle(.plain)

            Text(entry.preview)
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 8)

            if justCopied {
                Label("Copied", systemImage: "checkmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(NotchTab.stats.accent)
            } else if rowState.isHovering {
                Button {
                    withAnimation(.easeOut(duration: 0.14)) {
                        clipboard.delete(entry)
                    }
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .buttonStyle(.plain)
            } else {
                Text(entry.relativeTime)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.4))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white.opacity(rowState.isHovering ? 0.11 : 0.05))
        )
        .contentShape(Rectangle())
        .onHover { rowState.isHovering = $0 }
        .onTapGesture {
            clipboard.copy(entry)
        }
    }
}
