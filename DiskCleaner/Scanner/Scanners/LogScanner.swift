import Foundation

struct LogScanner {
    func scan() async -> [FileItem] {
        let fm = FileManager.default
        let paths: [URL] = [
            fm.urls(for: .libraryDirectory, in: .userDomainMask).first.map { $0.appending(path: "Logs") },
            URL(fileURLWithPath: "/var/log")
        ].compactMap { $0 }

        var items: [FileItem] = []
        for path in paths {
            guard let enumerator = fm.enumerator(
                at: path,
                includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else { continue }
            for case let url as URL in enumerator {
                guard let values = try? url.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey]),
                      values.isDirectory == false,
                      let size = values.fileSize,
                      size > 0
                else { continue }
                items.append(FileItem(url: url, size: Int64(size), category: .logs))
            }
        }
        return items.sorted { $0.size > $1.size }
    }
}
