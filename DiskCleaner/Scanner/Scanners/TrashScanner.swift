import Foundation

struct TrashScanner {
    func scan() async -> [FileItem] {
        let fm = FileManager.default
        guard let home = fm.urls(for: .userDirectory, in: .userDomainMask).first else { return [] }
        let trash = home.appending(path: ".Trash")

        guard let contents = try? fm.contentsOfDirectory(
            at: trash,
            includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey]
        ) else { return [] }

        return contents.compactMap { url -> FileItem? in
            let size = fm.sizeOfItem(at: url)
            guard size > 0 else { return nil }
            return FileItem(url: url, size: size, category: .trash)
        }.sorted { $0.size > $1.size }
    }
}
