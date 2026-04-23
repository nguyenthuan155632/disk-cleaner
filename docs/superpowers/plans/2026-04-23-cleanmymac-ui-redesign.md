# CleanMyMac UI Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Redesign DiskCleaner's dashboard with a CleanMyMac-inspired hero panel featuring an animated circular progress ring, replacing the flat top banner with a visually focal scanning experience.

**Architecture:** Replace the top banner `HStack` with a centered HeroPanelView wrapping a ProgressRingView. The DiskScanner gains an `AsyncStream`-based `scanStream()` method that yields partial results per category, enabling the ViewModel to drive incremental ring fill animations. Category cards switch from a 3-column to 2-column grid with taller cards and scanning shimmer animations.

**Tech Stack:** Swift 5.9, SwiftUI (macOS 14+), Swift Concurrency (AsyncStream), xcodegen

---

## File Structure

| File | Action | Responsibility |
|------|--------|---------------|
| `DiskCleaner/Models/Theme.swift` | Modify | Add `ringTrack`, `successGreen`, `gradientTop` colors |
| `DiskCleaner/Models/ScanResult.swift` | Modify | Add `merged(with:)` method |
| `DiskCleaner/Scanner/DiskScanner.swift` | Modify | Add `scanStream()` returning `AsyncStream<ScanResult>` |
| `DiskCleaner/ViewModels/AppViewModel.swift` | Modify | Add `scannedCategoryCount`, `scanProgress`, `animatedTotalSize`; rewrite `scan()` |
| `DiskCleaner/Views/ProgressRingView.swift` | Create | Reusable circular progress ring component |
| `DiskCleaner/Views/HeroPanelView.swift` | Create | Hero panel with ring, size display, action button |
| `DiskCleaner/Views/DashboardView.swift` | Modify | Replace banner with HeroPanelView, switch to 2-column grid |
| `DiskCleaner/Views/CategoryCardView.swift` | Modify | Taller cards, shimmer animation, larger typography |
| `DiskCleanerTests/ScanResultTests.swift` | Create | Unit tests for ScanResult.merged(with:) |
| `DiskCleanerTests/AppViewModelTests.swift` | Create | Unit tests for AppViewModel progress tracking |
| `project.yml` | Modify | Add DiskCleanerTests target |

---

### Task 1: Add Test Target to Project

**Files:**
- Modify: `project.yml`

- [ ] **Step 1: Add test target to project.yml**

Add a `DiskCleanerTests` target after the existing `DiskCleaner` target:

```yaml
  DiskCleanerTests:
    type: bundle.unit-test
    platform: macOS
    sources:
      - path: DiskCleanerTests
    dependencies:
      - target: DiskCleaner
    settings:
      base:
        PRODUCT_NAME: DiskCleanerTests
```

- [ ] **Step 2: Create the tests directory**

Run: `mkdir -p DiskCleanerTests`

- [ ] **Step 3: Regenerate Xcode project**

Run: `xcodegen generate`

- [ ] **Step 4: Commit**

```bash
git add project.yml DiskCleanerTests/
git commit -m "feat: add DiskCleanerTests target"
```

---

### Task 2: Add New Theme Colors

**Files:**
- Modify: `DiskCleaner/Models/Theme.swift`

- [ ] **Step 1: Add new color constants to Theme enum**

In `Theme.swift`, add three new color constants inside the `Theme` enum, after the existing ones:

```swift
static let ringTrack     = Color(hex: "1A1D2E")
static let successGreen  = Color(hex: "22C55E")
static let gradientTop   = Color(hex: "252840")
```

The full Theme enum should now be:

```swift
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
    static let ringTrack      = Color(hex: "1A1D2E")
    static let successGreen   = Color(hex: "22C55E")
    static let gradientTop    = Color(hex: "252840")
}
```

- [ ] **Step 2: Build to verify**

Run: `xcodebuild -project DiskCleaner.xcodeproj -scheme DiskCleaner build`

- [ ] **Step 3: Commit**

```bash
git add DiskCleaner/Models/Theme.swift
git commit -m "feat: add ringTrack, successGreen, gradientTop theme colors"
```

---

### Task 3: Add ScanResult.merge Method

**Files:**
- Modify: `DiskCleaner/Models/ScanResult.swift`
- Create: `DiskCleanerTests/ScanResultTests.swift`

