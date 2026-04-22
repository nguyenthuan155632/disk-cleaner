# DiskCleaner Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a macOS 14 SwiftUI app that scans for junk files across 6 categories, displays them in a CleanMyMac-style dark dashboard, and lets the user review and clean them.

**Architecture:** Single SwiftUI app target (no sandbox, no XPC). `AppViewModel` (@Observable) owns all state. `DiskScanner` fans out to 6 category scanners concurrently via `async let`. Views are purely reactive — all sort/filter logic is client-side.

**Tech Stack:** Swift 5.9, SwiftUI (macOS 14), Observation framework, FileManager, xcodegen for project generation.

---

## File Map

| File | Responsibility |
|---|---|
| `project.yml` | xcodegen spec — generates `DiskCleaner.xcodeproj` |
| `DiskCleaner/Info.plist` | App metadata |
| `DiskCleaner/DiskCleaner.entitlements` | Disables sandbox for full filesystem access |
| `DiskCleaner/App/DiskCleanerApp.swift` | `@main`, injects `AppViewModel` into environment |
| `DiskCleaner/Models/Category.swift` | `Category` enum with icon, badge, display name |
| `DiskCleaner/Models/FileItem.swift` | `FileItem` struct (url, size, category) |
| `DiskCleaner/Models/ScanResult.swift` | Holds `[Category: [FileItem]]`, computes totals, removes items |
| `DiskCleaner/Models/Theme.swift` | Color palette constants + `Color(hex:)` extension |
| `DiskCleaner/Models/Formatters.swift` | `Int64.formattedSize` helper |
| `DiskCleaner/Models/FileManagerExtensions.swift` | `sizeOfItem(at:)` and `directorySize(at:)` |
| `DiskCleaner/Scanner/DiskScanner.swift` | Coordinates all 6 scanners via `async let` |
| `DiskCleaner/Scanner/Scanners/CacheScanner.swift` | Scans `~/Library/Caches`, `/Library/Caches` |
| `DiskCleaner/Scanner/Scanners/LogScanner.swift` | Scans `~/Library/Logs`, `/var/log` |
| `DiskCleaner/Scanner/Scanners/TempScanner.swift` | Scans `/tmp`, `/var/tmp` |
| `DiskCleaner/Scanner/Scanners/TrashScanner.swift` | Scans `~/.Trash` |
| `DiskCleaner/Scanner/Scanners/DevArtifactScanner.swift` | Scans DerivedData, simulators, node_modules, .gradle |
| `DiskCleaner/Scanner/Scanners/LargeFileScanner.swift` | Recursive walk of `~/`, files ≥ 100 MB |
| `DiskCleaner/ViewModels/AppViewModel.swift` | `@Observable` VM — state machine, `scan()`, `delete()` |
| `DiskCleaner/Views/DashboardView.swift` | 3-column grid of category cards + top banner |
| `DiskCleaner/Views/CategoryCardView.swift` | Individual summary card |
| `DiskCleaner/Views/FileListView.swift` | Drill-down file list with checkboxes |
| `DiskCleaner/Views/FilterSortBar.swift` | Sort picker + file type filter chips |

---

## Task 1: Project Setup

**Files:**
- Create: `project.yml`
- Create: `DiskCleaner/Info.plist`
- Create: `DiskCleaner/DiskCleaner.entitlements`
- Create: all source directories

- [ ] **Step 1: Install xcodegen if needed**

```bash
which xcodegen || brew install xcodegen
```

- [ ] **Step 2: Create directory structure**

```bash
mkdir -p DiskCleaner/App
mkdir -p DiskCleaner/Models
mkdir -p DiskCleaner/Scanner/Scanners
mkdir -p DiskCleaner/ViewModels
mkdir -p DiskCleaner/Views
```

- [ ] **Step 3: Write `project.yml`**

```yaml
name: DiskCleaner
options:
  deploymentTarget:
    macOS: "14.0"
  createIntermediateGroups: true
  generateEmptyDirectories: true

settings:
  base:
    SWIFT_VERSION: "5.9"

targets:
  DiskCleaner:
    type: application
    platform: macOS
    sources:
      - path: DiskCleaner
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.diskcleanerapp
        INFOPLIST_FILE: DiskCleaner/Info.plist
        CODE_SIGN_ENTITLEMENTS: DiskCleaner/DiskCleaner.entitlements
        PRODUCT_NAME: DiskCleaner
        ENABLE_HARDENED_RUNTIME: YES
```

