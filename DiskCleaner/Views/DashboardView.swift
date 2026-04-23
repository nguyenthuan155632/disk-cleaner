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