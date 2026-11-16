import Foundation
import Darwin

public enum NodeKind { case file, directory, package, symbolicLink, alias }
public protocol MetadataReading {
    func kind(of url: URL) throws -> NodeKind
}

public struct FileMetadataReader: MetadataReading {
    public init() {}
    public func kind(of url: URL) throws -> NodeKind {
        var info = stat()
        guard lstat(url.path, &info) == 0 else {
            throw AtomicFile.posixFailure()
        }
        if (info.st_mode & S_IFMT) == S_IFLNK { return .symbolicLink }
        let values = try url.resourceValues(forKeys: [.isAliasFileKey, .isPackageKey, .isDirectoryKey])
        if values.isAliasFile == true { return .alias }
        if values.isPackage == true { return .package }
        if values.isDirectory == true { return .directory }
        if (info.st_mode & S_IFMT) == S_IFREG { return .file }
        throw AppFailure(.unsupportedContext, "S0 仅处理普通文件和文件夹。")
    }
}

public enum ContextResolver {
    // macOS 15.7 Finder may report the containing folder as targetedURL for an item menu.
    // In that form, selectedItemURLs describes the menu's item selection, not another window.
    public static func capture(kind: MenuKind, targetedURL: URL?, selectedURLs: [URL]) throws -> FinderContextSnapshot {
        guard kind == .items, let targetedURL else {
            return FinderContextSnapshot(kind: kind, targetedURL: targetedURL, selectedURLs: selectedURLs)
        }
        let raw = targetedURL.standardizedFileURL
        let selected = selectedURLs.map(\.standardizedFileURL)
        if !selected.isEmpty, selected.allSatisfy({ $0.deletingLastPathComponent().standardizedFileURL == raw }) {
            guard selected.count == 1 else {
                throw AppFailure(.unsupportedContext, "S0 暂不提供多选操作。")
            }
            return FinderContextSnapshot(kind: kind, targetedURL: selected[0], selectedURLs: selectedURLs)
        }
        return FinderContextSnapshot(kind: kind, targetedURL: targetedURL, selectedURLs: selectedURLs)
    }

    public static func contains(_ item: URL, in root: URL) -> Bool {
        guard item.isFileURL, root.isFileURL else { return false }
        let itemParts = item.standardizedFileURL.pathComponents
        let rootParts = root.standardizedFileURL.pathComponents
        return itemParts.count >= rootParts.count && Array(itemParts.prefix(rootParts.count)) == rootParts
    }

    // Pure capture rules: never fall back to another selected item or a global Finder location.
    public static func selectedTarget(_ snapshot: FinderContextSnapshot) throws -> URL {
        guard let target = snapshot.targetedURL, target.isFileURL,
              target.host == nil || target.host == "" || target.host == "localhost" else {
            throw AppFailure(.unsupportedContext, "无法确认此 Finder 上下文的实际目标。")
        }
        let normalized = target.standardizedFileURL
        if snapshot.kind == .items, snapshot.selectedURLs.count > 1,
           snapshot.selectedURLs.contains(where: { $0.standardizedFileURL == normalized }) {
            throw AppFailure(.unsupportedContext, "S0 暂不提供多选操作。")
        }
        return normalized
    }

    public static func resolve(_ snapshot: FinderContextSnapshot, action: ActionKind, root: URL,
                               metadata: MetadataReading = FileMetadataReader()) throws -> URL {
        let target = try selectedTarget(snapshot)
        guard contains(target, in: root) else {
            throw AppFailure(.outsideScope, "目标不在当前操作范围内。")
        }
        let kind = try metadata.kind(of: target)
        if snapshot.kind == .container {
            guard kind == .directory else {
                throw AppFailure(.unsupportedContext, "空白处操作必须对应普通文件夹。")
            }
            return target
        }
        if action == .copyFullPath { return target }
        let destination: URL
        switch kind {
        case .directory: destination = target
        case .file, .package: destination = target.deletingLastPathComponent()
        case .symbolicLink, .alias:
            throw AppFailure(.unsupportedContext, "S0 不通过符号链接或替身创建文件、打开终端。")
        }
        guard contains(destination, in: root) else {
            throw AppFailure(.outsideScope, "操作目录超出当前操作范围。")
        }
        return destination
    }
}

