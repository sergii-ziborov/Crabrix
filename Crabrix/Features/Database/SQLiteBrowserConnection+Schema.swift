import Foundation
import SQLite3

/// A foreign key: `columns` of `table` reference `targetColumns` of `target`.
struct SQLiteForeignKey: Hashable, Sendable, Identifiable {
    let table: String
    let columns: [String]
    let target: String
    /// Empty when the key references the target's primary key implicitly.
    let targetColumns: [String]
    let onUpdate: String
    let onDelete: String
    var id: String { table + "(" + columns.joined(separator: ",") + ")→" + target }
}

struct SQLiteIndex: Hashable, Sendable, Identifiable {
    let name: String
    let table: String
    let columns: [String]
    let isUnique: Bool
    /// `c` CREATE INDEX, `u` a UNIQUE constraint, `pk` a PRIMARY KEY.
    let origin: String
    let isPartial: Bool
    var id: String { name }
    var isAutomatic: Bool { origin != "c" }
}

/// Tables with their columns and foreign keys: what the diagram draws.
struct SQLiteSchemaGraph: Equatable, Sendable {
    struct Node: Equatable, Sendable, Identifiable {
        let table: SQLiteTable
        let columns: [SQLiteColumn]
        let foreignKeys: [SQLiteForeignKey]
        var id: String { table.name }
    }

    var nodes: [Node] = []

    var foreignKeys: [SQLiteForeignKey] { nodes.flatMap(\.foreignKeys) }

    /// Keys in other tables that point at `table`.
    func references(to table: String) -> [SQLiteForeignKey] {
        foreignKeys.filter { $0.target.caseInsensitiveCompare(table) == .orderedSame }
    }

    /// Columns for the diagram: a table only references tables in earlier
    /// columns where it can, so arrows mostly run one way. Cycles and
    /// self-references stay in the column the rest of their keys put them in.
    var levels: [[Node]] {
        var level: [String: Int] = [:]
        let byName = Dictionary(nodes.map { ($0.table.name.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        func depth(_ name: String, _ visiting: Set<String>) -> Int {
            if let known = level[name] { return known }
            guard let node = byName[name], !visiting.contains(name) else { return 0 }
            let targets = node.foreignKeys.map { $0.target.lowercased() }.filter { $0 != name && byName[$0] != nil }
            let value = targets.map { depth($0, visiting.union([name])) + 1 }.max() ?? 0
            level[name] = value
            return value
        }
        for node in nodes { _ = depth(node.table.name.lowercased(), []) }
        let maximum = level.values.max() ?? 0
        return (0...maximum).map { index in nodes.filter { level[$0.table.name.lowercased()] == index } }
            .filter { !$0.isEmpty }
    }
}

/// One line of EXPLAIN QUERY PLAN, with the lines under it.
struct SQLiteQueryPlanStep: Identifiable, Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        /// Reads every row of a table.
        case scan
        /// Finds rows through an index or the rowid.
        case search
        /// Sorts or de-duplicates in a temporary b-tree.
        case temporary
        case other
    }

    let id: Int
    let parent: Int
    let detail: String
    var children: [SQLiteQueryPlanStep] = []

    var kind: Kind {
        let upper = detail.uppercased()
        if upper.hasPrefix("SCAN") && !upper.contains("USING COVERING INDEX") && !upper.contains("CONSTANT ROW") {
            return .scan
        }
        if upper.hasPrefix("SEARCH") || upper.contains("USING COVERING INDEX") { return .search }
        if upper.contains("TEMP B-TREE") { return .temporary }
        return .other
    }

    /// What the line means, in a sentence.
    var explanation: String? {
        let upper = detail.uppercased()
        switch kind {
        case .scan:
            return "Reads every row. An index on the columns in WHERE or JOIN would let SQLite search instead."
        case .search:
            if upper.contains("INTEGER PRIMARY KEY") { return "Jumps straight to rows by their rowid." }
            if upper.contains("COVERING INDEX") { return "Answers from the index alone, without reading the table." }
            return "Uses an index to find only the matching rows."
        case .temporary:
            return "Sorts or groups rows in a temporary b-tree. An index in that order can avoid it."
        case .other:
            return nil
        }
    }

    var flattened: [(step: SQLiteQueryPlanStep, depth: Int)] {
        func walk(_ step: SQLiteQueryPlanStep, _ depth: Int) -> [(SQLiteQueryPlanStep, Int)] {
            [(step, depth)] + step.children.flatMap { walk($0, depth + 1) }
        }
        return walk(self, 0)
    }
}

/// A column in the table designer.
struct SQLiteColumnDefinition: Identifiable, Equatable, Sendable {
    static let types = ["INTEGER", "TEXT", "REAL", "NUMERIC", "BLOB", ""]
    static let referenceActions = ["NO ACTION", "CASCADE", "SET NULL", "RESTRICT", "SET DEFAULT"]

