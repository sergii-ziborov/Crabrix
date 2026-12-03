import Foundation
import SQLite3

/// Pragmas the browser may run: they read schema information or check the file.
/// Extension loading stays off (SQLite's default) and `load_extension` is denied.
private let browserReadablePragmas: Set<String> = [
    "table_info", "table_xinfo", "table_list", "index_list", "index_info", "index_xinfo",
    "foreign_key_list", "foreign_key_check", "integrity_check", "quick_check",
    "user_version", "schema_version", "page_count", "page_size", "freelist_count", "encoding",
]

/// The database browser's own connection to a project database. It is opened
/// for one operation and closed again, so it never holds a lock or an open
/// transaction while the terminal (`sqlite3`, `cargo run --database`) uses the
/// same file; a busy timeout waits out a terminal statement in progress.
///
/// The browser is trusted to read and write the file, but the connection still
/// cannot reach other files (no ATTACH, no extensions, no file functions) and
/// only runs read-only schema pragmas.
final class SQLiteBrowserConnection {
    static let busyTimeoutMilliseconds: Int32 = 2000
    static let pageSize = 100
    static let maximumRows = 1000
    static let timeLimit: TimeInterval = 5
    /// The terminal caps databases at 2048 pages; the browser keeps the same cap.
    static let maximumPageCount = 2048

    private var handle: OpaquePointer?
    private var deadline = Date.distantFuture
    let url: URL

    init(url: URL) throws {
        self.url = url
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_NOFOLLOW | SQLITE_OPEN_FULLMUTEX
        guard sqlite3_open_v2(Self.openablePath(url), &handle, flags, nil) == SQLITE_OK else {
            let message = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "Cannot open database."
            sqlite3_close(handle); handle = nil
            throw SQLiteBrowserFailure(message)
        }
        sqlite3_busy_timeout(handle, Self.busyTimeoutMilliseconds)
        sqlite3_limit(handle, SQLITE_LIMIT_ATTACHED, 0)
        sqlite3_exec(handle, "PRAGMA foreign_keys=ON; PRAGMA trusted_schema=OFF; PRAGMA max_page_count=\(Self.maximumPageCount);", nil, nil, nil)
        Self.harden(handle)
    }

    deinit { sqlite3_close(handle) }

    /// The path handed to SQLite: the folder made canonical, the file name kept.
    ///
    /// SQLITE_OPEN_NOFOLLOW refuses a symbolic link anywhere in the path, and on
    /// iPhone the app's container lives under `/var`, which links to
    /// `/private/var`; every database failed with "unable to open database
    /// file" there (the simulator's paths have no link, so tests passed). The
    /// folder is resolved with realpath(3) — Foundation's resolvingSymlinksInPath
    /// strips `/private` again — while the file itself must still not be a link.
    static func openablePath(_ url: URL) -> String {
        let folder = url.deletingLastPathComponent().path
        guard let resolved = realpath(folder, nil) else { return url.path }
        defer { free(resolved) }
        return URL(fileURLWithPath: String(cString: resolved), isDirectory: true)
            .appending(path: url.lastPathComponent).path
    }

    /// Opens `url`, runs `body` and closes the connection again.
    static func with<T>(_ url: URL, _ body: (SQLiteBrowserConnection) throws -> T) throws -> T {
        try body(SQLiteBrowserConnection(url: url))
    }