- [ ] **Step 1: Write failing test for merged(with:)**

Create `DiskCleanerTests/ScanResultTests.swift`:

```swift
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
```

- [ ] **Step 2: Run test to verify it fails**

Run: `xcodebuild test -project DiskCleaner.xcodeproj -scheme DiskCleaner -only-testing:DiskCleanerTests/ScanResultTests 2>&1 | tail -5`

Expected: FAIL — `ScanResult` does not have a `merged(with:)` method.

- [ ] **Step 3: Add `merged(with:)` method to ScanResult**

Add the following method to `ScanResult` in `ScanResult.swift`, after the `remove(items:)` method:

```swift
func merged(with other: ScanResult) -> ScanResult {
    var merged = self
    for (category, items) in other.itemsByCategory {
        merged.itemsByCategory[category] = (merged.itemsByCategory[category] ?? []) + items
    }
    return merged
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `xcodebuild test -project DiskCleaner.xcodeproj -scheme DiskCleaner -only-testing:DiskCleanerTests/ScanResultTests 2>&1 | tail -5`

Expected: ALL PASS

- [ ] **Step 5: Commit**

```bash
git add DiskCleaner/Models/ScanResult.swift DiskCleanerTests/ScanResultTests.swift
git commit -m "feat: add ScanResult.merged(with:) for incremental scan results"
```

---

### Task 4: Add AsyncStream Scanner Method

**Files:**
- Modify: `DiskCleaner/Scanner/DiskScanner.swift`

- [ ] **Step 1: Add `scanStream()` method to DiskScanner**

Add the following method to `DiskScanner` in `DiskScanner.swift`, after the existing `scan()` method:

```swift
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
```

Note: This scans categories sequentially (one at a time) so the ring fills incrementally. The original `scan()` method runs all categories concurrently and is retained for backward compatibility.

- [ ] **Step 2: Build to verify**

Run: `xcodebuild -project DiskCleaner.xcodeproj -scheme DiskCleaner build`

- [ ] **Step 3: Commit**

```bash
git add DiskCleaner/Scanner/DiskScanner.swift
git commit -m "feat: add DiskScanner.scanStream() for incremental category results"
```

---

### Task 5: Update AppViewModel with Progress Tracking

**Files:**
- Modify: `DiskCleaner/ViewModels/AppViewModel.swift`

- [ ] **Step 1: Add progress tracking properties**

Add these properties to `AppViewModel`, after `failedDeletions`:

```swift
var scannedCategoryCount: Int = 0
var scanProgress: Double {
    Double(scannedCategoryCount) / Double(Category.allCases.count)
}
var animatedTotalSize: Int64 = 0
```

- [ ] **Step 2: Rewrite `scan()` to use scanStream()**

Replace the existing `scan()` method body with:

```swift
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
```

- [ ] **Step 3: Build to verify**

Run: `xcodebuild -project DiskCleaner.xcodeproj -scheme DiskCleaner build`

- [ ] **Step 4: Commit**

```bash
git add DiskCleaner/ViewModels/AppViewModel.swift
git commit -m "feat: add progress tracking to AppViewModel for incremental scan updates"
```

---

### Task 6: Create ProgressRingView

**Files:**
- Create: `DiskCleaner/Views/ProgressRingView.swift`

- [ ] **Step 1: Create ProgressRingView**

Create `DiskCleaner/Views/ProgressRingView.swift`:

```swift
import SwiftUI

struct ProgressRingView: View {
    let progress: Double
    let lineWidth: CGFloat
    let size: CGFloat
    let trackColor: Color
    let fillColor: Color

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: 1)
                .stroke(trackColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .frame(width: size, height: size)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(fillColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .frame(width: size, height: size)
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.6, bounce: 0.3), value: progress)
        }
    }
}
```

- [ ] **Step 2: Build to verify**

Run: `xcodebuild -project DiskCleaner.xcodeproj -scheme DiskCleaner build`

- [ ] **Step 3: Commit**

```bash
git add DiskCleaner/Views/ProgressRingView.swift
git commit -m "feat: add ProgressRingView for circular progress ring"
```

---

### Task 7: Create HeroPanelView

**Files:**
- Create: `DiskCleaner/Views/HeroPanelView.swift`

- [ ] **Step 1: Create HeroPanelView**

Create `DiskCleaner/Views/HeroPanelView.swift`:

```swift
import SwiftUI

