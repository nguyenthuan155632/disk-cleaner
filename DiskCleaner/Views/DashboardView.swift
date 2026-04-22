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
