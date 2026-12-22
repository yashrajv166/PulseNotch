import SwiftUI

struct ClipboardView: View {
    @EnvironmentObject var clipboard: ClipboardService
    @State private var query: String = ""

    private var filteredEntries: [ClipboardEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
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
                    TextField("Search clipboard...", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundStyle(.white)
                        .onTapGesture {
                            NSApp.keyWindow?.makeKey()
                        }
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.white.opacity(0.4))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                )

                Button("Clear") {
                    withAnimation(.easeOut(duration: 0.16)) {
                        clipboard.clearUnpinned()
                    }
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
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
    @State private var isHovering = false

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
                    .foregroundStyle(entry.isPinned ? NotchTab.clipboard.accent : .white.opacity(isHovering ? 0.5 : 0.22))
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
            } else if isHovering {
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
                .fill(Color.white.opacity(isHovering ? 0.11 : 0.05))
        )
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .onTapGesture {
            clipboard.copy(entry)
        }
    }
}
