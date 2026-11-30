import Foundation
import SQLite3

/// The per-project folder of SQLite files. The terminal (`sqlite3 name.db`,
/// `cargo run --database`, `cargo serve --database`) and the database browser
/// resolve names through this type, so both always see the same files.
enum ProjectDatabaseDirectory {
    struct Entry: Identifiable, Hashable, Sendable {
        let name: String
        let url: URL
        let byteCount: Int64
        var id: String { name }
    }

    static let maximumNameLength = 80
    static let nameRule = "Use a database name such as tasks.db, without directories."
    private static let namePattern = "^[A-Za-z0-9_-]+(?:\\.(?:db|sqlite))?$"
    private static let sidecarSuffixes = ["-journal", "-wal", "-shm"]

    /// Letters, digits, `_` and `-`, optionally ending in `.db` or `.sqlite`.
    static func isValidName(_ name: String) -> Bool {
        !name.isEmpty && name.utf8.count <= maximumNameLength
            && name.range(of: namePattern, options: .regularExpression) != nil
    }

    static func validatedName(_ name: String) throws -> String {
        guard isValidName(name) else { throw ProjectWorkflowFailure(nameRule) }
        return name
    }

    /// A name typed in New Database: surrounding spaces are dropped and a bare
    /// name such as `tasks` becomes `tasks.db`, which `sqlite3 tasks.db` opens.
    static func newDatabaseName(_ raw: String) throws -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return try validatedName(trimmed.contains(".") ? trimmed : trimmed + ".db")
    }

    /// `Application Support/Crabrix/TerminalDatabases`.
    static func defaultBase() throws -> URL {
        try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: true).appending(path: "Crabrix/TerminalDatabases")
    }

    static func root(projectID: UUID, base: URL? = nil) throws -> URL {
        try (base ?? defaultBase()).appending(path: projectID.uuidString)
    }

    /// The file for `name`, creating the project folder when asked to.
    static func url(projectID: UUID, name: String, base: URL? = nil, createDirectory: Bool = true) throws -> URL {
        let name = try validatedName(name)
        let root = try root(projectID: projectID, base: base)
        if createDirectory { try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true) }
        return root.appending(path: name)
    }

    /// Database files of a project, sorted by name. Journals and other files
    /// whose names the terminal would not accept are left out.
    static func list(projectID: UUID, base: URL? = nil) -> [Entry] {
        guard let root = try? root(projectID: projectID, base: base),
              let urls = try? FileManager.default.contentsOfDirectory(
                at: root, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey]) else { return [] }
        return urls.compactMap { url -> Entry? in
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard values?.isRegularFile == true, isValidName(url.lastPathComponent) else { return nil }
            return Entry(name: url.lastPathComponent, url: url, byteCount: Int64(values?.fileSize ?? 0))
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Creates an empty SQLite file; an existing database is never replaced.
    @discardableResult
    static func create(projectID: UUID, name: String, base: URL? = nil) throws -> Entry {
        let url = try url(projectID: projectID, name: name, base: base)
        guard !FileManager.default.fileExists(atPath: url.path) else {
            throw ProjectWorkflowFailure("\(url.lastPathComponent) already exists.")
        }
        var handle: OpaquePointer?
        let status = sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil)
        guard status == SQLITE_OK else {
            let message = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "Cannot create database."
            sqlite3_close(handle)
            throw ProjectWorkflowFailure(message)
        }
        // Writing the header makes the file a real database rather than an
        // empty placeholder, in the journal mode the terminal uses.
        sqlite3_exec(handle, "PRAGMA journal_mode=DELETE; PRAGMA user_version=0; VACUUM;", nil, nil, nil)
        sqlite3_close(handle)
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
        return Entry(name: url.lastPathComponent, url: url, byteCount: Int64(size))
    }

    /// Deletes a database together with its journal files.
    static func delete(projectID: UUID, name: String, base: URL? = nil) throws {
        let url = try url(projectID: projectID, name: name, base: base, createDirectory: false)
        for path in [url.path] + sidecarSuffixes.map({ url.path + $0 })
        where FileManager.default.fileExists(atPath: path) {
            try FileManager.default.removeItem(atPath: path)
        }
    }

    /// Deletes every database of a project, as when the project is deleted.
    static func removeAll(projectID: UUID, base: URL? = nil) throws {
        let root: URL
        if let base { root = base.appending(path: projectID.uuidString) } else {
            guard let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
            root = support.appending(path: "Crabrix/TerminalDatabases/" + projectID.uuidString)
        }
        if FileManager.default.fileExists(atPath: root.path) { try FileManager.default.removeItem(at: root) }
    }
}
