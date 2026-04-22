import Foundation

struct DiskScanner {
    func scan() async -> ScanResult {
        async let cacheItems    = CacheScanner().scan()
        async let logItems      = LogScanner().scan()
        async let tempItems     = TempScanner().scan()
        async let trashItems    = TrashScanner().scan()
        async let devItems      = DevArtifactScanner().scan()
        async let largeItems    = LargeFileScanner().scan()

        var result = ScanResult()
        result.itemsByCategory[.cache]        = await cacheItems
        result.itemsByCategory[.logs]         = await logItems
        result.itemsByCategory[.temp]         = await tempItems
        result.itemsByCategory[.trash]        = await trashItems
        result.itemsByCategory[.devArtifacts] = await devItems
        result.itemsByCategory[.largeFiles]   = await largeItems
        return result
    }
}
