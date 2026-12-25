import Foundation
@testable import SPFKBase
import Testing

@Suite("URL Extensions")
struct URLTests {
    // MARK: - Existence and readability

    @Test("exists returns true for real path")
    func exists() {
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
        #expect(url.exists)
    }

    @Test("exists returns false for bogus path")
    func existsFalse() {
        let url = URL(fileURLWithPath: "/nonexistent_path_\(UUID().uuidString)")
        #expect(!url.exists)
    }

    @Test("isReadable for temp directory")
    func isReadable() {
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
        #expect(url.isReadable)
    }

    #if os(macOS)
        @Test func aFileInTheTrashIsStillReadable() throws {
            let file = URL(fileURLWithPath: NSTemporaryDirectory())
                .appendingPathComponent("spfk_readable_test_\(UUID().uuidString).txt")
            try Data("test".utf8).write(to: file)

            var trashedURL: NSURL?
            try FileManager.default.trashItem(at: file, resultingItemURL: &trashedURL)
            let trashed = try #require(trashedURL as URL?)
            defer { try? trashed.delete() }

            #expect(FileManager.default.isInTrash(trashed))
            #expect(trashed.isReadable)
        }
    #endif

    // MARK: - Directory creation and deletion

    @Test("createDirectory and delete")
    func createAndDelete() throws {
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("spfk_test_\(UUID().uuidString)")

        try url.createDirectory()
        #expect(url.exists)
        #expect(url.isDirectory)

        try url.delete()
        #expect(!url.exists)
    }

    // MARK: - isRemote

    @Test("isRemote for http URLs")
    func isRemote() {
        #expect(URL(string: "https://example.com")!.isRemote)
        #expect(URL(string: "http://example.com")!.isRemote)
        #expect(!URL(fileURLWithPath: "/tmp").isRemote)
    }

    @Test func isRemoteTakesTheWholeScheme() throws {
        #expect(try #require(URL(string: "HTTPS://example.com")).isRemote)

        let other = try #require(URL(string: "httpfoo://example.com"))
        #expect(!other.isRemote)
    }

    // MARK: - sortedByFileName

    @Test("URLs sort by filename")
    func sortedByFileName() {
        let urls = [
            URL(fileURLWithPath: "/tmp/c.txt"),
            URL(fileURLWithPath: "/tmp/a.txt"),
            URL(fileURLWithPath: "/tmp/b.txt"),
        ]
        let sorted = urls.sortedByFileName()
        #expect(sorted.map(\.lastPathComponent) == ["a.txt", "b.txt", "c.txt"])
    }

    // MARK: - File size

    @Test("fileSize returns value for real file")
    func fileSize() throws {
        let tmp = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("spfk_size_test_\(UUID().uuidString).txt")

        try "hello".data(using: .utf8)!.write(to: tmp)
        defer { try? tmp.delete() }

        let size = tmp.fileSize
        #expect(size != nil)
        #expect(size! > 0)
    }
}
