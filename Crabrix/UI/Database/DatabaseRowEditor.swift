import SwiftUI

/// Edits one row, or a new one; a NULL switch per column keeps NULL apart
/// from empty text. Blob columns are left as they are.
struct DatabaseRowEditor: View {
    @State var edit: DatabaseBrowserModel.RowEdit
    let columns: [SQLiteColumn]
    let table: String
    let onSave: (DatabaseBrowserModel.RowEdit) async -> String?
    let onDelete: (DatabaseBrowserModel.RowEdit) async -> String?
    @Environment(\.dismiss) private var dismiss
    @State private var failure: String?
    @State private var confirmingDelete = false
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            Form {
                if let failure {
                    Text(failure)
                        .foregroundStyle(CrabrixTheme.coral)
                        .font(.system(size: 13, design: .monospaced))
                        .accessibilityIdentifier("database-row-error")
                }
                ForEach(columns) { column in
                    Section {
                        field(column)
                    } header: {
                        Text(column.name + (column.primaryKey ? "  ·  primary key" : "") + (column.type.isEmpty ? "" : "  ·  \(column.type)"))
                            .font(.caption.monospaced())
                    }
                }
                if edit.rowID != nil {
                    Section {
                        Button("Delete Row", role: .destructive) { confirmingDelete = true }
                            .accessibilityIdentifier("database-delete-row")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(CrabrixTheme.background.ignoresSafeArea())
            .navigationTitle(edit.rowID == nil ? "New Row in \(table)" : "Edit Row")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    CrabrixModalSaveButton(isSaving: isSaving) { Task { await finish(onSave) } }
                        .disabled(isSaving)
                        .accessibilityIdentifier("database-save-row")
                }
            }
            .alert("Delete this row?", isPresented: $confirmingDelete) {
                Button("Delete", role: .destructive) { Task { await finish(onDelete) } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The row is removed from \(table).")
            }
        }
    }

    private func field(_ column: SQLiteColumn) -> some View {
        let isNull = edit.nulls.contains(column.name)
        let isBlob = edit.rowID != nil && edit.fields[column.name] == nil && !isNull
        return HStack {
            if isBlob {
                Text("BLOB · kept as it is").font(.system(size: 15, design: .monospaced)).foregroundStyle(CrabrixTheme.muted)
                Spacer()
            } else {
                TextField(isNull ? "NULL" : column.type.isEmpty ? "value" : column.type, text: Binding(
                    get: { edit.fields[column.name] ?? "" },
                    set: { edit.fields[column.name] = $0; edit.nulls.remove(column.name) }
                ), axis: .vertical)
                .font(.system(size: 15, design: .monospaced))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType([.integer, .real].contains(column.affinity) ? .numbersAndPunctuation : .default)
                .accessibilityLabel(column.name)
                .accessibilityIdentifier("database-field-\(column.name)")
                Toggle("NULL", isOn: Binding(
                    get: { edit.nulls.contains(column.name) },
                    set: { isOn in
                        if isOn { edit.nulls.insert(column.name); edit.fields[column.name] = "" } else { edit.nulls.remove(column.name) }
                    }
                ))
                .toggleStyle(.button)
                .font(.system(size: 12, weight: .semibold))
                .tint(CrabrixTheme.violet)
                .accessibilityLabel("\(column.name) is NULL")
            }
        }
    }

    private func finish(_ action: (DatabaseBrowserModel.RowEdit) async -> String?) async {
        isSaving = true
        defer { isSaving = false }
        if let message = await action(edit) { failure = message } else { dismiss() }
    }
}
