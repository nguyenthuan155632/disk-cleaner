import Foundation

struct DevArtifactScanner {
    func scan() async -> [FileItem] {
        let fm = FileManager.default
        var items: [FileItem] = []

        // Xcode DerivedData — each subdirectory is one build target
        if let derivedData = fm.urls(for: .libraryDirectory, in: .userDomainMask).first?
            .appending(path: "Developer/Xcode/DerivedData"),
           let contents = try? fm.contentsOfDirectory(at: derivedData, includingPropertiesForKeys: [.isDirectoryKey]) {
            for url in contents {
                let size = fm.sizeOfItem(at: url)
                guard size > 0 else { continue }
                items.append(FileItem(url: url, size: size, category: .devArtifacts))
            }
        }

        // iOS Simulators — each subdirectory is one simulator device
        if let simulators = fm.urls(for: .libraryDirectory, in: .userDomainMask).first?
            .appending(path: "Developer/CoreSimulator/Devices"),
           let contents = try? fm.contentsOfDirectory(at: simulators, includingPropertiesForKeys: [.isDirectoryKey]) {
            for url in contents {
                let size = fm.sizeOfItem(at: url)
                guard size > 0 else { continue }
                items.append(FileItem(url: url, size: size, category: .devArtifacts))
            }
        }

        // node_modules and .gradle — search home directory, depth-limited to avoid full scan
        let home = fm.homeDirectoryForCurrentUser
        let nodeAndGradleItems = await Task.detached(priority: .utility) {
            self.findNamedDirectories(named: ["node_modules", ".gradle"], under: home, maxDepth: 6, fm: fm)
        }.value
        items += nodeAndGradleItems

        return items.sorted { $0.size > $1.size }
    }

    private func findNamedDirectories(named targets: [String], under root: URL, maxDepth: Int, fm: FileManager) -> [FileItem] {
        var results: [FileItem] = []
        guard maxDepth > 0,
              let contents = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey])
        else { return [] }

        for url in contents {
            guard (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { continue }
            if targets.contains(url.lastPathComponent) {
                let size = fm.sizeOfItem(at: url)
                if size > 0 {
                    results.append(FileItem(url: url, size: size, category: .devArtifacts))
                }
            } else {
                results += findNamedDirectories(named: targets, under: url, maxDepth: maxDepth - 1, fm: fm)
            }
        }
        return results
    }
}
