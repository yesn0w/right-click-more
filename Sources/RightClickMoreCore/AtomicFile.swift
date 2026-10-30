import Foundation
import Darwin

public enum AtomicFile {
    public static func decode<T: Decodable>(_ type: T.Type, at url: URL) throws -> T {
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= 1_048_576 else { throw AppFailure(.invalidRequest, "本地记录超过允许大小。") }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(type, from: Data(contentsOf: url))
    }

    public static func save<T: Encodable>(_ value: T, at url: URL, replacing: Bool = true) throws {
        // Use a fresh encoder: multiple extension instances and test workers may write concurrently.
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        try write(encoder.encode(value), at: url, replacing: replacing)
    }

    public static func write(_ data: Data, at url: URL, replacing: Bool = true) throws {
        let parent = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        let temporary = parent.appendingPathComponent(".\(UUID().uuidString).tmp")
        let descriptor = open(temporary.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { throw posixFailure() }
        var descriptorOpen = true
        defer {
            if descriptorOpen { close(descriptor) }
            unlink(temporary.path)
        }
        try writeAll(data, to: descriptor)
        guard fsync(descriptor) == 0 else { throw posixFailure() }
        guard close(descriptor) == 0 else { descriptorOpen = false; throw posixFailure() }
        descriptorOpen = false
        let flags: UInt32 = replacing ? 0 : UInt32(RENAME_EXCL)
        guard renamex_np(temporary.path, url.path, flags) == 0 else { throw posixFailure() }
    }

    public static func writeAll(_ data: Data, to descriptor: Int32) throws {
        try data.withUnsafeBytes { buffer in
            guard let base = buffer.baseAddress else { return }
            var offset = 0
            while offset < buffer.count {
                let count = Darwin.write(descriptor, base.advanced(by: offset), buffer.count - offset)
                if count < 0, errno == EINTR { continue }
                guard count > 0 else { throw posixFailure() }
                offset += count
            }
        }
    }

    public static func posixFailure(_ code: Int32 = errno) -> NSError {
        NSError(domain: NSPOSIXErrorDomain, code: Int(code))
    }
}
