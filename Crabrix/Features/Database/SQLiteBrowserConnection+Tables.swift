import Foundation

/// A column set to a value when a row is added or saved.
struct SQLiteAssignment: Equatable, Sendable {
    let column: String
    let value: SQLiteValue
}

/// Everything the Data and Schema tabs show, read in one connection.
struct SQLiteBrowserSnapshot: Equatable, Sendable {
    var tables: [SQLiteTable] = []
    var selected: String?
    var columns: [SQLiteColumn] = []
    var page = SQLiteTablePage()
    /// Keys of the selected table that point at other tables.
    var foreignKeys: [SQLiteForeignKey] = []
    /// Keys in other tables that point at the selected one.
    var references: [SQLiteForeignKey] = []
    var indexes: [SQLiteIndex] = []
}

extension SQLiteBrowserConnection {
    private static let rowIDLabel = "__crabrix_rowid"

    /// Tables, then views, with their row counts and how rows are edited.
    func tables() throws -> [SQLiteTable] {
        let listed = try execute("""
            select name, type, coalesce(sql, '') from sqlite_master
            where type in ('table', 'view') and name not like 'sqlite\\_%' escape '\\'
            order by type, name
            """)
        return try listed.rows.map { row in
            let name = row[0].display, kind = row[1].display
            let count = try? execute("select count(*) from \(Self.quote(name))").rows.first?.first
            var rows = 0
            if case let .integer(value) = count { rows = Int(value) }
            let rowID = kind == "table" ? try rowIDColumn(of: name) : nil
            return SQLiteTable(name: name, kind: kind, sql: row[2].display, rows: rows, rowIDColumn: rowID)
        }
    }

    /// The name that selects a table's rowid, unless a real column hides every
    /// alias. A WITHOUT ROWID table has none, so its rows are read-only.
    private func rowIDColumn(of table: String) throws -> String? {
        let names = Set(try columns(of: table).map { $0.name.lowercased() })
        for alias in ["rowid", "_rowid_", "oid"] where !names.contains(alias) {
            if (try? execute("select \(alias) from \(Self.quote(table)) limit 0")) != nil { return alias }
        }
        return nil
    }

    func columns(of table: String) throws -> [SQLiteColumn] {
        try execute("select name, type, \"notnull\", pk from pragma_table_info(?)", bindings: [.text(table)]).rows.map { row in
            SQLiteColumn(name: row[0].display, type: row[1].display, notNull: row[2] == .integer(1), primaryKey: row[3] != .integer(0))
        }
    }

    /// Up to `limit` rows of `table`. A filter keeps rows where any column,
    /// read as text, contains it (SQL LIKE, so case-insensitive for ASCII).
    func page(of table: SQLiteTable, columns: [SQLiteColumn], filter: String = "", limit: Int = pageSize) throws -> SQLiteTablePage {
        let selectList = table.rowIDColumn.map { "\($0) as \(Self.quote(Self.rowIDLabel)), *" } ?? "*"
        var sql = "select \(selectList) from \(Self.quote(table.name))"
        var bindings: [SQLiteValue] = []
        if !filter.isEmpty, !columns.isEmpty {
            sql += " where " + columns.map { "cast(\(Self.quote($0.name)) as text) like ?1" }.joined(separator: " or ")
            bindings = [.text("%\(filter)%")]
        }
        sql += " limit \(max(1, limit))"
        var result = try execute(sql, bindings: bindings, limit: limit)
        guard table.rowIDColumn != nil, result.columns.first == Self.rowIDLabel else { return SQLiteTablePage(result: result) }
        let rowIDs = result.rows.map { row -> Int64 in
            if case let .integer(id) = row.first { return id }
            return 0
        }
        result.columns.removeFirst()
        result.rows = result.rows.map { Array($0.dropFirst()) }
        return SQLiteTablePage(result: result, rowIDs: rowIDs)
    }