- [ ] **Step 4: Write `DiskCleaner/Info.plist`**

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>DiskCleaner</string>
    <key>CFBundleDisplayName</key>
    <string>DiskCleaner</string>
    <key>CFBundleIdentifier</key>
    <string>com.diskcleanerapp</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
```

- [ ] **Step 5: Write `DiskCleaner/DiskCleaner.entitlements`**

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.app-sandbox</key>
    <false/>
</dict>
</plist>
```

- [ ] **Step 6: Generate Xcode project**

```bash
xcodegen generate
```

Expected output: `✅ Generated: DiskCleaner.xcodeproj`

- [ ] **Step 7: Commit**

```bash
git init
git add project.yml DiskCleaner/Info.plist DiskCleaner/DiskCleaner.entitlements
git commit -m "chore: project setup with xcodegen"
```

---

## Task 2: Core Models + Theme

**Files:**
- Create: `DiskCleaner/Models/Category.swift`
- Create: `DiskCleaner/Models/FileItem.swift`
- Create: `DiskCleaner/Models/ScanResult.swift`
- Create: `DiskCleaner/Models/Theme.swift`
- Create: `DiskCleaner/Models/Formatters.swift`
- Create: `DiskCleaner/Models/FileManagerExtensions.swift`

- [ ] **Step 1: Write `Category.swift`**

```swift
import Foundation

enum Category: String, CaseIterable, Identifiable {
    case cache = "System Cache"
    case logs = "Log Files"
    case temp = "Temp Files"
    case trash = "Trash"
    case devArtifacts = "Dev Artifacts"
    case largeFiles = "Large Files"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .cache: return "🗂️"
        case .logs: return "📋"
        case .temp: return "🧹"
        case .trash: return "🗑️"
        case .devArtifacts: return "⚙️"
        case .largeFiles: return "📦"
        }
    }

    var badge: String {
        switch self {
        case .cache: return "Cache"
        case .logs: return "Logs"
        case .temp: return "Temp"
        case .trash: return "Trash"
        case .devArtifacts: return "Dev"
        case .largeFiles: return "Large"
        }
    }
}
```

- [ ] **Step 2: Write `FileItem.swift`**

```swift
import Foundation

struct FileItem: Identifiable, Hashable {
    let id: UUID
    let url: URL
    let size: Int64
    let category: Category

    var name: String { url.lastPathComponent }
    var path: String { url.path(percentEncoded: false) }
    var fileExtension: String { url.pathExtension }

    init(url: URL, size: Int64, category: Category) {
        self.id = UUID()
        self.url = url
        self.size = size
        self.category = category
    }
}
```

- [ ] **Step 3: Write `ScanResult.swift`**

```swift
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
}
```

- [ ] **Step 4: Write `Theme.swift`**

```swift
import SwiftUI

enum Theme {
    static let background     = Color(hex: "0F1117")
    static let cardSurface    = Color(hex: "1C1E2A")
    static let cardBorder     = Color(hex: "2A2D3E")
    static let sizeAccent     = Color(hex: "F59E0B")
    static let actionBlue     = Color(hex: "3B82F6")
    static let actionBlueDark = Color(hex: "2563EB")
    static let secondaryText  = Color(hex: "6B7280")
    static let tertiaryText   = Color(hex: "9CA3AF")
    static let badgeBlue      = Color(hex: "60A5FA")
    static let badgeBlueBg    = Color(hex: "1A2744")
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8) & 0xFF) / 255
        let b = Double(int & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}
```

- [ ] **Step 5: Write `Formatters.swift`**

```swift
import Foundation

extension Int64 {
    var formattedSize: String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB]
        return formatter.string(fromByteCount: self)
    }
}
```

- [ ] **Step 6: Write `FileManagerExtensions.swift`**

```swift
import Foundation

extension FileManager {
    func sizeOfItem(at url: URL) -> Int64 {
        guard let values = try? url.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey]) else { return 0 }
        if values.isDirectory == true {
            return directorySize(at: url)
        }
        return Int64(values.fileSize ?? 0)
    }

    func directorySize(at url: URL) -> Int64 {
        guard let enumerator = enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return 0 }
        return enumerator
            .compactMap { $0 as? URL }
            .compactMap { try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize }
            .reduce(0) { $0 + Int64($1) }
    }
}
```

