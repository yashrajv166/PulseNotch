import AppKit
import Foundation
import UniformTypeIdentifiers

struct ShelfItem: Identifiable, Codable, Equatable {
    let id: UUID
    let path: String
    let addedAt: Date

    var url: URL { URL(fileURLWithPath: path) }
    var name: String { url.lastPathComponent }
    var exists: Bool { FileManager.default.fileExists(atPath: path) }

    var sizeText: String {
        guard let values = try? url.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey]) else {
            return ""
        }
        if values.isDirectory == true { return "Folder" }
        guard let bytes = values.fileSize else { return "" }
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }

    var icon: NSImage {
        NSWorkspace.shared.icon(forFile: path)
    }
}

@MainActor
final class FileShelfService: ObservableObject {
    @Published var items: [ShelfItem] = []

    private let storeURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        let dir = appSupport.appendingPathComponent("PulseNotch", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.storeURL = dir.appendingPathComponent("shelf.json")
        load()
    }

    func addURLs(_ urls: [URL]) {
        var added = false
        for url in urls where url.isFileURL {
            let path = url.standardizedFileURL.path
            if !items.contains(where: { $0.path == path }) {
                items.insert(ShelfItem(id: UUID(), path: path, addedAt: Date()), at: 0)
                added = true
            }
        }
        if added { save() }
    }

    func handleDrop(providers: [NSItemProvider]) -> Bool {
        let matching = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !matching.isEmpty else { return false }

        for provider in matching {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { [weak self] item, _ in
                var resolvedURL: URL?
                if let data = item as? Data {
                    resolvedURL = URL(dataRepresentation: data, relativeTo: nil)
                } else if let url = item as? URL {
                    resolvedURL = url
                } else if let str = item as? String {
                    resolvedURL = URL(string: str)
                }
                guard let url = resolvedURL else { return }
                Task { @MainActor [weak self] in
                    self?.addURLs([url])
                }
            }
        }
        return true
    }

    func open(_ item: ShelfItem) {
        NSWorkspace.shared.open(item.url)
    }

    func reveal(_ item: ShelfItem) {
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }

    func share(_ item: ShelfItem, from view: NSView?) {
        guard item.exists else { return }
        if let airdrop = NSSharingService(named: .sendViaAirDrop), airdrop.canPerform(withItems: [item.url]) {
            airdrop.perform(withItems: [item.url])
            return
        }
        if let view {
            let picker = NSSharingServicePicker(items: [item.url])
            picker.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
        }
    }

    func remove(_ item: ShelfItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    func clearAll() {
        items.removeAll()
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: storeURL),
              let decoded = try? JSONDecoder().decode([ShelfItem].self, from: data) else {
            return
        }
        items = decoded.filter { $0.exists }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: storeURL, options: .atomic)
    }
}
