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

    func scanStream() -> AsyncStream<ScanResult> {
        AsyncStream { continuation in
            Task {
                let categories = Category.allCases
                for category in categories {
                    let items: [FileItem]
                    switch category {
                    case .cache:
                        items = await CacheScanner().scan()
                    case .logs:
                        items = await LogScanner().scan()
                    case .temp:
                        items = await TempScanner().scan()
                    case .trash:
                        items = await TrashScanner().scan()
                    case .devArtifacts:
                        items = await DevArtifactScanner().scan()
                    case .largeFiles:
                        items = await LargeFileScanner().scan()
                    }

                    var partialResult = ScanResult()
                    partialResult.itemsByCategory[category] = items
                    continuation.yield(partialResult)
                }
                continuation.finish()
            }
        }
    }
}
