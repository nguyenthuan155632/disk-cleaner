import Foundation
import Testing
@testable import DiskCleaner

@Suite("ScanResult")
struct ScanResultTests {
    @Test("merged combines items by category")
    func mergedCombinesItems() {
        let item1 = FileItem(url: URL(fileURLWithPath: "/tmp/a.log"), size: 100, category: .logs)
        let item2 = FileItem(url: URL(fileURLWithPath: "/tmp/b.log"), size: 200, category: .logs)
        let item3 = FileItem(url: URL(fileURLWithPath: "/tmp/c.log"), size: 300, category: .logs)

        var result1 = ScanResult()
        result1.itemsByCategory[.logs] = [item1]

        var result2 = ScanResult()
        result2.itemsByCategory[.logs] = [item2]
        result2.itemsByCategory[.cache] = [item3]

        let merged = result1.merged(with: result2)
        #expect(merged.items(for: .logs).count == 2)
        #expect(merged.items(for: .cache).count == 1)
        #expect(merged.totalSize == 600)
    }

    @Test("merged preserves original when other is empty")
    func mergedEmptyOther() {
        let item = FileItem(url: URL(fileURLWithPath: "/tmp/a.log"), size: 50, category: .logs)
        var original = ScanResult()
        original.itemsByCategory[.logs] = [item]

        let empty = ScanResult()
        let merged = original.merged(with: empty)
        #expect(merged.items(for: .logs).count == 1)
        #expect(merged.totalSize == 50)
    }

    @Test("totalSize computes across all categories")
    func totalSizeAcrossCategories() {
        let item1 = FileItem(url: URL(fileURLWithPath: "/tmp/a"), size: 1000, category: .cache)
        let item2 = FileItem(url: URL(fileURLWithPath: "/tmp/b"), size: 2000, category: .logs)
        var result = ScanResult()
        result.itemsByCategory[.cache] = [item1]
        result.itemsByCategory[.logs] = [item2]
        #expect(result.totalSize == 3000)
    }
}