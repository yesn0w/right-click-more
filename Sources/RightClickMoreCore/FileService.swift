import Foundation
import Darwin

public enum FileService {
    public static let markdown = Data("# 标题\n".utf8)

    public static func createMarkdown(in directory: URL, root: URL, requestID: UUID,
                                      beforeCommit: (URL) throws -> Void = { _ in }) throws -> URL {
        try create(.markdown, in: directory, root: root, requestID: requestID, beforeCommit: beforeCommit)
    }

    public static func create(_ type: BuiltinFileType, in directory: URL, root: URL, requestID: UUID,
                              beforeCommit: (URL) throws -> Void = { _ in }) throws -> URL {
        try create(CreationPayload(fileName: type.defaultFileName, data: type.content), in: directory,
                   root: root, requestID: requestID, beforeCommit: beforeCommit)
    }

    public static func create(_ payload: CreationPayload, in directory: URL, root: URL, requestID: UUID,
                              beforeCommit: (URL) throws -> Void = { _ in }) throws -> URL {
        try TemplateName.validate(payload.fileName)
        guard ContextResolver.contains(directory, in: root) else {
            throw AppFailure(.outsideScope, "创建目录超出当前授权范围。")
        }
        try ScopePolicy.rejectSymlinkAncestors(of: root)
        let rootFD = open(root.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard rootFD >= 0 else { throw AtomicFile.posixFailure() }
        defer { close(rootFD) }
        var directoryFD = dup(rootFD)
        guard directoryFD >= 0 else { throw AtomicFile.posixFailure() }
        defer { close(directoryFD) }
        let relative = directory.standardizedFileURL.pathComponents.dropFirst(root.standardizedFileURL.pathComponents.count)
        for component in relative {
            let next = openat(directoryFD, component, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            guard next >= 0 else { throw AtomicFile.posixFailure() }
            close(directoryFD)
            directoryFD = next
        }

        let stagingName = ".rightclickmore-\(requestID.uuidString).tmp"
        let stagingFD = openat(directoryFD, stagingName, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o644)
        guard stagingFD >= 0 else { throw AtomicFile.posixFailure() }
        var stagingOpen = true
        defer {
            if stagingOpen { close(stagingFD) }
            unlinkat(directoryFD, stagingName, 0)
        }
        try AtomicFile.writeAll(payload.data, to: stagingFD)
        guard fsync(stagingFD) == 0 else { throw AtomicFile.posixFailure() }
        guard close(stagingFD) == 0 else { stagingOpen = false; throw AtomicFile.posixFailure() }
        stagingOpen = false

        let path = payload.fileName as NSString
        let stem = path.deletingPathExtension
        let suffix = path.pathExtension
        for number in 1...100_000 {
            let name = number == 1 ? payload.fileName : "\(stem) \(number)" + (suffix.isEmpty ? "" : ".\(suffix)")
            let destination = directory.appendingPathComponent(name)
            try beforeCommit(destination)
            // Commit the complete file without replacing any existing destination, including symlinks.
            if renameatx_np(directoryFD, stagingName, directoryFD, name, UInt32(RENAME_EXCL)) == 0 {
                return destination
            }
            if errno == EEXIST { continue }
            throw AtomicFile.posixFailure()
        }
        throw AppFailure(.io, "同名文件过多，请整理目录后重试。")
    }
}
