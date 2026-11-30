import Foundation

/// State of one open database in the browser. Every operation opens its own
/// short-lived connection off the main thread, so the terminal can use the
/// same file in between and Reload always shows what it wrote.
@MainActor
final class DatabaseBrowserModel: ObservableObject {
    enum Mode: String, CaseIterable, Identifiable {
        case data = "Data", schema = "Schema", sql = "SQL"
        var id: String { rawValue }
    }

    struct RowEdit: Identifiable, Equatable {
        let id = UUID()
        let rowID: Int64?
        var fields: [String: String]
        var nulls: Set<String>
    }

    let name: String
    let url: URL

    @Published var mode = Mode.data
    @Published private(set) var snapshot = SQLiteBrowserSnapshot()
    @Published private(set) var hasLoaded = false
    @Published private(set) var isWorking = false
    @Published var filter = ""
    @Published private(set) var pageLimit = SQLiteBrowserConnection.pageSize
    @Published private(set) var failure: String?
    @Published private(set) var openFailure: String?
    @Published var query = ""
    @Published private(set) var queryResult: SQLiteResult?
    @Published private(set) var queryMessage: String?
    @Published var editing: RowEdit?

    init(name: String, url: URL) {
        self.name = name
        self.url = url
    }

    var tables: [SQLiteTable] { snapshot.tables }
    var selectedTable: SQLiteTable? { snapshot.tables.first { $0.name == snapshot.selected } }
    var columns: [SQLiteColumn] { snapshot.columns }
    var page: SQLiteTablePage { snapshot.page }
    var canEditRows: Bool { selectedTable?.isEditable == true }

    /// Another page can be shown when this one came back full.
    var canShowMore: Bool {
        guard let table = selectedTable, page.result.rows.count == pageLimit else { return false }
        return !filter.isEmpty || page.result.rows.count < table.rows
    }

    func reload() async {
        await load(selecting: snapshot.selected)
    }

    func select(_ name: String) async {
        filter = ""
        pageLimit = SQLiteBrowserConnection.pageSize
        await load(selecting: name)
    }

    func applyFilter() async {
        pageLimit = SQLiteBrowserConnection.pageSize
        await load(selecting: snapshot.selected)
    }

    func showMore() async {
        pageLimit += SQLiteBrowserConnection.pageSize
        await load(selecting: snapshot.selected)
    }

    private func load(selecting name: String?) async {
        let filter = filter, limit = pageLimit
        switch await perform({ try $0.snapshot(selecting: name, filter: filter, limit: limit) }) {
        case let .success(snapshot):
            self.snapshot = snapshot
            failure = nil; openFailure = nil
        case let .failure(error):
            if hasLoaded { failure = error.localizedDescription } else { openFailure = error.localizedDescription }
        }
        hasLoaded = true
    }

    func runQuery() async {
        let sql = query
        guard !sql.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        switch await perform({ try $0.run(sql) }) {
        case let .success(result):
            queryResult = result
            if result.isQuery {
                let count = result.rows.count
                queryMessage = "\(count) row\(count == 1 ? "" : "s")" + (result.isTruncated ? " (first \(count))" : "")
            } else {
                queryMessage = "Done. \(result.changes) row\(result.changes == 1 ? "" : "s") changed."
            }
            await reload()
        case let .failure(error):
            queryResult = nil
            queryMessage = error.localizedDescription
        }
    }

    func startAdding() {
        editing = RowEdit(rowID: nil, fields: [:], nulls: Set(columns.filter(\.primaryKey).map(\.name)))
    }

    func startEditing(row index: Int) {
        guard canEditRows, page.result.rows.indices.contains(index), page.rowIDs.indices.contains(index) else { return }
        var fields: [String: String] = [:], nulls = Set<String>()
        for (column, value) in zip(page.result.columns, page.result.rows[index]) {
            // A blob cannot be typed in; leaving it out keeps it as it is.
            if case .blob = value { continue }
            fields[column] = value.editable
            if value == .null { nulls.insert(column) }
        }
        editing = RowEdit(rowID: page.rowIDs[index], fields: fields, nulls: nulls)
    }

    /// Saves an edited or new row; returns an error message, or nil when saved.
    func save(_ edit: RowEdit) async -> String? {
        guard let table = selectedTable else { return "Choose a table first." }
        let values = SQLiteBrowserConnection.assignments(fields: edit.fields, nulls: edit.nulls, columns: columns)
        let rowID = edit.rowID
        let outcome = await perform { connection -> Int in
            if let rowID { return try connection.updateRow(in: table, rowID: rowID, values: values) }
            return try connection.insertRow(into: table, values: values)
        }
        return await finish(outcome)
    }

    func delete(_ edit: RowEdit) async -> String? {
        guard let table = selectedTable, let rowID = edit.rowID else { return "This row cannot be deleted here." }
        return await finish(await perform { try $0.deleteRow(from: table, rowID: rowID) })
    }

    private func finish(_ outcome: Result<Int, any Error>) async -> String? {
        switch outcome {
        case .success:
            await reload()
            return nil
        case let .failure(error):
            return error.localizedDescription
        }
    }

    private func perform<T: Sendable>(_ body: @escaping @Sendable (SQLiteBrowserConnection) throws -> T) async -> Result<T, any Error> {
        let url = url
        isWorking = true
        defer { isWorking = false }
        return await Task.detached(priority: .userInitiated) {
            Result { try SQLiteBrowserConnection.with(url, body) }
        }.value
    }
}