- [ ] **Step 7: Regenerate project and verify it compiles**

```bash
xcodegen generate
xcodebuild -scheme DiskCleaner -destination 'platform=macOS' build 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 8: Commit**

```bash
git add DiskCleaner/Models/
git commit -m "feat: core models and theme"
```

---

## Task 3: Cache, Log, Temp, and Trash Scanners

**Files:**
- Create: `DiskCleaner/Scanner/Scanners/CacheScanner.swift`
- Create: `DiskCleaner/Scanner/Scanners/LogScanner.swift`
- Create: `DiskCleaner/Scanner/Scanners/TempScanner.swift`
- Create: `DiskCleaner/Scanner/Scanners/TrashScanner.swift`

- [ ] **Step 1: Write `CacheScanner.swift`**

```swift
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
```

- [ ] **Step 2: Write `LogScanner.swift`**

```swift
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
```

- [ ] **Step 3: Write `TempScanner.swift`**

```swift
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
```

- [ ] **Step 4: Write `TrashScanner.swift`**

```swift
import Foundation

struct TrashScanner {
    func scan() async -> [FileItem] {
        let fm = FileManager.default
        guard let home = fm.urls(for: .userDirectory, in: .userDomainMask).first else { return [] }
        let trash = home.appending(path: ".Trash")

        guard let contents = try? fm.contentsOfDirectory(
            at: trash,
            includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey]
        ) else { return [] }

        return contents.compactMap { url -> FileItem? in
            let size = fm.sizeOfItem(at: url)
            guard size > 0 else { return nil }
            return FileItem(url: url, size: size, category: .trash)
        }.sorted { $0.size > $1.size }
    }
}
```

- [ ] **Step 5: Build to verify**

```bash
xcodebuild -scheme DiskCleaner -destination 'platform=macOS' build 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 6: Commit**

```bash
git add DiskCleaner/Scanner/Scanners/
git commit -m "feat: cache, log, temp, trash scanners"
```

---

## Task 4: DevArtifact and LargeFile Scanners

**Files:**
- Create: `DiskCleaner/Scanner/Scanners/DevArtifactScanner.swift`
- Create: `DiskCleaner/Scanner/Scanners/LargeFileScanner.swift`

- [ ] **Step 1: Write `DevArtifactScanner.swift`**

```swift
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
        let home = fm.urls(for: .userDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSHomeDirectory())
        items += findNamedDirectories(named: ["node_modules", ".gradle"], under: home, maxDepth: 6, fm: fm)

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
```

- [ ] **Step 2: Write `LargeFileScanner.swift`**

```swift
import Foundation

struct LargeFileScanner {
    static let minimumSize: Int64 = 100 * 1024 * 1024 // 100 MB

    func scan() async -> [FileItem] {
        let fm = FileManager.default
        guard let home = fm.urls(for: .userDirectory, in: .userDomainMask).first else { return [] }

        var items: [FileItem] = []
        let resourceKeys: Set<URLResourceKey> = [.fileSizeKey, .isDirectoryKey, .isSymbolicLinkKey, .isRegularFileKey]
        guard let enumerator = fm.enumerator(
            at: home,
            includingPropertiesForKeys: Array(resourceKeys),
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return [] }

        for case let url as URL in enumerator {
            guard let values = try? url.resourceValues(forKeys: resourceKeys),
                  values.isRegularFile == true,
                  values.isSymbolicLink == false,
                  let size = values.fileSize,
                  Int64(size) >= Self.minimumSize
            else { continue }
            items.append(FileItem(url: url, size: Int64(size), category: .largeFiles))
        }
        return items.sorted { $0.size > $1.size }
    }
}
```

- [ ] **Step 3: Build to verify**