public enum ScopePolicy {
    public static let startupDisk = URL(fileURLWithPath: "/", isDirectory: true)

    public static var actualHome: URL {
        if let directory = getpwuid(getuid())?.pointee.pw_dir {
            return URL(fileURLWithPath: String(cString: directory), isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }

    public static func validateRoot(_ url: URL) throws {
        guard url.isFileURL, url.host == nil || url.host == "" || url.host == "localhost" else {
            throw AppFailure(.outsideScope, "请选择内置本地磁盘目录。")
        }
        guard try FileMetadataReader().kind(of: url) == .directory else {
            throw AppFailure(.unsupportedContext, "请选择内置磁盘根目录或普通文件夹。")
        }
        // The grant may cover /; each action is still checked against the exclusions below.
        try validateLocation(url)
        try rejectSymlinkAncestors(of: url)
    }

    public static func isExcludedPath(_ url: URL) -> Bool {
        let target = url.standardizedFileURL
        guard target.isFileURL, target.host == nil || target.host == "" || target.host == "localhost" else { return true }
        let forbidden = ["/System", "/Library", "/usr", "/bin", "/sbin", "/dev", "/Volumes",
                         "/private", "/etc", "/var", "/tmp", "/Network", "/cores"]
            .map { URL(fileURLWithPath: $0) }
        if forbidden.contains(where: { ContextResolver.contains(target, in: $0) }) { return true }
        let parts = target.pathComponents
        if parts.contains(where: { [".Trash", ".Trashes", ".Spotlight-V100", ".fseventsd"].contains($0) }) { return true }
        // Root authorization must not expose another user's Library or known sync locations either.
        if parts.count >= 4, parts[1] == "Users" {
            let name = parts[3]
            if ["Library", "Dropbox", "Google Drive", "OneDrive", "BaiduNetdisk", "百度网盘", "阿里云盘"].contains(name)
                || name.hasPrefix("OneDrive - ") || name.hasPrefix("Dropbox (") { return true }
        }
        return false
    }

    public static func validateLocation(_ url: URL) throws {
        let target = url.standardizedFileURL
        guard !isExcludedPath(target) else {
            throw AppFailure(.outsideScope, "该位置不在支持范围内。仅支持内置磁盘上的普通本地目录。")
        }
        let values = try target.resourceValues(forKeys: [.volumeIsInternalKey, .volumeIsLocalKey, .isUbiquitousItemKey])
        guard values.volumeIsInternal == true, values.volumeIsLocal == true, values.isUbiquitousItem != true else {
            throw AppFailure(.outsideScope, "不支持云盘、外接盘或网络盘位置。")
        }
    }

    public static func validateActionTarget(_ url: URL, action: ActionKind) throws {
        // Inspect the item itself first: checking only its parent would allow copying the
        // path of excluded roots such as /System, /Volumes or ~/Library.
        guard !isExcludedPath(url) else {
            throw AppFailure(.outsideScope, "该位置不在支持范围内。")
        }
        let inspected = action == .copyFullPath ? url.deletingLastPathComponent() : url
        try validateLocation(inspected)
        try rejectSymlinkAncestors(of: inspected)
        if action == .copyFullPath {
            switch try FileMetadataReader().kind(of: url) {
            case .symbolicLink: break // Copy the link itself; never inspect its destination.
            default: try validateLocation(url) // Includes mounts at nonstandard paths and ubiquitous items.
            }
        }
    }

    public static func rejectSymlinkAncestors(of url: URL) throws {
        var path = URL(fileURLWithPath: "/", isDirectory: true)
        for component in url.standardizedFileURL.pathComponents.dropFirst() {
            path.appendPathComponent(component)
            var info = stat()
            guard lstat(path.path, &info) == 0 else {
                throw AtomicFile.posixFailure()
            }
            guard (info.st_mode & S_IFMT) != S_IFLNK else {
                throw AppFailure(.outsideScope, "目录路径经过符号链接，S0 不执行此操作。")
            }
        }
    }
}
