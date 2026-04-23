# DiskCleaner

A macOS 14+ disk cleaning utility with a CleanMyMac-inspired dark UI. Scans for junk files across 6 categories, lets you review them sorted and filtered, then moves selected items to Trash.

## Features

- **6 scan categories** — System Cache, Log Files, Temp Files, Trash, Dev Artifacts (Xcode DerivedData, iOS Simulators, node_modules, .gradle), Large Files (≥ 100 MB)
- **Dashboard** — overview cards showing total size per category with one-click drill-down
- **File list** — sort by size / name / path, filter by file type chips, checkbox selection
- **Safe deletion** — moves files to Trash (recoverable), never permanent delete
- **Dark theme** — CleanMyMac-style navy/amber palette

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
├── App/                    # @main entry point
├── Models/                 # Category, FileItem, ScanResult, Theme, helpers
├── Scanner/
│   ├── DiskScanner.swift   # Concurrent coordinator (async let)
│   └── Scanners/           # One scanner per category
├── ViewModels/             # AppViewModel (@Observable)
└── Views/                  # DashboardView, FileListView, CategoryCardView, FilterSortBar
```

## Architecture

Single SwiftUI app target, no sandboxing (required for full filesystem access). `AppViewModel` owns all state via the `@Observable` macro. `DiskScanner` fans out to 6 category scanners concurrently. All sort/filter logic is client-side — no re-scan on navigation.
