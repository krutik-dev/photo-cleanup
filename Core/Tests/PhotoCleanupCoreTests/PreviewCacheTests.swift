import XCTest
@testable import PhotoCleanupCore

/// The three ways previews are deleted: those of given photos, all of a library's, and the old ones.
final class PreviewCacheTests: XCTestCase {
    var base: URL!
    var library: Library!
    let fm = FileManager.default

    override func setUpWithError() throws {
        base = fm.temporaryDirectory.appendingPathComponent("pc-" + UUID().uuidString)
        let photos = base.appendingPathComponent("photos")
        try fm.createDirectory(at: photos, withIntermediateDirectories: true)
        library = try Library.create(at: base.appendingPathComponent("libs/one"), photoFolder: photos)
    }

    override func tearDownWithError() throws {
        library = nil
        Library.previewsRoot = nil
        try? fm.removeItem(at: base)
    }

    func preview(_ name: String) -> URL { library.previewsDir.appendingPathComponent(name) }
    func exists(_ url: URL) -> Bool { fm.fileExists(atPath: url.path) }

    /// A file standing in for a preview, last written `age` seconds before `now`.
    @discardableResult
    func write(_ name: String, age: TimeInterval = 0, now: Date = Date()) throws -> URL {
        let url = preview(name)
        try Data("preview".utf8).write(to: url)
        try fm.setAttributes([.modificationDate: now.addingTimeInterval(-age)], ofItemAtPath: url.path)
        return url
    }

    func testPreviewsOfGivenPhotosAreRemovedAndOthersStay() throws {
        for name in ["1.jpg", "1.mid.jpg", "2.jpg", "2.mid.jpg"] { try write(name) }
        try Data("thumb".utf8).write(to: library.thumbURL(1))

        library.removePreviews(of: [1, 7])

        XCTAssertFalse(exists(preview("1.jpg")))
        XCTAssertFalse(exists(preview("1.mid.jpg")))
        XCTAssertTrue(exists(preview("2.jpg")))
        XCTAssertTrue(exists(preview("2.mid.jpg")))
        XCTAssertTrue(exists(library.thumbURL(1)), "thumbnails are not previews")
    }

    func testEmptyingKeepsTheFolder() throws {
        for name in ["1.jpg", "1.mid.jpg", "2.jpg"] { try write(name) }

        library.removeAllPreviews()

        XCTAssertEqual(try fm.contentsOfDirectory(atPath: library.previewsDir.path), [])
        XCTAssertTrue(exists(library.previewsDir), "the next preview needs the folder")
    }

    func testOnlyPreviewsOlderThanSevenDaysAreSwept() throws {
        let now = Date(), day: TimeInterval = 24 * 3600
        XCTAssertEqual(Library.previewMaxAge, 7 * day)
        try write("1.jpg", age: 8 * day, now: now)
        try write("2.mid.jpg", age: 7 * day + 1, now: now)
        try write("3.jpg", age: 6 * day + 23 * 3600, now: now)

        XCTAssertEqual(Library.removePreviews(in: library.previewsDir, olderThan: Library.previewMaxAge, now: now), 2)

        XCTAssertFalse(exists(preview("1.jpg")))
        XCTAssertFalse(exists(preview("2.mid.jpg")))
        XCTAssertTrue(exists(preview("3.jpg")), "not yet 7 days old")
        XCTAssertEqual(Library.removePreviews(in: base.appendingPathComponent("nowhere"), olderThan: Library.previewMaxAge, now: now), 0)
    }

    func testPreviewsDirFollowsPreviewsRoot() {
        let dir = base.appendingPathComponent("libs/one")
        XCTAssertEqual(Library.previewsDir(forLibraryAt: dir).path, dir.appendingPathComponent("previews").path)
        Library.previewsRoot = base.appendingPathComponent("caches/Previews")
        XCTAssertEqual(Library.previewsDir(forLibraryAt: dir).path, base.appendingPathComponent("caches/Previews/one").path)
    }
}