```bash
xcodebuild -scheme DiskCleaner -destination 'platform=macOS' build 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 4: Commit**

```bash
git add DiskCleaner/Scanner/Scanners/DevArtifactScanner.swift DiskCleaner/Scanner/Scanners/LargeFileScanner.swift
git commit -m "feat: dev artifact and large file scanners"
```

---

## Task 5: DiskScanner Coordinator

**Files:**
- Create: `DiskCleaner/Scanner/DiskScanner.swift`

- [ ] **Step 1: Write `DiskScanner.swift`**

```swift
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
```

- [ ] **Step 2: Build to verify**

```bash
xcodebuild -scheme DiskCleaner -destination 'platform=macOS' build 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
git add DiskCleaner/Scanner/DiskScanner.swift
git commit -m "feat: disk scanner coordinator"
```

---

## Task 6: AppViewModel

**Files:**
- Create: `DiskCleaner/ViewModels/AppViewModel.swift`

- [ ] **Step 1: Write `AppViewModel.swift`**

```swift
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
```

- [ ] **Step 2: Build to verify**

```bash
xcodebuild -scheme DiskCleaner -destination 'platform=macOS' build 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
git add DiskCleaner/ViewModels/AppViewModel.swift
git commit -m "feat: app view model with scan and delete"
```

---

## Task 7: CategoryCardView

**Files:**
- Create: `DiskCleaner/Views/CategoryCardView.swift`

- [ ] **Step 1: Write `CategoryCardView.swift`**

```swift
import SwiftUI

struct CategoryCardView: View {
    let category: Category
    let totalSize: Int64
    let itemCount: Int
    let isScanning: Bool
    let onTap: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    Text(category.icon)
                        .font(.title2)
                    Spacer()
                    Text(category.badge)
                        .font(.system(size: 10, weight: .medium))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Theme.badgeBlueBg)
                        .foregroundStyle(Theme.badgeBlue)
                        .clipShape(Capsule())
                }

                Text(category.rawValue)
                    .font(.caption)
                    .foregroundStyle(Theme.tertiaryText)

                if isScanning {
                    ProgressView()
                        .scaleEffect(0.7)
                        .frame(height: 28)
                } else if totalSize == 0 {
                    Text("Nothing to clean")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .frame(height: 28)
                } else {
                    Text(totalSize.formattedSize)
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundStyle(Theme.sizeAccent)

                    Text("\(itemCount) items")
                        .font(.caption2)
                        .foregroundStyle(Theme.secondaryText)
                }

                Spacer(minLength: 0)

                if !isScanning && totalSize > 0 {
                    Text("View files →")
                        .font(.caption2)
                        .foregroundStyle(Theme.actionBlue)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
            .background(Theme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isHovered ? Theme.actionBlue : Theme.cardBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(isScanning || totalSize == 0)
        .onHover { isHovered = $0 }
    }
}
```

- [ ] **Step 2: Build to verify**

```bash
xcodebuild -scheme DiskCleaner -destination 'platform=macOS' build 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
git add DiskCleaner/Views/CategoryCardView.swift
git commit -m "feat: category card view"
```

---

## Task 8: FilterSortBar

**Files:**
- Create: `DiskCleaner/Views/FilterSortBar.swift`

- [ ] **Step 1: Write `FilterSortBar.swift`**

```swift
import SwiftUI

enum SortOrder: String, CaseIterable {
    case size = "Size"
    case name = "Name"
    case path = "Path"
}

struct FilterSortBar: View {
    @Binding var sortOrder: SortOrder
    @Binding var selectedFileType: String?
    let fileTypes: [String]

    var body: some View {
        HStack(spacing: 12) {
            Picker("Sort by", selection: $sortOrder) {
                ForEach(SortOrder.allCases, id: \.self) { order in
                    Text(order.rawValue).tag(order)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 200)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    FilterChip(label: "All", isSelected: selectedFileType == nil) {
                        selectedFileType = nil
                    }
                    ForEach(fileTypes, id: \.self) { ext in
                        FilterChip(label: ext.isEmpty ? "no ext" : ".\(ext)", isSelected: selectedFileType == ext) {
                            selectedFileType = selectedFileType == ext ? nil : ext
                        }
                    }
                }
                .padding(.horizontal, 2)
            }

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Theme.cardSurface)
    }
}

private struct FilterChip: View {
    let label: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 11))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isSelected ? Theme.actionBlue : Theme.background)
                .foregroundStyle(isSelected ? Color.white : Theme.tertiaryText)
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(
                        isSelected ? Theme.actionBlue : Theme.cardBorder,
                        lineWidth: 1
                    )
                )
        }
        .buttonStyle(.plain)
    }
}
```

- [ ] **Step 2: Build to verify**

```bash
xcodebuild -scheme DiskCleaner -destination 'platform=macOS' build 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
git add DiskCleaner/Views/FilterSortBar.swift
git commit -m "feat: filter sort bar"
```

---

## Task 9: FileListView

**Files:**
- Create: `DiskCleaner/Views/FileListView.swift`

- [ ] **Step 1: Write `FileListView.swift`**

```swift
import SwiftUI

