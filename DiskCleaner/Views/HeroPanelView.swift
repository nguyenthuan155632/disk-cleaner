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