struct HeroPanelView: View {
    let scanState: AppViewModel.ScanState
    let scanProgress: Double
    let totalSize: Int64
    let animatedTotalSize: Int64
    let scannedCategoryCount: Int
    let onScan: () -> Void
    let onCleanAll: () -> Void

    @State private var ringPulse = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Theme.cardSurface, Theme.gradientTop],
                startPoint: .top,
                endPoint: .bottom
            )
            .clipShape(RoundedRectangle(cornerRadius: 16))

            VStack(spacing: 16) {
                ProgressRingView(
                    progress: scanProgress,
                    lineWidth: 12,
                    size: 180,
                    trackColor: Theme.ringTrack,
                    fillColor: Theme.sizeAccent
                )
                .overlay {
                    VStack(spacing: 4) {
                        if scanState == .idle {
                            Text("Ready")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(Theme.secondaryText)
                        } else if scanState == .scanning {
                            Text(animatedTotalSize.formattedSize)
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(Theme.sizeAccent)
                                .contentTransition(.numericText())
                                .animation(.easeInOut(duration: 0.4), value: animatedTotalSize)
                        } else {
                            Text(animatedTotalSize.formattedSize)
                                .font(.system(size: 40, weight: .bold))
                                .foregroundStyle(Theme.sizeAccent)
                                .contentTransition(.numericText())
                        }

                        if scanState == .scanning {
                            Text("\(scannedCategoryCount) of \(Category.allCases.count) categories")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Theme.secondaryText)
                        } else if scanState == .scanned {
                            Text("categories scanned")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Theme.secondaryText)
                        } else if scanState == .idle {
                            Text("to clean up your Mac")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Theme.secondaryText)
                        }
                    }
                }
                .scaleEffect(ringPulse ? 1.05 : 1.0)
                .animation(scanState == .scanned ? .easeInOut(duration: 0.3) : .default, value: ringPulse)

                actionButton
            }
            .padding(.vertical, 32)
        }
    }

    @ViewBuilder
    private var actionButton: some View {
        switch scanState {
        case .idle:
            Button(action: onScan) {
                Text("Start Scan")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(Theme.actionBlue)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .overlay {
                RoundedRectangle(cornerRadius: 20)
                    .stroke(Theme.actionBlue, lineWidth: 1.5)
                    .scaleEffect(ringPulse ? 1.0 : 1.2)
                    .opacity(ringPulse ? 0 : 0.4)
                    .animation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true), value: !ringPulse)
            }

        case .scanning:
            Text("Scanning...")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.secondaryText)
                .padding(.horizontal, 24)
                .padding(.vertical, 10)

        case .scanned:
            Button(action: onCleanAll) {
                Text("Clean All")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(Theme.actionBlueDark)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .transition(.opacity.combined(with: .scale))

        case .deleting:
            Text("Cleaning...")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.secondaryText)
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
        }
    }

    func triggerCompletionPulse() {
        ringPulse = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            ringPulse = false
        }
    }
}
```

- [ ] **Step 2: Build to verify**

Run: `xcodebuild -project DiskCleaner.xcodeproj -scheme DiskCleaner build`

- [ ] **Step 3: Commit**

```bash
git add DiskCleaner/Views/HeroPanelView.swift
git commit -m "feat: add HeroPanelView with progress ring and state-driven actions"
```

---

### Task 8: Rewrite DashboardView

**Files:**
- Modify: `DiskCleaner/Views/DashboardView.swift`

- [ ] **Step 1: Replace DashboardView body with hero + 2-column grid**

Replace the entire contents of `DashboardView.swift` with:

```swift
import SwiftUI

struct DashboardView: View {
    @Environment(AppViewModel.self) private var viewModel