    /// Tables, the selected table (or the first one) with its columns, and a page of rows.
    func snapshot(selecting name: String?, filter: String = "", limit: Int = pageSize) throws -> SQLiteBrowserSnapshot {
        var snapshot = SQLiteBrowserSnapshot(tables: try tables())
        let table = snapshot.tables.first { $0.name == name } ?? snapshot.tables.first
        guard let table else { return snapshot }
        snapshot.selected = table.name
        snapshot.columns = try columns(of: table.name)
        snapshot.page = try page(of: table, columns: snapshot.columns, filter: table.name == name ? filter : "", limit: limit)
        if !table.isView {
            snapshot.foreignKeys = try foreignKeys(of: table.name)
            snapshot.indexes = try indexes(of: table.name)
        }
        snapshot.references = try snapshot.tables.filter { !$0.isView && $0.name != table.name }
            .flatMap { try foreignKeys(of: $0.name) }
            .filter { $0.target.caseInsensitiveCompare(table.name) == .orderedSame }
        return snapshot
    }

    @discardableResult
    func insertRow(into table: SQLiteTable, values: [SQLiteAssignment]) throws -> Int {
        guard table.isEditable else { throw SQLiteBrowserFailure("\(table.name) is read-only here.") }
        let quoted = Self.quote(table.name)
        guard !values.isEmpty else { return try execute("insert into \(quoted) default values").changes }
        let names = values.map { Self.quote($0.column) }.joined(separator: ", ")
        let marks = values.indices.map { "?\($0 + 1)" }.joined(separator: ", ")
        return try execute("insert into \(quoted) (\(names)) values (\(marks))", bindings: values.map(\.value)).changes
    }

    @discardableResult
    func updateRow(in table: SQLiteTable, rowID: Int64, values: [SQLiteAssignment]) throws -> Int {
        guard let alias = table.rowIDColumn else { throw SQLiteBrowserFailure("\(table.name) is read-only here.") }
        guard !values.isEmpty else { return 0 }
        let assignments = values.indices.map { "\(Self.quote(values[$0].column)) = ?\($0 + 1)" }.joined(separator: ", ")
        return try execute("update \(Self.quote(table.name)) set \(assignments) where \(alias) = ?\(values.count + 1)",
                           bindings: values.map(\.value) + [.integer(rowID)]).changes
    }

    @discardableResult
    func deleteRow(from table: SQLiteTable, rowID: Int64) throws -> Int {
        guard let alias = table.rowIDColumn else { throw SQLiteBrowserFailure("\(table.name) is read-only here.") }
        return try execute("delete from \(Self.quote(table.name)) where \(alias) = ?1", bindings: [.integer(rowID)]).changes
    }

    /// Text typed for `column`, bound as the value its declared type expects:
    /// whole numbers for INTEGER, numbers for REAL and NUMERIC, text otherwise.
    static func typed(_ text: String, for column: SQLiteColumn) -> SQLiteValue {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        let integer = Int64(trimmed).flatMap { String($0) == trimmed ? $0 : nil }
        let real = trimmed.isEmpty ? nil : Double(trimmed)
        switch column.affinity {
        case .text: return .text(text)
        case .integer, .numeric, .blob:
            if let integer { return .integer(integer) }
            if let real, real.isFinite { return .real(real) }
            return .text(text)
        case .real:
            if let real, real.isFinite { return .real(real) }
            return .text(text)
        }
    }

    /// The assignments a row editor saves: columns typed into or set to NULL,
    /// in table order. Columns left untouched (such as blobs) keep their value.
    static func assignments(fields: [String: String], nulls: Set<String>, columns: [SQLiteColumn]) -> [SQLiteAssignment] {
        columns.compactMap { column in
            if nulls.contains(column.name) { return SQLiteAssignment(column: column.name, value: .null) }
            guard let text = fields[column.name] else { return nil }
            return SQLiteAssignment(column: column.name, value: typed(text, for: column))
        }
    }
}
