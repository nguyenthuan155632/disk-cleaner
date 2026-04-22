import Foundation

struct LargeFileScanner {
    static let minimumSize: Int64 = 100 * 1024 * 1024 // 100 MB

    func scan() async -> [FileItem] {
        let fm = FileManager.default
        guard let home = fm.urls(for: .userDirectory, in: .userDomainMask).first else { return [] }

        var items: [FileItem] = []
        let resourceKeys: Set<URLResourceKey> = [.fileSizeKey, .isDirectoryKey, .isSymbolicLinkKey, .isRegularFileKey]
        guard let enumerator = fm.enumerator(
            at: home,
            includingPropertiesForKeys: Array(resourceKeys),
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return [] }

        for case let url as URL in enumerator {
            guard let values = try? url.resourceValues(forKeys: resourceKeys),
                  values.isRegularFile == true,
                  values.isSymbolicLink == false,
                  let size = values.fileSize,
                  Int64(size) >= Self.minimumSize
            else { continue }
            items.append(FileItem(url: url, size: Int64(size), category: .largeFiles))
        }
        return items.sorted { $0.size > $1.size }
    }
}
