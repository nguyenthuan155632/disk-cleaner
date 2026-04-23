# DiskCleaner

A macOS 14+ disk cleaning utility with a CleanMyMac-inspired dark UI. Scans for junk files across 6 categories, lets you review them sorted and filtered, then moves selected items to Trash.

## Features

- **6 scan categories** — System Cache, Log Files, Temp Files, Trash, Dev Artifacts (Xcode DerivedData, iOS Simulators, node_modules, .gradle), Large Files (≥ 100 MB)
- **Dashboard** — overview cards showing total size per category with one-click drill-down
- **File list** — sort by size / name / path, filter by file type chips, checkbox selection, select all toggle
- **Safe deletion** — confirmation dialog before moving to Trash (recoverable), never permanent delete
- **Dark theme** — CleanMyMac-style navy/amber palette
- **Concurrent scanning** — all 6 categories scanned in parallel via `async let` with live progress streaming

## Requirements

- macOS 14 (Sonoma) or later
- Xcode 15+
- [xcodegen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

## Build

```bash
xcodegen generate
open DiskCleaner.xcodeproj
```

Hit **⌘R** to run. Click **Scan** to start.

## Project Structure

```
DiskCleaner/
├── App/
│   └── DiskCleanerApp.swift          # @main entry point, window config
├── Models/
│   ├── Category.swift                # 6 scan categories with icons & badges
│   ├── FileItem.swift                # File URL, size, category identity
│   ├── ScanResult.swift              # Aggregated results by category
│   ├── Theme.swift                   # Color palette (hex-based)
│   ├── Formatters.swift              # ByteCountFormatter extension
│   └── FileManagerExtensions.swift   # sizeOfItem / directorySize helpers
├── Scanner/
│   ├── DiskScanner.swift             # Concurrent coordinator (async let + AsyncStream)
│   └── Scanners/
│       ├── CacheScanner.swift        # ~/Library/Caches + /Library/Caches
│       ├── LogScanner.swift          # ~/Library/Logs + /var/log
│       ├── TempScanner.swift         # /tmp + /var/tmp
│       ├── TrashScanner.swift        # ~/.Trash
│       ├── DevArtifactScanner.swift  # DerivedData, Simulators, node_modules, .gradle
│       └── LargeFileScanner.swift    # Home directory walk, ≥100 MB files
├── ViewModels/
│   └── AppViewModel.swift            # @Observable state machine (idle → scanning → scanned → deleting)
└── Views/
    ├── DashboardView.swift           # Top banner + category grid + sheet presentation
    ├── CategoryCardView.swift        # Per-category card with size, count, hover state
    ├── FileListView.swift            # Drill-down list with selection, sort, filter, delete
    └── FilterSortBar.swift           # Segmented sort picker + file type chip filters
```

## Architecture

Single SwiftUI app target, no sandboxing (required for full filesystem access).

- **AppViewModel** owns all state via the `@Observable` macro. States: `idle → scanning → scanned → deleting`.
- **DiskScanner** fans out to 6 category scanners concurrently using `async let`, and also exposes `scanStream()` via `AsyncStream` for live incremental UI updates.
- **FileListView** provides full drill-down with sort (size/name/path), filter by file extension chips, checkbox multi-selection, and a confirmation alert before trashing.
- All sort/filter logic is client-side — no re-scan on navigation.

## Scanning Strategy

| Category       | Paths Scanned                                      | Strategy                              |
|----------------|----------------------------------------------------|---------------------------------------|
| Cache          | `~/Library/Caches`, `/Library/Caches`              | Top-level directory listing           |
| Logs           | `~/Library/Logs`, `/var/log`                       | Recursive file enumeration            |
| Temp           | `/tmp`, `/var/tmp`                                 | Top-level directory listing           |
| Trash          | `~/.Trash`                                         | Top-level directory listing           |
| Dev Artifacts  | `~/Library/Developer/Xcode/DerivedData`, `~/Library/Developer/CoreSimulator/Devices`, home directory | Targeted directories + depth-limited search for `node_modules` and `.gradle` (max depth 6) |
| Large Files    | `~` (home directory)                               | Recursive walk, files ≥ 100 MB only   |

## Safety

- Files are moved to Trash via `FileManager.trashItem(at:resultingItemURL:)` — always recoverable.
- Confirmation alert shown before any deletion.
- Failed deletions are tracked and shown with a warning icon in the file list.