    var id = UUID()
    var name = ""
    var type = "TEXT"
    var primaryKey = false
    var autoIncrement = false
    var notNull = false
    var unique = false
    /// Typed as SQL: `0`, `'open'`, `CURRENT_TIMESTAMP`. Empty for none.
    var defaultValue = ""
    var check = ""
    var referencesTable = ""
    var referencesColumn = ""
    var onDelete = "NO ACTION"

    /// The column's definition inside CREATE TABLE or ADD COLUMN.
    var sql: String {
        var parts = [SQLiteBrowserConnection.quote(name.trimmingCharacters(in: .whitespaces))]
        if !type.isEmpty { parts.append(type) }
        if primaryKey {
            parts.append("PRIMARY KEY")
            if autoIncrement && type == "INTEGER" { parts.append("AUTOINCREMENT") }
        }
        if notNull { parts.append("NOT NULL") }
        if unique && !primaryKey { parts.append("UNIQUE") }
        let trimmedDefault = defaultValue.trimmingCharacters(in: .whitespaces)
        if !trimmedDefault.isEmpty { parts.append("DEFAULT " + SQLiteColumnDefinition.defaultExpression(trimmedDefault)) }
        let trimmedCheck = check.trimmingCharacters(in: .whitespaces)
        if !trimmedCheck.isEmpty { parts.append("CHECK (\(trimmedCheck))") }
        if !referencesTable.isEmpty {
            var reference = "REFERENCES " + SQLiteBrowserConnection.quote(referencesTable)
            if !referencesColumn.isEmpty { reference += "(" + SQLiteBrowserConnection.quote(referencesColumn) + ")" }
            if onDelete != "NO ACTION" { reference += " ON DELETE " + onDelete }
            parts.append(reference)
        }
        return parts.joined(separator: " ")
    }

    /// A default typed without quotes becomes a literal: numbers and the SQL
    /// keywords stay as they are, anything else is quoted as text.
    static func defaultExpression(_ raw: String) -> String {
        let upper = raw.uppercased()
        if ["NULL", "TRUE", "FALSE", "CURRENT_TIMESTAMP", "CURRENT_DATE", "CURRENT_TIME"].contains(upper) { return upper }
        if Double(raw) != nil { return raw }
        if raw.hasPrefix("'") && raw.hasSuffix("'") && raw.count >= 2 { return raw }
        if raw.hasPrefix("(") && raw.hasSuffix(")") { return raw }
        return "'" + raw.replacingOccurrences(of: "'", with: "''") + "'"
    }
}

struct SQLiteTableDefinition: Equatable, Sendable {
    var name = ""
    var columns: [SQLiteColumnDefinition] = [
        SQLiteColumnDefinition(name: "id", type: "INTEGER", primaryKey: true),
        SQLiteColumnDefinition(name: "name", type: "TEXT", notNull: true),
    ]
    var strict = false

    /// Problems that stop the table being created, in the order a reader fixes them.
    var problems: [String] {
        var found: [String] = []
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { found.append("Name the table.") }
        if trimmed.lowercased().hasPrefix("sqlite_") { found.append("Names starting with sqlite_ are reserved.") }
        if columns.isEmpty { found.append("Add at least one column.") }
        let names = columns.map { $0.name.trimmingCharacters(in: .whitespaces).lowercased() }
        if names.contains("") { found.append("Every column needs a name.") }
        if Set(names).count != names.count { found.append("Column names must be different.") }
        if strict && columns.contains(where: { $0.type.isEmpty || $0.type == "NUMERIC" }) {
            found.append("A STRICT table needs INTEGER, TEXT, REAL or BLOB for every column.")
        }
        return found
    }

    var sql: String {
        let keys = columns.filter(\.primaryKey)
        var lines: [String]
        if keys.count > 1 {
            // A composite key is a table constraint, not a column one.
            lines = columns.map { column in
                var copy = column
                copy.primaryKey = false
                return copy.sql
            }
            lines.append("PRIMARY KEY (" + keys.map { SQLiteBrowserConnection.quote($0.name.trimmingCharacters(in: .whitespaces)) }
                .joined(separator: ", ") + ")")
        } else {
            lines = columns.map(\.sql)
        }
        return "CREATE TABLE " + SQLiteBrowserConnection.quote(name.trimmingCharacters(in: .whitespaces)) + " (\n  "
            + lines.joined(separator: ",\n  ") + "\n)" + (strict ? " STRICT" : "") + ";"
    }
}

extension SQLiteBrowserConnection {
    // MARK: Reading the schema

