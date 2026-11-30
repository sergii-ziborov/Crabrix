import Foundation

/// One value read from SQLite, kept with its storage class so NULL, numbers and
/// blobs are shown and edited for what they are.
enum SQLiteValue: Hashable, Sendable {
    case null
    case integer(Int64)
    case real(Double)
    case text(String)
    case blob(Int)

    var display: String {
        switch self {
        case .null: "NULL"
        case let .integer(value): String(value)
        case let .real(value): String(value)
        case let .text(value): value
        case let .blob(count): "BLOB, \(count) bytes"
        }
    }

    /// What goes in an edit field; NULL is an empty field marked as NULL.
    var editable: String {
        switch self {
        case .null, .blob: ""
        default: display
        }
    }

    var isNumber: Bool {
        switch self {
        case .integer, .real: true
        default: false
        }
    }
}

struct SQLiteResult: Equatable, Sendable {
    var columns: [String] = []
    var rows: [[SQLiteValue]] = []
    var changes = 0
    /// More rows matched than were kept.
    var isTruncated = false
    var isQuery: Bool { !columns.isEmpty }
}

struct SQLiteColumn: Identifiable, Hashable, Sendable {
    let name: String
    let type: String
    let notNull: Bool
    let primaryKey: Bool
    var id: String { name }

    /// SQLite's type affinity for the declared type (section 3.1 of the
    /// datatype documentation), used to bind typed-in text as the right value.
    enum Affinity: Equatable { case integer, text, blob, real, numeric }

    var affinity: Affinity {
        let type = type.uppercased()
        if type.contains("INT") { return .integer }
        if type.contains("CHAR") || type.contains("CLOB") || type.contains("TEXT") { return .text }
        if type.isEmpty || type.contains("BLOB") { return .blob }
        if type.contains("REAL") || type.contains("FLOA") || type.contains("DOUB") { return .real }
        return .numeric
    }
}

struct SQLiteTable: Identifiable, Hashable, Sendable {
    let name: String
    /// `table` or `view`.
    let kind: String
    let sql: String
    var rows: Int
    /// The rowid alias rows are edited by; nil for views and WITHOUT ROWID tables.
    var rowIDColumn: String?
    var id: String { name }
    var isView: Bool { kind == "view" }
    var isEditable: Bool { rowIDColumn != nil }
}

/// One page of a table: its rows, and the rowid of each row when it can be edited.
struct SQLiteTablePage: Equatable, Sendable {
    var result = SQLiteResult()
    var rowIDs: [Int64] = []
}

struct SQLiteBrowserFailure: LocalizedError, Equatable {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}
