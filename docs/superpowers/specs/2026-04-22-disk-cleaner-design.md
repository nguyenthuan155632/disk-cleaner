# DiskCleaner — macOS App Design Spec

**Date:** 2026-04-22
**Platform:** macOS 14 (Sonoma)+
**Stack:** Swift + SwiftUI, single app target, no sandboxing

---

## Overview

A macOS app that scans the disk for safe-to-delete junk files, presents them in a CleanMyMac-style dark dashboard, and lets the user review and clean them. Scope is intentionally narrow: scan, list, sort, filter, delete. No scheduling, no monitoring, no system health features.

---

## Categories

The app scans 5 junk categories plus provides a large file browser:

| Category | Paths |
|---|---|
| System Cache | `~/Library/Caches`, `/Library/Caches` |
| Log Files | `~/Library/Logs`, `/var/log` |
| Temp Files | `/tmp`, `/var/tmp` |
| Trash | `~/.Trash` |
| Dev Artifacts | Xcode derived data (`~/Library/Developer/Xcode/DerivedData`), iOS simulators (`~/Library/Developer/CoreSimulator/Devices`), `node_modules` directories, `.gradle` caches |
| **Large Files** | Full disk scan (`~/`), surfaces any file ≥ 100 MB, sorted by size descending |

---

## Architecture

Single SwiftUI macOS app target. No XPC service, no Swift Package extraction.

### Project Structure

```
DiskCleaner/
├── App/
│   └── DiskCleanerApp.swift
├── Models/
│   ├── Category.swift          # Enum: cache, logs, temp, trash, devArtifacts, largeFiles
│   ├── FileItem.swift          # id, path, size, fileType, category
│   └── ScanResult.swift        # category → [FileItem], totalSize
├── Scanner/
│   ├── DiskScanner.swift       # Coordinates all scanners via async let
│   └── Scanners/
│       ├── CacheScanner.swift
│       ├── LogScanner.swift
│       ├── TempScanner.swift
│       ├── TrashScanner.swift
│       ├── DevArtifactScanner.swift
│       └── LargeFileScanner.swift
├── ViewModels/
│   └── AppViewModel.swift      # @Observable, owns scan state + deletion logic
└── Views/
    ├── DashboardView.swift
    ├── FileListView.swift
    ├── CategoryCardView.swift
    └── FilterSortBar.swift
```

---

## Data Flow

### Scanning
`AppViewModel.scan()` calls `DiskScanner.scan()`, which fans out to all 6 category scanners concurrently via `async let`. `LargeFileScanner` walks `~/` recursively and collects files ≥ 100 MB — this scan runs with lower priority (`Task.detached(priority: .background)`) since it's slower than the targeted category scans. Each scanner walks its target paths with `FileManager` and returns `[FileItem]`. Results are collected into `ScanResult` and stored in the view model — dashboard cards update reactively.

### Drill-down
Tapping a category card sets `AppViewModel.selectedCategory`. `FileListView` reads `scanResult[category]` and applies sort + filter client-side. No re-scan on navigation.

**Sort options:** Size (default), Name, Path
**Filter:** File type chips derived from actual scan results (e.g. `.log`, `.cache`, `node_modules`)

### Deletion
User selects files via checkboxes → "Clean Selected" → confirmation `Alert` → `AppViewModel.delete(items:)` calls `FileManager.trashItem(at:)` for each item (moves to Trash, not permanent delete). Successfully deleted items are removed from `scanResult` in-memory.

### App State Machine
```
idle → scanning → scanned → (deleting → scanned)
```

---

## UI & Visual Design

### Theme
- Background: `#0F1117` (dark navy)
- Card surface: `#1C1E2A`
- Card border: `#2A2D3E`
- Size accent: `#F59E0B` (amber)
- Action blue: `#3B82F6` / `#2563EB`
- Secondary text: `#6B7280` / `#9CA3AF`

### Dashboard View
- Top banner: total junk size (amber, large) + "Scan Again" + "Clean All" buttons
- 3-column grid of category cards
- Each card: emoji icon, category badge, name, total size (amber), item count, "View files →" link
- While scanning: indeterminate spinner per card

### File List View (drill-down)
- Navigation push or full-screen sheet from dashboard
- Toolbar: sort picker (Size / Name / Path) + file type filter chips + "Select All" toggle
- Each row: checkbox, file icon, name, path (secondary color), size (amber, right-aligned)
- Bottom toolbar: "Clean Selected" button (disabled when nothing selected), selected count label

### Interactions
- Deletion confirmation: `Alert` — "Move X items to Trash?"
- Post-deletion: brief success toast with items removed count, card totals update
- Inaccessible paths: "Some paths were skipped" info banner on dashboard (non-blocking)

---

## Error Handling

| Scenario | Behavior |
|---|---|
| Permission denied on a scan path | Skip silently, show "Some paths were skipped" banner |
| Category returns no results | Card shows "Nothing to clean" in muted text, no drill-down |
| `trashItem` fails for a file | Mark item with warning icon, continue deleting rest |
| Scan interrupted | State resets to `idle`, user can re-scan |

---

## Out of Scope

- Scheduled scans / background monitoring
- Duplicate file detection
- Full disk tree visualization (DaisyDisk-style)
- Downloads folder cleanup
- App uninstaller
- System health / memory / battery features
- Unit test target
