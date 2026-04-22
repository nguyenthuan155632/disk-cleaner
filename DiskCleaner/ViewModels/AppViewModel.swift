import Foundation
import Observation

@Observable
final class AppViewModel {
    enum ScanState {
        case idle, scanning, scanned, deleting
    }

    var scanState: ScanState = .idle
    var scanResult = ScanResult()
    var selectedCategory: Category? = nil
    var failedDeletions: Set<UUID> = []

    private let scanner = DiskScanner()

    func scan() async {
        scanState = .scanning
        failedDeletions = []
        scanResult = await scanner.scan()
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
