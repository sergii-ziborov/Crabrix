import SwiftUI

/// Designs a new table column by column, shows the CREATE TABLE it will run,
/// and creates it. The same column form adds a column to an existing table.
struct DatabaseTableDesigner: View {
    enum Purpose: Equatable {
        case newTable
        case addColumn(table: String)
    }

    let purpose: Purpose
    /// Tables and their columns, offered as foreign key targets.
    let targets: [SQLiteSchemaGraph.Node]
    let onCreate: (SQLiteTableDefinition) async -> String?
    let onAddColumn: (SQLiteColumnDefinition) async -> String?

    @Environment(\.dismiss) private var dismiss
    @State private var definition = SQLiteTableDefinition()
    @State private var column = SQLiteColumnDefinition(name: "", type: "TEXT")
    @State private var failure: String?
    @State private var isSaving = false

    init(purpose: Purpose, targets: [SQLiteSchemaGraph.Node],
         onCreate: @escaping (SQLiteTableDefinition) async -> String? = { _ in nil },
         onAddColumn: @escaping (SQLiteColumnDefinition) async -> String? = { _ in nil }) {
        self.purpose = purpose
        self.targets = targets
        self.onCreate = onCreate
        self.onAddColumn = onAddColumn
    }

    private var isNewTable: Bool { purpose == .newTable }

    private var previewSQL: String {
        switch purpose {
        case .newTable: definition.sql
        case let .addColumn(table): "ALTER TABLE \(SQLiteBrowserConnection.quote(table)) ADD COLUMN \(column.sql);"
        }
    }

    private var problems: [String] {
        switch purpose {
        case .newTable: return definition.problems
        case .addColumn:
            if column.name.trimmingCharacters(in: .whitespaces).isEmpty { return ["Name the column."] }
            if column.notNull && column.defaultValue.trimmingCharacters(in: .whitespaces).isEmpty {
                return ["A NOT NULL column added to a table needs a DEFAULT for the rows already there."]
            }
            return []
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let failure {
                    Text(failure)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(CrabrixTheme.coral)
                        .accessibilityIdentifier("table-designer-error")
                }
                if isNewTable {
                    Section("Table") {
                        TextField("tasks", text: $definition.name)
                            .font(.system(size: 16, weight: .semibold, design: .monospaced))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("table-designer-name")
                        Toggle("STRICT (types are enforced)", isOn: $definition.strict)
                    }
                    ForEach($definition.columns) { $item in
                        Section {
                            ColumnForm(column: $item, targets: targets, allowsKey: true)
                            Button("Remove Column", role: .destructive) {
                                definition.columns.removeAll { $0.id == item.id }
                            }
                            .font(.subheadline)
                        } header: {
                            Text(item.name.isEmpty ? "Column" : item.name).font(.caption.monospaced())
                        }
                    }
                    Section {
                        Button {
                            definition.columns.append(SQLiteColumnDefinition(name: "", type: "TEXT"))
                        } label: {
                            Label("Add Column", systemImage: "plus.circle.fill")
                        }
                        .accessibilityIdentifier("table-designer-add-column")
                    }
                } else {
                    Section("Column") {
                        ColumnForm(column: $column, targets: targets, allowsKey: false)
                    }
                }
                Section {
                    Text(SyntaxTheme.attributedString(previewSQL, filePath: "table.sql", fontSize: 12.5))
                        .textSelection(.enabled)
                        .accessibilityIdentifier("table-designer-sql")
                    if let problem = problems.first {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(CrabrixTheme.amber)
                    }
                } header: {
                    Text("SQL that will run")
                }
            }
            .scrollContentBackground(.hidden)
            .background(CrabrixTheme.background.ignoresSafeArea())
            .navigationTitle(isNewTable ? "New Table" : "Add Column")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isNewTable ? "Create" : "Add") { Task { await save() } }
                        .bold()
                        .disabled(!problems.isEmpty || isSaving)
                        .accessibilityIdentifier("table-designer-save")
                }
            }
        }
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        let message: String?
        switch purpose {
        case .newTable: message = await onCreate(definition)
        case .addColumn: message = await onAddColumn(column)
        }
        if let message { failure = message } else { dismiss() }
    }
}

/// One column: name, type, key and constraints, and a foreign key.
private struct ColumnForm: View {
    @Binding var column: SQLiteColumnDefinition
    let targets: [SQLiteSchemaGraph.Node]
    let allowsKey: Bool

    private var targetColumns: [SQLiteColumn] {
        targets.first { $0.table.name == column.referencesTable }?.columns ?? []
    }

    var body: some View {
        TextField("column name", text: $column.name)
            .font(.system(size: 15, design: .monospaced))
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .accessibilityIdentifier("column-name")
        Picker("Type", selection: $column.type) {
            ForEach(SQLiteColumnDefinition.types, id: \.self) { type in
                Text(type.isEmpty ? "any" : type).tag(type)
            }
        }
        if allowsKey {
            Toggle("Primary key", isOn: $column.primaryKey)
            if column.primaryKey && column.type == "INTEGER" {
                Toggle("AUTOINCREMENT (never reuse ids)", isOn: $column.autoIncrement)
            }
        }
        if !column.primaryKey {
            Toggle("NOT NULL", isOn: $column.notNull)
            if allowsKey { Toggle("UNIQUE", isOn: $column.unique) }
        }
        LabeledContent("Default") {
            TextField("none", text: $column.defaultValue)
                .multilineTextAlignment(.trailing)
                .font(.system(size: 15, design: .monospaced))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
        LabeledContent("Check") {
            TextField("e.g. length(name) > 0", text: $column.check)
                .multilineTextAlignment(.trailing)
                .font(.system(size: 15, design: .monospaced))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
        if !targets.isEmpty {
            Picker("References", selection: Binding(
                get: { column.referencesTable },
                set: { table in
                    column.referencesTable = table
                    let columns = targets.first { $0.table.name == table }?.columns ?? []
                    column.referencesColumn = columns.first(where: \.primaryKey)?.name ?? columns.first?.name ?? ""
                    if !table.isEmpty, let key = columns.first(where: \.primaryKey) { column.type = key.type.isEmpty ? column.type : key.type }
                }
            )) {
                Text("nothing").tag("")
                ForEach(targets.filter { !$0.table.isView }) { node in
                    Text(node.table.name).tag(node.table.name)
                }
            }
            .accessibilityIdentifier("column-references")
            if !column.referencesTable.isEmpty {
                Picker("Column", selection: $column.referencesColumn) {
                    ForEach(targetColumns) { target in Text(target.name).tag(target.name) }
                }
                Picker("On delete", selection: $column.onDelete) {
                    ForEach(SQLiteColumnDefinition.referenceActions, id: \.self) { Text($0).tag($0) }
                }
            }
        }
    }
}