    private let columns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]

    var body: some View {
        @Bindable var vm = viewModel

        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    HeroPanelView(
                        scanState: viewModel.scanState,
                        scanProgress: viewModel.scanProgress,
                        totalSize: viewModel.scanResult.totalSize,
                        animatedTotalSize: viewModel.animatedTotalSize,
                        scannedCategoryCount: viewModel.scannedCategoryCount,
                        onScan: {
                            Task { await viewModel.scan() }
                        },
                        onCleanAll: {
                            Task {
                                let all = Set(Category.allCases.flatMap { viewModel.scanResult.items(for: $0) })
                                await viewModel.delete(items: all)
                            }
                        }
                    )

                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(Array(Category.allCases.enumerated()), id: \.element.id) { index, category in
                            CategoryCardView(
                                category: category,
                                totalSize: viewModel.scanResult.totalSize(for: category),
                                itemCount: viewModel.scanResult.itemCount(for: category),
                                isScanning: viewModel.scanState == .scanning,
                                scanProgress: viewModel.scanProgress
                            ) {
                                viewModel.selectedCategory = category
                            }
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                            .animation(.easeInOut(duration: 0.3).delay(Double(index) * 0.05), value: viewModel.scanState == .scanned)
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.bottom, 24)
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

- [ ] **Step 2: Build to verify**

Run: `xcodebuild -project DiskCleaner.xcodeproj -scheme DiskCleaner build`

Expected: Build may fail because `CategoryCardView` initializer changed (added `scanProgress` parameter). This will be fixed in Task 9.

- [ ] **Step 3: Commit (this and next task together since they're interdependent)**

Wait for Task 9 to also be complete, then commit both together.

---

### Task 9: Update CategoryCardView

**Files:**
- Modify: `DiskCleaner/Views/CategoryCardView.swift`

- [ ] **Step 1: Rewrite CategoryCardView with new layout**

Replace the entire contents of `CategoryCardView.swift` with:

```swift
import SwiftUI

struct CategoryCardView: View {
    let category: Category
    let totalSize: Int64
    let itemCount: Int
    let isScanning: Bool
    let scanProgress: Double
    let onTap: () -> Void

    @State private var isHovered = false
    @State private var shimmerOffset: CGFloat = -200

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    Text(category.icon)
                        .font(.title)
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
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryText)

                if isScanning {
                    shimmerBar
                } else if totalSize == 0 {
                    Text("Nothing to clean")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .frame(height: 28)
                } else {
                    Text(totalSize.formattedSize)
                        .font(.title)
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
            .frame(maxWidth: .infinity, minHeight: 160, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            colors: isHovered
                                ? [Theme.cardSurface, Theme.gradientTop]
                                : [Theme.cardSurface, Theme.cardSurface],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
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

    private var shimmerBar: some View {
        Capsule()
            .fill(Theme.cardBorder)
            .frame(height: 4)
            .overlay {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Theme.cardBorder, Theme.actionBlue.opacity(0.5), Theme.cardBorder],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .offset(x: shimmerOffset)
            }
            .frame(height: 28)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                    shimmerOffset = 200
                }
            }
    }
}
```

- [ ] **Step 2: Build to verify**

Run: `xcodebuild -project DiskCleaner.xcodeproj -scheme DiskCleaner build`

- [ ] **Step 3: Commit (together with DashboardView changes from Task 8)**

```bash
git add DiskCleaner/Views/DashboardView.swift DiskCleaner/Views/CategoryCardView.swift
git commit -m "feat: redesign dashboard with hero panel and updated category cards"
```

---

### Task 10: Final Build & Visual Verification

**Files:**
- No code changes

- [ ] **Step 1: Clean build**

Run: `xcodebuild -project DiskCleaner.xcodeproj -scheme DiskCleaner clean build`

- [ ] **Step 2: Run the app and verify visually**

Launch DiskCleaner from Xcode. Check:
- Idle state: Shows "Ready" inside ring, "Start Scan" button pulses
- Click "Start Scan": Ring fills progressively, size counts up
- After scan: Ring is full, total size shown prominently, "Clean All" button visible
- Category cards: 2-column grid, taller, shimmer during scan
- Click a card: FileListView sheet opens (unchanged)
- Clean All: Items move to trash

- [ ] **Step 3: Run tests**

Run: `xcodebuild test -project DiskCleaner.xcodeproj -scheme DiskCleaner -only-testing:DiskCleanerTests`

- [ ] **Step 4: Final commit**

```bash
git add -A
git commit -m "feat: CleanMyMac-inspired UI redesign with hero panel and progress ring"
```