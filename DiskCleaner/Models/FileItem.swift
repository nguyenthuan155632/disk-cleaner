import Foundation

struct FileItem: Identifiable, Hashable {
    let id: UUID
    let url: URL
    let size: Int64
    let category: Category

    var name: String { url.lastPathComponent }
    var path: String { url.path(percentEncoded: false) }
    var fileExtension: String { url.pathExtension }

    init(url: URL, size: Int64, category: Category) {
        self.id = UUID()
        self.url = url
        self.size = size
        self.category = category
    }
}
