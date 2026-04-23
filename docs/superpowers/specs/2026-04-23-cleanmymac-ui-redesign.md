# DiskCleaner UI Redesign — CleanMyMac-Inspired Hero Panel

**Date:** 2026-04-23  
**Approach:** Approach 1 — Hero Panel + Master Progress Ring

## Goal

Redesign the DiskCleaner dashboard to match CleanMyMac's polished, premium feel. Focus on scan experience animations: a central hero panel with a circular progress ring, animated size count-up, and state-driven transitions. Keep file list view, filter/sort bar, and deletion flow unchanged.

---

## 1. Hero Panel

Replaces the current top banner (`HStack` with "Junk Files Found" text + Scan/Clean All buttons).

**Layout:** Centered hero with circular progress ring (180pt diameter), total size inside the ring, action button below.

**States:**

| State | Ring | Size Display | Button | Subtitle |
|-------|------|-------------|--------|-----------|
| Idle | Empty outline (dim) | "—" (secondary text) | "Start Scan" (pulsing) | "Ready to clean up your Mac" |
| Scanning | Fills 1/6 per category completed | Animated count-up (numericText transition) | "Scanning..." (disabled) | "3 of 6 categories scanned" |
| Scanned | Full amber ring | Final total size (bold, 40pt) | "Clean All" (prominent) | "6 categories scanned" |
| Deleting | Full amber ring, brief dim | Shrinks as items deleted | "Cleaning..." (disabled) | "Moving X items to Trash..." |

**Progress ring implementation:**
- SwiftUI `Circle` with `trim(from:to:)` and `rotation(.degrees(-90))` to start from top
- Track: `ringTrack` color (#1A1D2E), 12pt stroke, 180pt diameter
- Fill: `sizeAccent` amber (#F59E0B), 12pt stroke, rounded line cap
- Progress value: `scanProgress` computed as `Double(scannedCategoryCount) / 6.0`

**Animations:**
- Ring fill: `.animation(.spring(duration: 0.6, bounce: 0.3), value: scanProgress)`
- Size count-up: `.contentTransition(.numericText())` with `.animation(.easeInOut(duration: 0.4))`
- Button swap: `.transition(.opacity.combined(with: .scale))`
- Completion pulse: single scale 1.0 → 1.05 → 1.0 over 0.3s when scan finishes

---

## 2. Category Cards Redesign

**Layout change:** 3-column grid → 2-column grid (`GridItem(.flexible(), spacing: 16)` x2).

**Card structure (minimum 160pt height, up from 140pt):**

```
┌────────────────────────────┐
│  🗑  System Cache           │  ← Larger icon (.title1) + name (.semibold, 13pt)
│  ───────────────────────    │
│  1.2 GB                     │  ← .title1 bold, sizeAccent color
│  142 items                  │  ← .caption, secondaryText
│  ████████░░░░░ 67%          │  ← Thin progress bar during scan (4pt height)
│                             │
│  View files →               │  ← actionBlue link
└────────────────────────────┘
```

**Scanning state:** Thin indeterminate progress bar with a shimmer animation (gradient sliding left-to-right repeatedly). The size and item count are hidden; scanning spinner replaces them.

**Post-scan:** Progress bar fades out; size and count fade in with staggered entrance (`staggerDelay = index * 0.05`).

**Hover:** Existing hover border stays; add subtle background gradient overlay (`LinearGradient` from `cardSurface` to slightly lighter `cardSurface` + 5% opacity overlay).

---

## 3. Animations & Transitions Detail

| Animation | SwiftUI API | Duration | Trigger |
|-----------|-------------|----------|---------|
| Ring fill | `.trim(from:to:)` with spring animation | 0.6s (bounce: 0.3) | `scanProgress` change |
| Size count-up | `.contentTransition(.numericText())` | 0.4s easeInOut | `animatedTotalSize` change |
| Button morph | `.transition(.opacity.combined(with: .scale))` | 0.25s | `scanState` change |
| Card entrance | `.transition(.opacity.combined(with: .move(edge: .bottom)))` | 0.3s per card | Scan completion |
| Card shimmer | `LinearGradient` animation with `onAppear` | repeating | `scanState == .scanning` |
| Completion pulse | `scaleEffect` 1.0→1.05→1.0 | 0.3s | `scanState` → `.scanned` |

---

## 4. Theme Updates

**New colors added to `Theme.swift`:**

| Name | Hex | Usage |
|------|-----|-------|
| `ringTrack` | `#1A1D2E` | Progress ring background track |
| `successGreen` | `#22C55E` | Completion pulse glow |

**Updated typography:**

| Element | Current | New |
|---------|---------|-----|
| Hero total size | 32pt bold | 40pt bold |
| Hero subtitle | N/A | 13pt medium, secondaryText |
| Card category name | .caption | 13pt semibold |
| Card size | .title2 bold | .title1 bold |

---

## 5. ViewModel Changes

**AppViewModel additions:**

```swift
var scannedCategoryCount: Int = 0  // incremented per completed category
var scanProgress: Double { Double(scannedCategoryCount) / Double(Category.allCases.count) }
var animatedTotalSize: Int64 = 0    // for numericText contentTransition
```

**DiskScanner changes:**

The scanner must report per-category completion so the ring can fill incrementally. Options:
- Use `AsyncStream<Category>` to yield categories as they complete
- Use a callback closure `onCategoryScanned: (Category) -> Void`
- Use `withCheckedContinuation` per category and dispatch all, incrementing count as each completes

**Recommended:** `AsyncStream<ScanResult>` approach — the stream yields partial `ScanResult` objects (one per completed category), giving the ViewModel both the category info and accumulated size.

**Scan method rewrite:**

```swift
func scan() async {
    scanState = .scanning
    scannedCategoryCount = 0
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
```

**Note on animatedTotalSize:** SwiftUI's `contentTransition(.numericText())` requires the text to change between integer-like values. Since `Int64` isn't `Animatable`, we use a `Double` proxy property `animatedTotalSize` and display it via `Text(formattedSize)` where `formattedSize` is computed from the Double. The `withAnimation` block drives the transition between values.

---

## 6. Files Modified

| File | Change |
|------|--------|
| `DashboardView.swift` | Complete rewrite — hero panel + 2-column grid replacing banner |
| `CategoryCardView.swift` | Updated card layout (2-col, taller, shimmer bar, larger typography) |
| `Theme.swift` | Add `ringTrack`, `successGreen` colors |
| `AppViewModel.swift` | Add `scannedCategoryCount`, `scanProgress`, `animatedTotalSize`; rewrite `scan()` |
| `DiskScanner.swift` | Add `AsyncStream`-based scanning to yield per-category results |
| **New:** `ProgressRingView.swift` | Reusable circular progress ring component |

**Unchanged:** `FileListView.swift`, `FilterSortBar.swift`, `Models/` (Category, FileItem, ScanResult, Formatters, FileManagerExtensions), `DiskCleanerApp.swift`

---

## 7. Scope Boundaries

- **In scope:** Hero panel, progress ring, scan animations, category card redesign, ViewModel scanner-stream changes
- **Out of scope:** File list view changes, deletion flow changes, sidebar navigation, per-category mini rings, dark/light mode toggle, localization