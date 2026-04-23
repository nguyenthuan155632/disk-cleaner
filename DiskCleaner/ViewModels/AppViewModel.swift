import Foundation
import Observation
import SwiftUI

@Observable
final class AppViewModel {
    enum ScanState {
        case idle, scanning, scanned, deleting
    }

    var scanState: ScanState = .idle
    var scanResult = ScanResult()
    var selectedCategory: Category? = nil
    var failedDeletions: Set<UUID> = []
    var scannedCategoryCount: Int = 0
    var scanProgress: Double {
        Double(scannedCategoryCount) / Double(Category.allCases.count)
    }
    var animatedTotalSize: Int64 = 0

    private let scanner = DiskScanner()

    func scan() async {
        scanState = .scanning
        scannedCategoryCount = 0
        failedDeletions = []
        var result = ScanResult()

        for await partialResult in scanner.scanStream() {
            result = result.merged(with: partialResult)
            scannedCategoryCount += 1
            withAnimation(.spring(duration: 0.6, bounce: 0.3)) {
                animatedTotalSize = result.totalSize
            }
        }

        scanResult = result
        scanState = .scanned
    }

    func delete(items: Set<FileItem>) async {
        scanState = .deleting
        let fm = FileManager.default
        var succeeded: Set<FileItem> = []
        var failed: Set<UUID> = []

        for item in items {
            do {
                try fm.trashItem(at: item.url, resultingItemURL: nil)
                succeeded.insert(item)
            } catch {
                failed.insert(item.id)
            }
        }

        failedDeletions = failed
        scanResult.remove(items: succeeded)
        scanState = .scanned
    }
}
