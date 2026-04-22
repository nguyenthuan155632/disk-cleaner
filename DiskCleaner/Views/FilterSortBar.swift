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
