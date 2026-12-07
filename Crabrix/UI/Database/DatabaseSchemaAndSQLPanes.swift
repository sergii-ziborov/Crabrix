import SwiftUI

/// The selected table's columns, relations, indexes and CREATE statement, with
/// the schema changes SQLite can make in place: add, rename and drop a column,
/// rename, empty or drop the table, and create or drop an index.
struct DatabaseSchemaPane: View {
    @ObservedObject var model: DatabaseBrowserModel
    let onAddColumn: () -> Void

    private enum Prompt: Identifiable {
        case renameTable(String), renameColumn(String), dropColumn(String), dropTable(SQLiteTable)
        case emptyTable(String), createIndex, dropIndex(String)
        var id: String {
            switch self {
            case let .renameTable(name): "rt" + name
            case let .renameColumn(name): "rc" + name
            case let .dropColumn(name): "dc" + name
            case let .dropTable(table): "dt" + table.name
            case let .emptyTable(name): "et" + name
            case .createIndex: "ci"
            case let .dropIndex(name): "di" + name
            }
        }
    }

    @State private var prompt: Prompt?
    @State private var newName = ""
    @State private var indexColumns: [String] = []
    @State private var indexUnique = false
    @State private var failure: String?

    private var table: SQLiteTable? { model.selectedTable }
    private var isIndexPrompt: Bool { if case .createIndex = prompt { true } else { false } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let failure {
                    Text(failure)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(CrabrixTheme.coral)
                        .accessibilityIdentifier("schema-error")
                }
                if let table {
                    sectionTitle("COLUMNS") {
                        if !table.isView {
                            Button(action: onAddColumn) { Label("Add Column", systemImage: "plus") }
                                .accessibilityIdentifier("schema-add-column")
                        }
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(model.columns) { column in
                            columnRow(column, in: table)
                            if column.id != model.columns.last?.id {
                                Rectangle().fill(CrabrixTheme.border).frame(height: 1)
                            }
                        }
                    }
                    .crabrixPanel(cornerRadius: 10)
                    if !table.isEditable {
                        Label(table.isView ? "A view is read-only here; change its tables instead."
                                : "This table has no rowid (WITHOUT ROWID), so its rows are read-only here. Edit them with SQL.",
                              systemImage: "lock")
                            .font(.caption)
                            .foregroundStyle(CrabrixTheme.muted)
                    }
                    relations
                    if !table.isView { indexes(table) }
                    sectionTitle("CREATE STATEMENT") { EmptyView() }
                    Text(SyntaxTheme.attributedString(table.sql, filePath: "schema.sql", fontSize: 12.5))
                        .textSelection(.enabled)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .crabrixPanel(cornerRadius: 10)
                        .accessibilityIdentifier("schema-create-statement")
                    tableActions(table)
                }
            }
            .padding(12)
        }
        .alert(title, isPresented: Binding(get: { prompt != nil && !isIndexPrompt }, set: { if !$0 { prompt = nil } }),
               presenting: prompt) { prompt in
            switch prompt {
            case .renameTable, .renameColumn:
                TextField("new name", text: $newName)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Rename") { Task { await perform(prompt) } }
                Button("Cancel", role: .cancel) {}
            case .dropColumn, .dropTable, .emptyTable, .dropIndex:
                Button(confirmLabel(prompt), role: .destructive) { Task { await perform(prompt) } }
                Button("Cancel", role: .cancel) {}
            case .createIndex:
                Button("Cancel", role: .cancel) {}
            }
        } message: { prompt in
            Text(message(prompt))
        }
        .sheet(isPresented: Binding(get: { isIndexPrompt }, set: { if !$0 { prompt = nil } })) {
            indexSheet
                .presentationDetents([.medium, .large])
        }
    }

    // MARK: Sections

    private func sectionTitle<Accessory: View>(_ text: String, @ViewBuilder accessory: () -> Accessory) -> some View {
        HStack {
            Text(text)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(CrabrixTheme.muted)
            Spacer()
            accessory()
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(CrabrixTheme.mint)
        }
    }

    private func columnRow(_ column: SQLiteColumn, in table: SQLiteTable) -> some View {
        let reference = model.foreignKeys.first { $0.columns.contains { $0.caseInsensitiveCompare(column.name) == .orderedSame } }
        return HStack(spacing: 8) {
            Image(systemName: column.primaryKey ? "key.fill" : reference != nil ? "link" : "circle.fill")
                .font(.system(size: column.primaryKey || reference != nil ? 11 : 5))
                .foregroundStyle(column.primaryKey ? CrabrixTheme.amber : reference != nil ? CrabrixTheme.cyan : CrabrixTheme.muted)
                .frame(width: 14)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(column.name).font(.system(size: 14, weight: .semibold, design: .monospaced))
                if let reference {
                    Text("→ \(reference.target)(\(reference.targetColumns.joined(separator: ", ")))")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(CrabrixTheme.cyan)
                }
            }
            Spacer()
            Text(column.type.isEmpty ? "any" : column.type)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(CrabrixTheme.violet)
            if column.notNull {
                Text("NOT NULL").font(.system(size: 10, weight: .bold)).foregroundStyle(CrabrixTheme.muted)
            }
            if !table.isView {
                Menu {
                    Button("Rename Column…", systemImage: "pencil") { newName = column.name; prompt = .renameColumn(column.name) }
                    Button("Delete Column…", systemImage: "trash", role: .destructive) { prompt = .dropColumn(column.name) }
                } label: {
                    Image(systemName: "ellipsis").frame(width: 28, height: 28).contentShape(Rectangle())
                }
                .foregroundStyle(CrabrixTheme.muted)
                .accessibilityLabel("Column \(column.name) actions")
                .accessibilityIdentifier("schema-column-menu-\(column.name)")
            }
        }
        .padding(.vertical, 9)
        .padding(.horizontal, 12)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var relations: some View {
        sectionTitle("RELATIONS") { EmptyView() }
        VStack(alignment: .leading, spacing: 8) {
            if model.foreignKeys.isEmpty && model.references.isEmpty {
                Text("No foreign keys. Add a column with References to link this table to another.")
                    .font(.caption).foregroundStyle(CrabrixTheme.muted)
            }
            ForEach(model.foreignKeys) { key in
                relationRow(icon: "arrow.right", text: "\(key.columns.joined(separator: ", ")) → \(key.target)(\(key.targetColumns.joined(separator: ", ")))",
                            detail: key.onDelete == "NO ACTION" ? nil : "on delete \(key.onDelete.lowercased())", table: key.target)
            }
            ForEach(model.references) { key in
                relationRow(icon: "arrow.left", text: "\(key.table).\(key.columns.joined(separator: ", ")) → here",
                            detail: key.onDelete == "NO ACTION" ? nil : "on delete \(key.onDelete.lowercased())", table: key.table)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .crabrixPanel(cornerRadius: 10)
        .accessibilityIdentifier("schema-relations")
    }

    private func relationRow(icon: String, text: String, detail: String?, table: String) -> some View {
        Button { Task { await model.select(table) } } label: {
            HStack(spacing: 8) {
                Image(systemName: icon).foregroundStyle(CrabrixTheme.cyan).frame(width: 16)
                VStack(alignment: .leading, spacing: 1) {
                    Text(text).font(.system(size: 13, design: .monospaced)).foregroundStyle(CrabrixTheme.primary)
                    if let detail { Text(detail).font(.caption2).foregroundStyle(CrabrixTheme.muted) }
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(CrabrixTheme.muted)
            }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func indexes(_ table: SQLiteTable) -> some View {
        sectionTitle("INDEXES") {
            Button { indexColumns = []; indexUnique = false; prompt = .createIndex } label: { Label("Create Index", systemImage: "plus") }
                .accessibilityIdentifier("schema-create-index")
        }
        VStack(alignment: .leading, spacing: 8) {
            if model.indexes.isEmpty {
                Text("No indexes. Searches on columns other than the rowid read every row; the SQL tab's Explain shows it.")
                    .font(.caption).foregroundStyle(CrabrixTheme.muted)
            }
            ForEach(model.indexes) { index in
                HStack(spacing: 8) {
                    Image(systemName: "list.bullet.indent").foregroundStyle(CrabrixTheme.mint).frame(width: 16)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(index.name).font(.system(size: 13, weight: .semibold, design: .monospaced))
                        Text((index.isUnique ? "unique · " : "") + index.columns.joined(separator: ", ")
                             + (index.isAutomatic ? " · from a constraint" : "") + (index.isPartial ? " · partial" : ""))
                            .font(.caption2.monospaced()).foregroundStyle(CrabrixTheme.muted)
                    }
                    Spacer()
                    if !index.isAutomatic {
                        Button { prompt = .dropIndex(index.name) } label: { Image(systemName: "trash") }
                            .buttonStyle(.plain)
                            .foregroundStyle(CrabrixTheme.coral)
                            .accessibilityLabel("Delete index \(index.name)")
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .crabrixPanel(cornerRadius: 10)
    }

    private func tableActions(_ table: SQLiteTable) -> some View {
        VStack(spacing: 8) {
            if !table.isView {
                Button { newName = table.name; prompt = .renameTable(table.name) } label: {
                    Label("Rename Table…", systemImage: "pencil").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("schema-rename-table")
                Button(role: .destructive) { prompt = .emptyTable(table.name) } label: {
                    Label("Delete All Rows…", systemImage: "eraser").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            Button(role: .destructive) { prompt = .dropTable(table) } label: {
                Label(table.isView ? "Drop View…" : "Drop Table…", systemImage: "trash").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("schema-drop-table")
        }
        .padding(.top, 6)
    }

    private var indexSheet: some View {
        NavigationStack {
            Form {
                if !indexColumns.isEmpty {
                    Section("Index order") {
                        ForEach(indexColumns, id: \.self) { column in
                            Button {
                                indexColumns.removeAll { $0 == column }
                            } label: {
                                Label(column, systemImage: "minus.circle")
                                    .font(.system(size: 15, design: .monospaced))
                                    .foregroundStyle(CrabrixTheme.primary)
                            }
                            .accessibilityHint("Removes the column from the index")
                        }
                        .onMove { offsets, destination in
                            indexColumns.move(fromOffsets: offsets, toOffset: destination)
                        }
                    }
                }
                let available = model.columns.filter { !indexColumns.contains($0.name) }
                if !available.isEmpty {
                    Section("Add columns") {
                        ForEach(available) { column in
                            Button {
                                indexColumns.append(column.name)
                            } label: {
                                Label(column.name, systemImage: "plus.circle")
                                    .font(.system(size: 15, design: .monospaced))
                                    .foregroundStyle(CrabrixTheme.primary)
                            }
                        }
                    }
                }
                Toggle("UNIQUE", isOn: $indexUnique)
                if let table, !indexColumns.isEmpty {
                    Section("SQL preview") {
                        Text(SQLiteBrowserConnection.createIndexSQL(on: table.name, columns: indexColumns, unique: indexUnique))
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                            .accessibilityIdentifier("index-sql-preview")
                    }
                }
                Section {
                    Text("Put the column you filter with = first, then the one you sort or compare by.")
                        .font(.caption).foregroundStyle(CrabrixTheme.muted)
                }
            }
            .navigationTitle("Create Index")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { prompt = nil } }
                ToolbarItem(placement: .primaryAction) {
                    EditButton().disabled(indexColumns.count < 2)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") { Task { await perform(.createIndex) } }
                        .bold()
                        .disabled(indexColumns.isEmpty)
                        .accessibilityIdentifier("index-create")
                }
            }
        }
    }

    // MARK: Prompts

    private var title: String {
        guard let prompt else { return "" }
        switch prompt {
        case .renameTable: return "Rename Table"
        case .renameColumn: return "Rename Column"
        case let .dropColumn(name): return "Delete column \(name)?"
        case let .dropTable(table): return "Drop \(table.name)?"
        case let .emptyTable(name): return "Delete every row of \(name)?"
        case .createIndex: return "Create Index"
        case let .dropIndex(name): return "Delete index \(name)?"
        }
    }

    private func message(_ prompt: Prompt) -> String {
        switch prompt {
        case .renameTable: "Foreign keys, indexes and triggers follow the new name."
        case .renameColumn: "Indexes, triggers and views that use the column follow the new name."
        case .dropColumn: "Its values are removed for good. SQLite refuses if an index, a key or a view uses the column."
        case .dropTable: "The table and every row are removed for good."
        case .emptyTable: "The table stays; its rows are removed for good."
        case .createIndex: ""
        case .dropIndex: "Queries that used it read the table instead."
        }
    }

    private func confirmLabel(_ prompt: Prompt) -> String {
        switch prompt {
        case .dropTable: "Drop"
        case .emptyTable: "Delete Rows"
        default: "Delete"
        }
    }

    private func perform(_ prompt: Prompt) async {
        let name = newName
        let columns = indexColumns
        let unique = indexUnique
        var message: String?
        switch prompt {
        case let .renameTable(table):
            message = await model.change("Renamed \(table) to \(name).", select: name) { try $0.renameTable(table, to: name) }
        case let .renameColumn(column):
            guard let table = table?.name else { return }
            message = await model.change("Renamed \(column) to \(name).") { try $0.renameColumn(column, in: table, to: name) }
        case let .dropColumn(column):
            guard let table = table?.name else { return }
            message = await model.change("Deleted column \(column).") { try $0.dropColumn(column, from: table) }
        case let .dropTable(table):
            message = await model.change("Dropped \(table.name).", select: "") { try $0.dropTable(table) }
        case let .emptyTable(table):
            message = await model.change("Deleted every row of \(table).") { _ = try $0.emptyTable(table) }
        case .createIndex:
            guard let table = table?.name else { return }
            message = await model.change("Created an index on \(columns.joined(separator: ", ")).") {
                try $0.createIndex(on: table, columns: columns, unique: unique)
            }
            self.prompt = nil
        case let .dropIndex(index):
            message = await model.change("Deleted index \(index).") { try $0.dropIndex(index) }
        }
        failure = message
    }
}

/// An SQL editor that runs against the database and shows rows or how many
/// rows changed, and explains how SQLite will run a query.
struct DatabaseSQLPane: View {
    @ObservedObject var model: DatabaseBrowserModel

    private var isEmpty: Bool { model.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            SQLTextEditor(text: $model.query,
                          placeholder: "select * from \(model.selectedTable?.name ?? "table") limit 20;")
                .frame(minHeight: 96, maxHeight: 170)
                .background(CrabrixTheme.panel)
            HStack(alignment: .center, spacing: 8) {
                if let message = model.planMessage ?? model.queryMessage {
                    Text(message)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(model.plan != nil ? CrabrixTheme.amber
                                         : model.queryResult == nil ? CrabrixTheme.coral : CrabrixTheme.mint)
                        .lineLimit(3)
                        .accessibilityIdentifier("database-sql-message")
                }
                Spacer()
                Button {
                    dismissKeyboard()
                    Task { await model.explainQuery() }
                } label: {
                    Label("Explain", systemImage: "list.bullet.indent")
                        .font(.system(size: 14, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .tint(CrabrixTheme.amber)
                .disabled(isEmpty || model.isWorking)
                .accessibilityIdentifier("database-explain")
                Button {
                    dismissKeyboard()
                    model.clearPlan()
                    Task { await model.runQuery() }
                } label: {
                    Label("Run", systemImage: "play.fill")
                        .font(.system(size: 14, weight: .bold))
                }
                .buttonStyle(.borderedProminent)
                .tint(CrabrixTheme.mint)
                .foregroundStyle(CrabrixTheme.onAccent)
                .disabled(isEmpty || model.isWorking)
                .accessibilityIdentifier("database-run")
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            Rectangle().fill(CrabrixTheme.border).frame(height: 1)
            if let plan = model.plan {
                DatabaseQueryPlanView(steps: plan)
            } else if let result = model.queryResult, result.isQuery {
                DatabaseResultGrid(result: result, onTap: nil)
            } else {
                Spacer()
            }
        }
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

/// EXPLAIN QUERY PLAN as a tree: full scans in amber, index searches in green,
/// temporary sorts flagged, each line with what it means.
struct DatabaseQueryPlanView: View {
    let steps: [SQLiteQueryPlanStep]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text("QUERY PLAN")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(CrabrixTheme.muted)
                ForEach(steps.flatMap(\.flattened), id: \.step.id) { item in
                    row(item.step, depth: item.depth)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("database-plan")
    }

    private func row(_ step: SQLiteQueryPlanStep, depth: Int) -> some View {
        let (icon, tint): (String, Color) = switch step.kind {
        case .scan: ("exclamationmark.triangle.fill", CrabrixTheme.amber)
        case .search: ("bolt.fill", CrabrixTheme.mint)
        case .temporary: ("arrow.up.arrow.down", CrabrixTheme.amber)
        case .other: ("circle.fill", CrabrixTheme.muted)
        }
        return HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: step.kind == .other ? 6 : 12, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 16, height: 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(step.detail)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(CrabrixTheme.primary)
                    .fixedSize(horizontal: false, vertical: true)
                if let explanation = step.explanation {
                    Text(explanation).font(.caption).foregroundStyle(CrabrixTheme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(step.kind == .other ? 0.05 : 0.10), in: RoundedRectangle(cornerRadius: 9))
        .padding(.leading, CGFloat(depth) * 18)
        .accessibilityElement(children: .combine)
    }
}
