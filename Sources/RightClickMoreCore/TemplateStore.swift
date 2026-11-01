import Foundation
import CryptoKit
import Darwin

public struct PreparedTemplate: Sendable {
    fileprivate let payload: CreationPayload
    fileprivate let fileType: CreationFileType
    fileprivate let sha256: String
}

public final class TemplateStore: @unchecked Sendable {
    public let resources: URL
    private let shared: SharedStore
    public init(shared: SharedStore) throws {
        self.shared = shared
        resources = shared.root.appendingPathComponent("templates", isDirectory: true)
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        try ScopePolicy.rejectSymlinkAncestors(of: resources)
    }
    public func resourceURL(_ binding: TemplateBinding, type: CreationFileType) -> URL {
        resources.appendingPathComponent("\(binding.resourceID.uuidString).\(type.fileExtension)")
    }
    public static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
    public static func readFile(_ url: URL) throws -> Data {
        let descriptor = open(url.path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC)
        guard descriptor >= 0 else { throw AppFailure(.templateInvalid, "模板不存在或无法读取，请重新上传或移除模板。") }
        defer { close(descriptor) }
        var info = stat()
        guard fstat(descriptor, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG,
              info.st_size <= OfficePackage.maximumSize else {
            throw AppFailure(.templateInvalid, "请选择不超过 20 MiB 的普通模板文件。")
        }
        var result = Data()
        var buffer = [UInt8](repeating: 0, count: 65_536)
        while true {
            let count = read(descriptor, &buffer, buffer.count)
            if count < 0 { if errno == EINTR { continue }; throw AtomicFile.posixFailure() }
            if count == 0 { break }
            guard result.count <= OfficePackage.maximumSize - count else {
                throw AppFailure(.templateInvalid, "模板不能超过 20 MiB。")
            }
            result.append(contentsOf: buffer.prefix(count))
        }
        return result
    }
    public static func prepareUpload(_ url: URL, type: CreationFileType) throws -> PreparedTemplate {
        guard url.pathExtension.lowercased() == type.fileExtension else {
            throw AppFailure(.templateInvalid, "请选择 .\(type.fileExtension) 格式的模板。")
        }
        let name = try TemplateName.stem(url.lastPathComponent, type: type)
        let data = try readFile(url)
        try OfficePackage.validate(data, type: type)
        return PreparedTemplate(payload: CreationPayload(fileName: "\(name).\(type.fileExtension)", data: data), fileType: type, sha256: digest(data))
    }
    public func payload(for selection: CreationSelection, configuration: MenuConfiguration) throws -> CreationPayload {
        let type = selection.fileType
        let slot = configuration.slot(for: type)
        if selection.mode == .blank || slot.binding == nil {
            if selection.mode == .template, selection.templateRevision != slot.revision {
                throw AppFailure(.templateChanged, "模板已更新，请重新打开右键菜单。")
            }
            return CreationPayload(fileName: type.defaultFileName, data: try DefaultFileContents.data(for: type))
        }
        guard slot.revision == selection.templateRevision, let binding = slot.binding else {
            throw AppFailure(.templateChanged, "模板已更新，请重新打开右键菜单。")
        }
        let data = try Self.readFile(resourceURL(binding, type: type))
        guard Self.digest(data) == binding.sha256 else {
            throw AppFailure(.templateInvalid, "模板已损坏，请重新上传或移除模板。")
        }
        try OfficePackage.validate(data, type: type)
        return CreationPayload(fileName: "\(binding.name).\(type.fileExtension)", data: data)
    }
    /// Call on the main app's serialized writer after background preparation finishes.
    @discardableResult public func install(_ payload: CreationPayload, type: CreationFileType,
                                           expectedRevision: Int, beforeCommit: () throws -> Void = {}) throws -> MenuConfiguration {
        try OfficePackage.validate(payload.data, type: type)
        return try install(PreparedTemplate(payload: payload, fileType: type, sha256: Self.digest(payload.data)), type: type,
                           expectedRevision: expectedRevision, beforeCommit: beforeCommit)
    }
    @discardableResult public func install(_ prepared: PreparedTemplate, type: CreationFileType,
                                           expectedRevision: Int, beforeCommit: () throws -> Void = {}) throws -> MenuConfiguration {
        guard prepared.fileType == type else { throw AppFailure(.templateInvalid, "上传的模板类型已改变，请重试。") }
        let payload = prepared.payload
        let name = try TemplateName.stem(payload.fileName, type: type)
        let binding = TemplateBinding(resourceID: UUID(), name: name, sha256: prepared.sha256)
        let url = resourceURL(binding, type: type)
        try AtomicFile.write(payload.data, at: url, replacing: false)
        do {
            try beforeCommit()
            return try update(type, expectedRevision: expectedRevision) { $0.binding = binding }
        } catch { try? FileManager.default.removeItem(at: url); throw error }
    }
    @discardableResult public func remove(_ type: CreationFileType) throws -> MenuConfiguration {
        let current = try shared.menuConfiguration()
        guard current.slot(for: type).binding != nil else { return current }
        return try update(type, expectedRevision: current.slot(for: type).revision) { $0.binding = nil }
    }
    @discardableResult public func rename(_ type: CreationFileType, to name: String) throws -> MenuConfiguration {
        let stem = try TemplateName.stem(name, type: type)
        let current = try shared.menuConfiguration()
        guard current.slot(for: type).binding != nil else { throw AppFailure(.templateInvalid, "请先上传模板。") }
        return try update(type, expectedRevision: current.slot(for: type).revision) { $0.binding?.name = stem }
    }
    private func update(_ type: CreationFileType, expectedRevision: Int,
                        _ change: (inout TemplateSlot) -> Void) throws -> MenuConfiguration {
        let current = try shared.menuConfiguration()
        var slots = current.templates
        guard let index = slots.firstIndex(where: { $0.fileType == type }),
              slots[index].revision == expectedRevision, slots[index].revision < Int.max else {
            throw AppFailure(.templateChanged, "模板已更新，请重新打开设置后重试。")
        }
        change(&slots[index])
        slots[index].revision += 1
        return try shared.saveMenuSnapshot(preferences: current.preferences, templates: slots)
    }
    public func hasResource(_ binding: TemplateBinding, type: CreationFileType) -> Bool {
        var info = stat()
        return lstat(resourceURL(binding, type: type).path, &info) == 0 && (info.st_mode & S_IFMT) == S_IFREG
    }
    public func prune(now: Date = Date()) throws {
        let current = try shared.menuConfiguration()
        let backup = try? AtomicFile.decode(MenuConfiguration.self, at: shared.root.appendingPathComponent("menu.previous.json"))
        let ids = Set((current.templates + (backup?.templates ?? [])).compactMap { $0.binding?.resourceID })
        for url in try FileManager.default.contentsOfDirectory(at: resources, includingPropertiesForKeys: [.creationDateKey]) {
            guard let id = UUID(uuidString: url.deletingPathExtension().lastPathComponent), !ids.contains(id),
                  let date = try url.resourceValues(forKeys: [.creationDateKey]).creationDate,
                  now.timeIntervalSince(date) > 7 * 86_400 else { continue }
            var info = stat()
            if lstat(url.path, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG { try? FileManager.default.removeItem(at: url) }
        }
    }
}

public final class TemplateViewStore: @unchecked Sendable {
    public let root: URL
    public init(root: URL) throws {
        self.root = root
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try ScopePolicy.rejectSymlinkAncestors(of: root)
    }
    public func make(_ payload: CreationPayload) throws -> URL {
        try TemplateName.validate(payload.fileName)
        let directory = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let file = directory.appendingPathComponent(payload.fileName)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false,
                                                   attributes: [.posixPermissions: 0o700])
            try AtomicFile.write(payload.data, at: file, replacing: false)
            guard chmod(file.path, 0o444) == 0, chflags(file.path, UInt32(UF_IMMUTABLE)) == 0,
                  chmod(directory.path, 0o500) == 0 else { throw AtomicFile.posixFailure() }
            var info = stat()
            var parent = stat()
            guard lstat(file.path, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG,
                  info.st_mode & 0o222 == 0, info.st_flags & UInt32(UF_IMMUTABLE) != 0,
                  lstat(directory.path, &parent) == 0, parent.st_mode & 0o222 == 0 else {
                throw AppFailure(.templateView, "无法确认查看副本的只读保护，已停止打开。")
            }
            return file
        } catch {
            try? remove(directory)
            throw AppFailure(.templateView, "无法创建或保护只读查看副本，未打开模板。")
        }
    }
    public func prune(now: Date = Date()) throws {
        for directory in try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.creationDateKey]) {
            guard UUID(uuidString: directory.lastPathComponent) != nil else { continue }
            var info = stat()
            guard lstat(directory.path, &info) == 0, (info.st_mode & S_IFMT) == S_IFDIR,
                  let date = try? directory.resourceValues(forKeys: [.creationDateKey]).creationDate,
                  now.timeIntervalSince(date) > 7 * 86_400 else { continue }
            try? remove(directory)
        }
    }
    private func remove(_ directory: URL) throws {
        var info = stat()
        guard UUID(uuidString: directory.lastPathComponent) != nil,
              directory.deletingLastPathComponent().standardizedFileURL == root.standardizedFileURL,
              lstat(directory.path, &info) == 0, (info.st_mode & S_IFMT) == S_IFDIR else {
            throw AppFailure(.templateView, "查看副本位置无效。")
        }
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        for file in files {
            var child = stat()
            guard lstat(file.path, &child) == 0, (child.st_mode & S_IFMT) == S_IFREG else {
                throw AppFailure(.templateView, "查看副本结构已变化，暂不清理。")
            }
        }
        guard chmod(directory.path, 0o700) == 0 else { throw AtomicFile.posixFailure() }
        for file in files {
            guard chflags(file.path, 0) == 0 else { throw AtomicFile.posixFailure() }
            try FileManager.default.removeItem(at: file)
        }
        try FileManager.default.removeItem(at: directory)
    }
}
