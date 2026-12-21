import Foundation

/// Previews are JPEGs made the first time a photo is shown large: `<id>.mid.jpg` and `<id>.jpg`.
/// Each is close to a megabyte, so they are deleted when they are no longer needed: when a group is
/// marked reviewed, when the folder is cleaned up, and when they are more than 7 days old. One that
/// is asked for again is made again.
extension Library {
    /// How long a preview is kept, counted from when it was written.
    public static let previewMaxAge: TimeInterval = 7 * 24 * 3600

    /// Where the previews of the library in `dir` are kept: the rule behind `previewsDir`, usable
    /// without opening the library.
    public static func previewsDir(forLibraryAt dir: URL) -> URL {
        previewsRoot?.appendingPathComponent(dir.lastPathComponent) ?? dir.appendingPathComponent("previews")
    }

    /// Deletes both sizes of each photo's preview. A missing file is fine.
    public func removePreviews(of ids: [Int64]) {
        for id in ids {
            for name in ["\(id).jpg", "\(id).mid.jpg"] {
                try? FileManager.default.removeItem(at: previewsDir.appendingPathComponent(name))
            }
        }
    }

    /// Deletes every preview of this library. The folder stays: the next preview is written into it.
    public func removeAllPreviews() {
        let files = (try? FileManager.default.contentsOfDirectory(at: previewsDir, includingPropertiesForKeys: nil)) ?? []
        for file in files { try? FileManager.default.removeItem(at: file) }
    }

    /// Deletes the files in `dir` last written more than `age` before `now`. Returns how many went.
    @discardableResult
    public static func removePreviews(in dir: URL, olderThan age: TimeInterval, now: Date = Date()) -> Int {
        let keys: [URLResourceKey] = [.contentModificationDateKey, .isRegularFileKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: keys)) ?? []
        let limit = now.addingTimeInterval(-age)
        var removed = 0
        for file in files {
            guard let v = try? file.resourceValues(forKeys: Set(keys)), v.isRegularFile == true,
                  let written = v.contentModificationDate, written < limit else { continue }
            if (try? FileManager.default.removeItem(at: file)) != nil { removed += 1 }
        }
        return removed
    }
}
