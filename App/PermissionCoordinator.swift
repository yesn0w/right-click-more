import Foundation
import AppKit
import RightClickMoreCore

struct SavedGrant: Codable {
    let grant: DirectoryGrant
    let revision: Int
    let bookmark: Data
}

final class PermissionCoordinator {
    private let file: URL
    private let shared: SharedStore

    init(shared: SharedStore, bookmarkFile: URL? = nil) throws {
        self.shared = shared
        if let bookmarkFile {
            file = bookmarkFile
        } else {
            let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                      appropriateFor: nil, create: true)
            file = support.appendingPathComponent("RightClickMore/grant.json")
        }
    }

    func authorize(_ selectedURL: URL) throws {
        let accessing = selectedURL.startAccessingSecurityScopedResource()
        defer { if accessing { selectedURL.stopAccessingSecurityScopedResource() } }
        try ScopePolicy.validateRoot(selectedURL)
        let configuration = try shared.configuration()
        let grant = DirectoryGrant(rootURL: selectedURL)
        let bookmark = try selectedURL.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil,
                                                   relativeTo: nil)
        let record = SavedGrant(grant: grant, revision: configuration.revision + 1, bookmark: bookmark)
        let previous = try? Data(contentsOf: file)
        try AtomicFile.save(record, at: file)
        do {
            try shared.saveConfiguration(ScopeConfiguration(revision: record.revision, grant: grant))
        } catch {
            if let previous { try? AtomicFile.write(previous, at: file) }
            else { try? FileManager.default.removeItem(at: file) }
            throw error
        }
    }

    func revoke() throws {
        let configuration = try shared.configuration()
        try shared.saveConfiguration(ScopeConfiguration(revision: configuration.revision + 1, grant: nil))
        try? FileManager.default.removeItem(at: file)
    }

    func withAccess<T>(configuration: ScopeConfiguration, _ body: (URL) throws -> T) throws -> T {
        let root = try startAccess(configuration: configuration)
        defer { root.stopAccessingSecurityScopedResource() }
        return try body(root)
    }

    func startAccess(configuration: ScopeConfiguration) throws -> URL {
        guard let expected = configuration.grant,
              let record = try? AtomicFile.decode(SavedGrant.self, at: file),
              record.grant.id == expected.id, record.revision == configuration.revision else {
            throw AppFailure(.permission, "尚未授权，或授权记录失效。请在主应用重新授权根目录 /。")
        }
        var stale = false
        let root: URL
        do {
            root = try URL(resolvingBookmarkData: record.bookmark,
                           options: [.withSecurityScope, .withoutUI], relativeTo: nil, bookmarkDataIsStale: &stale)
        } catch {
            throw AppFailure(.permission, "目录授权无法恢复，请重新选择目录。")
        }
        guard !stale, root.standardizedFileURL == expected.rootURL.standardizedFileURL,
              root.startAccessingSecurityScopedResource() else {
            throw AppFailure(.permission, "目录授权已失效或目录已移动，请重新选择。")
        }
        do {
            try ScopePolicy.validateRoot(root)
            return root
        } catch {
            root.stopAccessingSecurityScopedResource()
            throw error
        }
    }
}