struct FileListView: View {
    let category: Category
    @Environment(AppViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss

    @State private var sortOrder: SortOrder = .size
    @State private var selectedFileType: String? = nil
    @State private var selectedItems: Set<FileItem> = []
    @State private var showDeleteConfirmation = false
    @State private var showSuccessToast = false
    @State private var lastDeletedCount = 0

    private var allItems: [FileItem] {
        viewModel.scanResult.items(for: category)
    }

    private var filteredItems: [FileItem] {
        let base = selectedFileType == nil ? allItems : allItems.filter { $0.fileExtension == selectedFileType }
        return base.sorted {
            switch sortOrder {
            case .size: return $0.size > $1.size
            case .name: return $0.name < $1.name
            case .path: return $0.path < $1.path
            }
        }
    }

    private var fileTypes: [String] {
        Array(Set(allItems.map { $0.fileExtension })).sorted()
    }

    var body: some View {
        VStack(spacing: 0) {
            // Toolbar
            HStack {
                Button(action: { dismiss() }) {
                    Image(systemName: "chevron.left")
                    Text("Back")
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.actionBlue)

                Spacer()

                Text(category.rawValue)
                    .font(.headline)
                    .foregroundStyle(.white)

                Spacer()

                Button("Select All") {
                    if selectedItems.count == filteredItems.count {
                        selectedItems = []
                    } else {
                        selectedItems = Set(filteredItems)
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.actionBlue)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Theme.cardSurface)

            Divider().background(Theme.cardBorder)

            FilterSortBar(
                sortOrder: $sortOrder,
                selectedFileType: $selectedFileType,
                fileTypes: fileTypes
            )

            Divider().background(Theme.cardBorder)

            // File list
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(filteredItems) { item in
                        FileRowView(
                            item: item,
                            isSelected: selectedItems.contains(item),
                            hasFailed: viewModel.failedDeletions.contains(item.id)
                        ) {
                            if selectedItems.contains(item) {
                                selectedItems.remove(item)
                            } else {
                                selectedItems.insert(item)
                            }
                        }
                        Divider()
                            .background(Theme.cardBorder)
                            .padding(.leading, 48)
                    }
                }
            }

            // Bottom bar
            if !selectedItems.isEmpty {
                Divider().background(Theme.cardBorder)
                HStack {
                    Text("\(selectedItems.count) item\(selectedItems.count == 1 ? "" : "s") selected")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                    Spacer()
                    Button("Clean Selected") {
                        showDeleteConfirmation = true
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.actionBlueDark)
                    .disabled(viewModel.scanState == .deleting)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Theme.cardSurface)
            }
        }
        .background(Theme.background)
        .alert("Move to Trash?", isPresented: $showDeleteConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Move to Trash", role: .destructive) {
                let toDelete = selectedItems
                lastDeletedCount = toDelete.count
                selectedItems = []
                Task {
                    await viewModel.delete(items: toDelete)
                    showSuccessToast = true
                    try? await Task.sleep(for: .seconds(2))
                    showSuccessToast = false
                }
            }
        } message: {
            Text("This will move \(selectedItems.count) item\(selectedItems.count == 1 ? "" : "s") to the Trash.")
        }
        .overlay(alignment: .bottom) {
            if showSuccessToast {
                Text("✓ \(lastDeletedCount) item\(lastDeletedCount == 1 ? "" : "s") moved to Trash")
                    .font(.caption)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.green.opacity(0.9))
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                    .padding(.bottom, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: showSuccessToast)
    }
}

