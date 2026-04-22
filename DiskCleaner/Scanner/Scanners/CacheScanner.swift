import Foundation

struct CacheScanner {
    func scan() async -> [FileItem] {
        let fm = FileManager.default
        let paths: [URL] = [
            fm.urls(for: .cachesDirectory, in: .userDomainMask).first,
            URL(fileURLWithPath: "/Library/Caches")
        ].compactMap { $0 }

        var items: [FileItem] = []
        for path in paths {
            guard let contents = try? fm.contentsOfDirectory(
                at: path,
                includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey]
            ) else { continue }
            for url in contents {
                let size = fm.sizeOfItem(at: url)
                guard size > 0 else { continue }
                items.append(FileItem(url: url, size: size, category: .cache))
            }
        }
        return items.sorted { $0.size > $1.size }
    }
}
