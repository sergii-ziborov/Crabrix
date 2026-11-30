import SwiftUI

/// Columns of the selected table with type, NOT NULL and primary key, and the
/// statement that created it.
struct DatabaseSchemaPane: View {
    let table: SQLiteTable?
    let columns: [SQLiteColumn]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let table {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(columns) { column in
                            columnRow(column)
                            if column.id != columns.last?.id {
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
                    Text("CREATE STATEMENT")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(CrabrixTheme.muted)
                    Text(table.sql)
                        .font(.system(size: 12.5, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .crabrixPanel(cornerRadius: 10)
                }
            }
            .padding(12)
        }
    }

    private func columnRow(_ column: SQLiteColumn) -> some View {
        HStack(spacing: 8) {
            Image(systemName: column.primaryKey ? "key.fill" : "circle.fill")
                .font(.system(size: column.primaryKey ? 11 : 5))
                .foregroundStyle(column.primaryKey ? CrabrixTheme.amber : CrabrixTheme.muted)
                .frame(width: 14)
                .accessibilityHidden(true)
            Text(column.name).font(.system(size: 14, weight: .semibold, design: .monospaced))
            Spacer()
            Text(column.type.isEmpty ? "any" : column.type)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(CrabrixTheme.violet)
            if column.notNull {
                Text("NOT NULL").font(.system(size: 10, weight: .bold)).foregroundStyle(CrabrixTheme.muted)
            }
        }
        .padding(.vertical, 9)
        .padding(.horizontal, 12)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(column.name), \(column.type.isEmpty ? "any type" : column.type)"
                + (column.primaryKey ? ", primary key" : "") + (column.notNull ? ", not null" : "")
        )
    }
}

/// An SQL editor that runs against the database and shows rows, or how many
/// rows changed; the tables reload afterwards.
struct DatabaseSQLPane: View {
    @ObservedObject var model: DatabaseBrowserModel
    @FocusState private var isEditing: Bool

    var body: some View {
        VStack(spacing: 0) {
            TextEditor(text: $model.query)
                .font(.system(size: 14, design: .monospaced))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .scrollContentBackground(.hidden)
                .focused($isEditing)
                .frame(minHeight: 90, maxHeight: 160)
                .padding(8)
                .background(CrabrixTheme.panel)
                .overlay(alignment: .topLeading) {
                    if model.query.isEmpty {
                        Text("select * from \(model.selectedTable?.name ?? "table") limit 20;")
                            .font(.system(size: 14, design: .monospaced))
                            .foregroundStyle(CrabrixTheme.muted)
                            .padding(.horizontal, 13).padding(.vertical, 16)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityLabel("SQL")
                .accessibilityIdentifier("database-sql")
            HStack(alignment: .center, spacing: 10) {
                if let message = model.queryMessage {
                    Text(message)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(model.queryResult == nil ? CrabrixTheme.coral : CrabrixTheme.mint)
                        .lineLimit(3)
                        .accessibilityIdentifier("database-sql-message")
                }
                Spacer()
                Button {
                    isEditing = false
                    Task { await model.runQuery() }
                } label: {
                    Label("Run", systemImage: "play.fill")
                        .font(.system(size: 14, weight: .bold))
                }
                .buttonStyle(.borderedProminent)
                .tint(CrabrixTheme.mint)
                .foregroundStyle(CrabrixTheme.onAccent)
                .disabled(model.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.isWorking)
                .accessibilityIdentifier("database-run")
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            Rectangle().fill(CrabrixTheme.border).frame(height: 1)
            if let result = model.queryResult, result.isQuery {
                DatabaseResultGrid(result: result, onTap: nil)
            } else {
                Spacer()
            }
        }
    }
}
