import Foundation

struct TempScanner {
    func scan() async -> [FileItem] {
        let fm = FileManager.default
        let paths = [
            URL(fileURLWithPath: "/tmp"),
            URL(fileURLWithPath: "/var/tmp")
        ]

        var items: [FileItem] = []
        for path in paths {
            guard let contents = try? fm.contentsOfDirectory(
                at: path,
                includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey]
            ) else { continue }
            for url in contents {
                let size = fm.sizeOfItem(at: url)
                guard size > 0 else { continue }
                items.append(FileItem(url: url, size: size, category: .temp))
            }
        }
        return items.sorted { $0.size > $1.size }
    }
}
