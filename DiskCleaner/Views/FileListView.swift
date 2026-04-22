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
                    if Set(filteredItems).isSubset(of: selectedItems) {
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