    func foreignKeys(of table: String) throws -> [SQLiteForeignKey] {
        let rows = try execute("""
            select id, seq, "table", "from", "to", on_update, on_delete
            from pragma_foreign_key_list(?) order by id, seq
            """, bindings: [.text(table)]).rows
        var grouped: [Int64: [[SQLiteValue]]] = [:]
        var order: [Int64] = []
        for row in rows {
            guard case let .integer(id) = row[0] else { continue }
            if grouped[id] == nil { order.append(id) }
            grouped[id, default: []].append(row)
        }
        return order.compactMap { id in
            guard let parts = grouped[id], let first = parts.first else { return nil }
            let targets = parts.map { $0[4] == .null ? "" : $0[4].display }
            return SQLiteForeignKey(
                table: table, columns: parts.map { $0[3].display }, target: first[2].display,
                targetColumns: targets.allSatisfy(\.isEmpty) ? [] : targets,
                onUpdate: first[5].display, onDelete: first[6].display)
        }
    }

    func indexes(of table: String) throws -> [SQLiteIndex] {
        let listed = try execute("select name, \"unique\", origin, partial from pragma_index_list(?) order by name",
                                 bindings: [.text(table)]).rows
        return try listed.map { row in
            let name = row[0].display
            let columns = try execute("select coalesce(name, '<expression>') from pragma_index_info(?) order by seqno",
                                      bindings: [.text(name)]).rows.map { $0[0].display }
            return SQLiteIndex(name: name, table: table, columns: columns, isUnique: row[1] == .integer(1),
                               origin: row[2].display, isPartial: row[3] == .integer(1))
        }
    }

    /// Every table and view with its columns and foreign keys.
    func schemaGraph() throws -> SQLiteSchemaGraph {
        SQLiteSchemaGraph(nodes: try tables().map { table in
            SQLiteSchemaGraph.Node(table: table, columns: try columns(of: table.name),
                                   foreignKeys: table.isView ? [] : try foreignKeys(of: table.name))
        })
    }

    /// EXPLAIN QUERY PLAN for one statement, as a tree.
    func queryPlan(_ sql: String) throws -> [SQLiteQueryPlanStep] {
        let statement = try singleStatement(sql)
        let rows = try execute("EXPLAIN QUERY PLAN " + statement).rows
        var steps: [Int: SQLiteQueryPlanStep] = [:]
        var order: [Int] = []
        for row in rows {
            guard case let .integer(id) = row[0], case let .integer(parent) = row[1] else { continue }
            steps[Int(id)] = SQLiteQueryPlanStep(id: Int(id), parent: Int(parent), detail: row[3].display)
            order.append(Int(id))
        }
        func build(_ id: Int) -> SQLiteQueryPlanStep {
            var step = steps[id]!
            step.children = order.filter { steps[$0]?.parent == id }.map(build)
            return step
        }
        return order.filter { id in steps[id].map { steps[$0.parent] == nil } ?? false }.map(build)
    }

    /// The one statement in `sql`. Two statements are refused: EXPLAIN only
    /// covers the first, and the second would run for real.
    func singleStatement(_ sql: String) throws -> String {
        let (first, rest) = try splitFirstStatement(sql)
        var text = first.trimmingCharacters(in: .whitespacesAndNewlines)
        while text.hasSuffix(";") { text = String(text.dropLast()).trimmingCharacters(in: .whitespacesAndNewlines) }
        guard !text.isEmpty else { throw SQLiteBrowserFailure("Write a statement to explain.") }
        guard rest.trimmingCharacters(in: CharacterSet(charactersIn: "; \n\t\r")).isEmpty else {
            throw SQLiteBrowserFailure("Explain one statement at a time.")
        }
        guard !text.uppercased().hasPrefix("EXPLAIN") else { throw SQLiteBrowserFailure("Write the statement without EXPLAIN.") }
        return text
    }

    // MARK: Changing the schema

    func createTable(_ definition: SQLiteTableDefinition) throws {
        if let problem = definition.problems.first { throw SQLiteBrowserFailure(problem) }
        _ = try run(definition.sql)
    }

    func addColumn(_ column: SQLiteColumnDefinition, to table: String) throws {
        guard !column.name.trimmingCharacters(in: .whitespaces).isEmpty else { throw SQLiteBrowserFailure("Name the column.") }
        guard !column.primaryKey, !column.unique else {
            throw SQLiteBrowserFailure("SQLite cannot add a PRIMARY KEY or UNIQUE column to an existing table. Add the column, then create a unique index.")
        }
        _ = try run("ALTER TABLE \(Self.quote(table)) ADD COLUMN \(column.sql);")
    }

    func renameTable(_ table: String, to newName: String) throws {
        let name = newName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { throw SQLiteBrowserFailure("Name the table.") }
        _ = try run("ALTER TABLE \(Self.quote(table)) RENAME TO \(Self.quote(name));")
    }

