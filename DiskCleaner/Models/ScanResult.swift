import Foundation

struct ScanResult {
    var itemsByCategory: [Category: [FileItem]] = [:]

    var totalSize: Int64 {
        itemsByCategory.values.flatMap { $0 }.reduce(0) { $0 + $1.size }
    }

    func items(for category: Category) -> [FileItem] {
        itemsByCategory[category] ?? []
    }

    func totalSize(for category: Category) -> Int64 {
        items(for: category).reduce(0) { $0 + $1.size }
    }

    func itemCount(for category: Category) -> Int {
        items(for: category).count
    }

    mutating func remove(items: Set<FileItem>) {
        for category in Category.allCases {
            itemsByCategory[category]?.removeAll { items.contains($0) }
        }
    }

    func merged(with other: ScanResult) -> ScanResult {
        var merged = self
        for (category, items) in other.itemsByCategory {
            merged.itemsByCategory[category] = (merged.itemsByCategory[category] ?? []) + items
        }
        return merged
    }
}