    static func quote(_ name: String) -> String {
        "\"" + name.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func harden(_ handle: OpaquePointer?) {
        sqlite3_set_authorizer(handle, { _, action, first, second, _, _ in
            switch action {
            case SQLITE_ATTACH, SQLITE_DETACH:
                return SQLITE_DENY
            case SQLITE_PRAGMA:
                // Reading schema information is allowed; changing settings is not.
                guard let first else { return SQLITE_DENY }
                let name = String(cString: first).lowercased()
                let isInfo = name.hasSuffix("_info") || name.hasSuffix("_xinfo") || name.hasSuffix("_list")
                    || name.hasSuffix("_check")
                return browserReadablePragmas.contains(name) && (second == nil || isInfo) ? SQLITE_OK : SQLITE_DENY
            case SQLITE_FUNCTION:
                guard let raw = second ?? first else { return SQLITE_OK }
                let function = String(cString: raw).lowercased()
                return ["load_extension", "readfile", "writefile", "edit", "fts3_tokenizer"].contains(function)
                    ? SQLITE_DENY : SQLITE_OK
            default:
                return SQLITE_OK
            }
        }, nil)
    }

    /// Runs every statement in `sql`. The result holds the rows of the last
    /// statement that returned columns, at most `limit` of them, and the number
    /// of rows all statements changed.
    func execute(_ sql: String, bindings: [SQLiteValue] = [], limit: Int = maximumRows) throws -> SQLiteResult {
        guard let handle else { throw SQLiteBrowserFailure("The database is closed.") }
        guard !sql.contains("\0") else { throw SQLiteBrowserFailure("SQL cannot contain NUL characters.") }
        var result = SQLiteResult()
        let before = sqlite3_total_changes64(handle)
        deadline = Date().addingTimeInterval(Self.timeLimit)
        sqlite3_progress_handler(handle, 1000, { raw in
            guard let raw else { return 1 }
            let owner = Unmanaged<SQLiteBrowserConnection>.fromOpaque(raw).takeUnretainedValue()
            return Date() > owner.deadline ? 1 : 0
        }, Unmanaged.passUnretained(self).toOpaque())
        defer { sqlite3_progress_handler(handle, 0, nil, nil) }
        try sql.withCString { start in
            var cursor: UnsafePointer<CChar>? = start
            while let current = cursor, current.pointee != 0 {
                var statement: OpaquePointer?, tail: UnsafePointer<CChar>?
                guard sqlite3_prepare_v2(handle, current, -1, &statement, &tail) == SQLITE_OK else { throw failure() }
                guard tail != current else { break }
                cursor = tail
                guard let statement else { continue }
                defer { sqlite3_finalize(statement) }
                let parameters = Int(sqlite3_bind_parameter_count(statement))
                for (index, value) in bindings.prefix(parameters).enumerated() {
                    bind(value, at: Int32(index + 1), in: statement)
                }
                let count = sqlite3_column_count(statement)
                var rows: [[SQLiteValue]] = [], truncated = false
                while true {
                    let step = sqlite3_step(statement)
                    if step == SQLITE_DONE { break }
                    guard step == SQLITE_ROW else { throw failure() }
                    if rows.count < limit { rows.append((0..<count).map { value(statement, $0) }) } else { truncated = true }
                }
                if count > 0 {
                    result.columns = (0..<count).map { String(cString: sqlite3_column_name(statement, $0)) }
                    result.rows = rows
                    result.isTruncated = truncated
                }
            }
        }
        result.changes = Int(sqlite3_total_changes64(handle) - before)
        return result
    }

    /// The first statement of `sql` and the text after it, split by SQLite's own
    /// parser, so semicolons inside strings and comments are not mistaken for ends.
    func splitFirstStatement(_ sql: String) throws -> (first: String, rest: String) {
        guard let handle else { throw SQLiteBrowserFailure("The database is closed.") }
        guard !sql.contains("\0") else { throw SQLiteBrowserFailure("SQL cannot contain NUL characters.") }
        let bytes = Array(sql.utf8CString)
        return try bytes.withUnsafeBufferPointer { buffer in
            guard let start = buffer.baseAddress else { return ("", "") }
            var statement: OpaquePointer?, tail: UnsafePointer<CChar>?
            guard sqlite3_prepare_v2(handle, start, -1, &statement, &tail) == SQLITE_OK else { throw failure() }
            sqlite3_finalize(statement)
            let offset = tail.map { start.distance(to: $0) } ?? (bytes.count - 1)
            let firstBytes = buffer[..<offset].map { UInt8(bitPattern: $0) }
            let restBytes = buffer[offset..<(bytes.count - 1)].map { UInt8(bitPattern: $0) }
            return (String(decoding: firstBytes, as: UTF8.self), String(decoding: restBytes, as: UTF8.self))
        }
    }

    /// Runs SQL typed in the SQL tab. A transaction left open is rolled back,
    /// as in the terminal, because the connection closes after each run.
    func run(_ sql: String) throws -> SQLiteResult {
        do {
            let result = try execute(sql)
            if sqlite3_get_autocommit(handle) == 0 {
                sqlite3_exec(handle, "ROLLBACK", nil, nil, nil)
                throw SQLiteBrowserFailure("Uncommitted transaction rolled back. Include COMMIT or ROLLBACK in the same script.")
            }
            return result
        } catch {
            if sqlite3_get_autocommit(handle) == 0 { sqlite3_exec(handle, "ROLLBACK", nil, nil, nil) }
            throw error
        }
    }

    private func failure() -> SQLiteBrowserFailure {
        if Date() > deadline { return SQLiteBrowserFailure("The statement took longer than \(Int(Self.timeLimit)) seconds and was stopped.") }
        return SQLiteBrowserFailure(String(cString: sqlite3_errmsg(handle)))
    }

    private func value(_ statement: OpaquePointer, _ index: Int32) -> SQLiteValue {
        switch sqlite3_column_type(statement, index) {
        case SQLITE_INTEGER: return .integer(sqlite3_column_int64(statement, index))
        case SQLITE_FLOAT: return .real(sqlite3_column_double(statement, index))
        case SQLITE_TEXT:
            guard let text = sqlite3_column_text(statement, index) else { return .text("") }
            let count = Int(sqlite3_column_bytes(statement, index))
            return .text(String(decoding: UnsafeBufferPointer(start: text, count: count), as: UTF8.self))
        case SQLITE_BLOB: return .blob(Int(sqlite3_column_bytes(statement, index)))
        default: return .null
        }
    }

    private func bind(_ value: SQLiteValue, at index: Int32, in statement: OpaquePointer) {
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        switch value {
        case .null, .blob: sqlite3_bind_null(statement, index)
        case let .integer(number): sqlite3_bind_int64(statement, index, number)
        case let .real(number): sqlite3_bind_double(statement, index, number)
        case let .text(text): sqlite3_bind_text(statement, index, text, Int32(text.utf8.count), transient)
        }
    }
}