    func renameColumn(_ column: String, in table: String, to newName: String) throws {
        let name = newName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { throw SQLiteBrowserFailure("Name the column.") }
        _ = try run("ALTER TABLE \(Self.quote(table)) RENAME COLUMN \(Self.quote(column)) TO \(Self.quote(name));")
    }

    func dropColumn(_ column: String, from table: String) throws {
        _ = try run("ALTER TABLE \(Self.quote(table)) DROP COLUMN \(Self.quote(column));")
    }

    func dropTable(_ table: SQLiteTable) throws {
        _ = try run("DROP \(table.isView ? "VIEW" : "TABLE") \(Self.quote(table.name));")
    }

    @discardableResult
    func emptyTable(_ table: String) throws -> Int {
        try run("DELETE FROM \(Self.quote(table));").changes
    }

    func createIndex(on table: String, columns: [String], unique: Bool, name: String? = nil) throws {
        guard !columns.isEmpty else { throw SQLiteBrowserFailure("Choose at least one column.") }
        _ = try run(Self.createIndexSQL(on: table, columns: columns, unique: unique, name: name))
    }

    static func createIndexSQL(on table: String, columns: [String], unique: Bool, name: String? = nil) -> String {
        let indexName = name?.trimmingCharacters(in: .whitespaces).nilIfEmpty
            ?? "idx_\(table)_" + columns.joined(separator: "_")
        return "CREATE \(unique ? "UNIQUE " : "")INDEX \(quote(indexName)) ON \(quote(table)) ("
            + columns.map(quote).joined(separator: ", ") + ");"
    }

    func dropIndex(_ name: String) throws {
        _ = try run("DROP INDEX \(Self.quote(name));")
    }

    // MARK: Import

    struct ImportOutcome: Equatable, Sendable {
        var table: String
        var inserted = 0
        var createdTable = false
        /// Header names with no matching column; their values are left out.
        var skippedColumns: [String] = []
    }

    /// Adds CSV rows to `table`, all in one transaction: either every row is
    /// added or none is. A missing table is created from the header, each
    /// column typed INTEGER, REAL or TEXT by what its values hold. An empty
    /// cell becomes NULL.
    func importCSV(_ csv: CSVTable, into table: String) throws -> ImportOutcome {
        let tableName = table.trimmingCharacters(in: .whitespaces)
        guard !tableName.isEmpty else { throw SQLiteBrowserFailure("Name the table to import into.") }
        guard !csv.header.isEmpty else { throw SQLiteBrowserFailure("The file has no header row.") }
        var outcome = ImportOutcome(table: tableName)
        let existing = try tables().first { $0.name.caseInsensitiveCompare(tableName) == .orderedSame }
        if let existing, existing.isView { throw SQLiteBrowserFailure("\(existing.name) is a view; import into a table.") }

        _ = try execute("BEGIN IMMEDIATE")
        do {
            var target = existing?.name ?? tableName
            if existing == nil {
                var definition = SQLiteTableDefinition(name: tableName, columns: [])
                definition.columns = csv.header.indices.map { index in
                    SQLiteColumnDefinition(name: csv.header[index], type: csv.inferredType(column: index))
                }
                if let problem = definition.problems.first { throw SQLiteBrowserFailure(problem) }
                _ = try execute(definition.sql)
                outcome.createdTable = true
                target = tableName
            }
            let columns = try self.columns(of: target)
            var mapping: [(csvIndex: Int, column: SQLiteColumn)] = []
            for (index, name) in csv.header.enumerated() {
                if let column = columns.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
                    mapping.append((index, column))
                } else {
                    outcome.skippedColumns.append(name)
                }
            }
            guard !mapping.isEmpty else {
                throw SQLiteBrowserFailure("No header name matches a column of \(target). Columns: "
                                           + columns.map(\.name).joined(separator: ", "))
            }
            let names = mapping.map { Self.quote($0.column.name) }.joined(separator: ", ")
            let marks = mapping.indices.map { "?\($0 + 1)" }.joined(separator: ", ")
            let insert = "INSERT INTO \(Self.quote(target)) (\(names)) VALUES (\(marks))"
            for (line, row) in csv.rows.enumerated() {
                let values = mapping.map { pair -> SQLiteValue in
                    let text = pair.csvIndex < row.count ? row[pair.csvIndex] : ""
                    return text.isEmpty ? .null : Self.typed(text, for: pair.column)
                }
                do {
                    outcome.inserted += try execute(insert, bindings: values).changes
                } catch {
                    throw SQLiteBrowserFailure("Row \(line + 2): \(error.localizedDescription)")
                }
            }
            _ = try execute("COMMIT")
            outcome.table = target
            return outcome
        } catch {
            _ = try? execute("ROLLBACK")
            throw error
        }
    }
}

extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
