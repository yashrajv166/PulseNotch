import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ShelfView: View {
    @EnvironmentObject var shelf: FileShelfService
    @EnvironmentObject var state: NotchState

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(shelf.items.isEmpty ? "File Shelf" : "Shelf · \(shelf.items.count) \(shelf.items.count == 1 ? "item" : "items")")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))

                Spacer()

                if !shelf.items.isEmpty {
                    Button("Clear") {
                        withAnimation(.easeOut(duration: 0.2)) {
                            shelf.clearAll()
                        }
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
                    .buttonStyle(.plain)
                }
            }

            if shelf.items.isEmpty {
                dropZonePlaceholder
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(shelf.items) { item in
                            ShelfItemCard(item: item)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onDrop(of: [UTType.fileURL], isTargeted: Binding(
            get: { state.isDragTargeted },
            set: { state.setDragTargeted($0) }
        )) { providers in
            let handled = shelf.handleDrop(providers: providers)
            state.setDragTargeted(false)
            return handled
        }
    }

    private var dropZonePlaceholder: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(
                state.isDragTargeted ? NotchTab.shelf.accent : Color.white.opacity(0.16),
                style: StrokeStyle(lineWidth: 1.25, dash: [5, 4])
            )
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(state.isDragTargeted ? NotchTab.shelf.accent.opacity(0.12) : Color.white.opacity(0.03))
            )
            .overlay(
                VStack(spacing: 6) {
                    Image(systemName: "arrow.down.doc.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(state.isDragTargeted ? NotchTab.shelf.accent : .white.opacity(0.45))
                    Text("Drop files here to stash, drag out, or AirDrop")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.65))
                }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private final class ShelfCardState: ObservableObject {
    @Published var isHovering: Bool = false
    @Published var anchorView: NSView?
}

private struct ShelfItemCard: View {
    @EnvironmentObject var shelf: FileShelfService
    let item: ShelfItem

    @StateObject private var cardState = ShelfCardState()

    var body: some View {
        VStack(spacing: 6) {
            ZStack(alignment: .topTrailing) {
                Image(nsImage: item.icon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 44, height: 44)
                    .padding(.top, 4)

                if cardState.isHovering {
                    Button {
                        withAnimation(.easeOut(duration: 0.16)) {
                            shelf.remove(item)
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(.white.opacity(0.85), Color.black.opacity(0.75))
                    }
                    .buttonStyle(.plain)
                    .offset(x: 12, y: -4)
                }
            }

            Text(item.name)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.92))
                .lineLimit(1)
                .truncationMode(.middle)

            if cardState.isHovering {
                HStack(spacing: 8) {
                    Button { shelf.open(item) } label: {
                        Image(systemName: "arrow.up.forward.square")
                    }
                    .help("Open")
                    Button { shelf.reveal(item) } label: {
                        Image(systemName: "folder")
                    }
                    .help("Show in Finder")
                    Button { shelf.share(item, from: cardState.anchorView) } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .help("AirDrop / Share")
                }
                .font(.system(size: 11))
                .foregroundStyle(NotchTab.shelf.accent)
                .buttonStyle(.plain)
            } else {
                Text(item.sizeText)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.45))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(width: 108, height: 110)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(cardState.isHovering ? 0.10 : 0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(cardState.isHovering ? 0.18 : 0.06), lineWidth: 0.75)
                )
        )
        .background(NSViewAnchor(view: $cardState.anchorView))
        .onHover { cardState.isHovering = $0 }
        .onTapGesture(count: 2) { shelf.open(item) }
        .onDrag {
            NSItemProvider(object: item.url as NSURL)
        }
        .contextMenu {
            Button("Open") { shelf.open(item) }
            Button("Show in Finder") { shelf.reveal(item) }
            Button("AirDrop / Share") { shelf.share(item, from: cardState.anchorView) }
            Divider()
            Button("Remove from Shelf", role: .destructive) { shelf.remove(item) }
        }
    }
}

private struct NSViewAnchor: NSViewRepresentable {
    @Binding var view: NSView?

    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        DispatchQueue.main.async { self.view = v }
        return v
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}