private struct FileRowView: View {
    let item: FileItem
    let isSelected: Bool
    let hasFailed: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Theme.actionBlue : Theme.secondaryText)
                    .font(.system(size: 18))

                Image(systemName: item.fileExtension.isEmpty ? "folder" : "doc")
                    .foregroundStyle(Theme.secondaryText)
                    .font(.system(size: 14))

                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(item.name)
                            .font(.system(size: 13))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if hasFailed {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                                .font(.caption)
                        }
                    }
                    Text(item.path)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                }

                Spacer()

                Text(item.size.formattedSize)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.sizeAccent)
                    .monospacedDigit()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(isSelected ? Theme.actionBlue.opacity(0.08) : Color.clear)
    }
}
```

- [ ] **Step 2: Build to verify**

```bash
xcodebuild -scheme DiskCleaner -destination 'platform=macOS' build 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
git add DiskCleaner/Views/FileListView.swift
git commit -m "feat: file list drill-down view"
```

---

## Task 10: DashboardView + App Entry

**Files:**
- Create: `DiskCleaner/Views/DashboardView.swift`
- Create: `DiskCleaner/App/DiskCleanerApp.swift`

- [ ] **Step 1: Write `DashboardView.swift`**

```swift
import SwiftUI

struct DashboardView: View {
    @Environment(AppViewModel.self) private var viewModel

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        @Bindable var vm = viewModel

        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                // Top banner
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Junk Files Found")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.secondaryText)
                            .textCase(.uppercase)
                            .tracking(0.8)

                        if viewModel.scanState == .scanning {
                            ProgressView()
                                .scaleEffect(0.8)
                                .frame(height: 36)
                        } else if viewModel.scanState == .idle {
                            Text("—")
                                .font(.system(size: 32, weight: .bold))
                                .foregroundStyle(Theme.secondaryText)
                        } else {
                            Text(viewModel.scanResult.totalSize.formattedSize)
                                .font(.system(size: 32, weight: .bold))
                                .foregroundStyle(Theme.sizeAccent)
                        }
                    }

                    Spacer()

                    HStack(spacing: 10) {
                        Button("Scan") {
                            Task { await viewModel.scan() }
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.scanState == .scanning)
                        .tint(Theme.actionBlue)

                        if viewModel.scanState == .scanned || viewModel.scanState == .deleting {
                            Button("Clean All") {
                                Task {
                                    let all = Set(Category.allCases.flatMap { viewModel.scanResult.items(for: $0) })
                                    await viewModel.delete(items: all)
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Theme.actionBlueDark)
                            .disabled(viewModel.scanState == .deleting || viewModel.scanResult.totalSize == 0)
                        }
                    }
                }
                .padding(20)
                .background(Theme.cardSurface)

                Divider().background(Theme.cardBorder)

                // Category grid
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(Category.allCases) { category in
                            CategoryCardView(
                                category: category,
                                totalSize: viewModel.scanResult.totalSize(for: category),
                                itemCount: viewModel.scanResult.itemCount(for: category),
                                isScanning: viewModel.scanState == .scanning
                            ) {
                                viewModel.selectedCategory = category
                            }
                        }
                    }
                    .padding(20)
                }
            }
        }
        .sheet(item: $vm.selectedCategory) { category in
            FileListView(category: category)
                .environment(viewModel)
                .frame(minWidth: 700, minHeight: 500)
        }
        .preferredColorScheme(.dark)
    }
}
```

- [ ] **Step 2: Write `DiskCleanerApp.swift`**

```swift
import SwiftUI

@main
struct DiskCleanerApp: App {
    @State private var viewModel = AppViewModel()

    var body: some Scene {
        WindowGroup {
            DashboardView()
                .environment(viewModel)
        }
        .defaultSize(width: 960, height: 640)
        .windowResizability(.contentMinSize)
    }
}
```

- [ ] **Step 3: Build to verify**

```bash
xcodebuild -scheme DiskCleaner -destination 'platform=macOS' build 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 4: Regenerate project (picks up new files) and do a full build**

```bash
xcodegen generate
xcodebuild -scheme DiskCleaner -destination 'platform=macOS' build 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 5: Open app in Xcode and run it to verify UI**

```bash
open DiskCleaner.xcodeproj
```

Manual verification:
- App opens with dark dashboard and "Scan" button
- Clicking "Scan" shows progress spinners on all 6 cards
- After scan, cards show real sizes
- Clicking a card opens the file list sheet
- Sort and filter controls work
- Selecting files and clicking "Clean Selected" shows confirmation alert
- Confirming moves items to Trash and updates card totals

- [ ] **Step 6: Final commit**

```bash
git add DiskCleaner/Views/DashboardView.swift DiskCleaner/App/DiskCleanerApp.swift
git commit -m "feat: dashboard view and app entry — complete"
```
