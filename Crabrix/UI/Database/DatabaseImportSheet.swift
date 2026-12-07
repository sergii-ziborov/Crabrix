import SwiftUI
import UniformTypeIdentifiers

/// A CSV file chosen for import: its first rows, and the table it goes into,
/// either a new one typed from the values or an existing one matched by header.
struct DatabaseImportSheet: View {
    let fileName: String
    let text: String
    let tables: [SQLiteTable]
    let onImport: (CSVTable, String) async -> String?

    @Environment(\.dismiss) private var dismiss
    @State private var intoExisting = false
    @State private var newName: String
    @State private var existing: String
    @State private var separator: Character?
    @State private var csv: CSVTable?
    @State private var failure: String?
    @State private var isImporting = false

    init(fileName: String, text: String, tables: [SQLiteTable], selected: String?,
         onImport: @escaping (CSVTable, String) async -> String?) {
        self.fileName = fileName
        self.text = text
        self.tables = tables.filter { !$0.isView }
        self.onImport = onImport
        let suggested = CSVTable.tableName(fromFile: fileName)
        let match = tables.first { !$0.isView && $0.name.caseInsensitiveCompare(suggested) == .orderedSame }
        _newName = State(initialValue: match == nil ? suggested : suggested + "_import")
        _existing = State(initialValue: match?.name ?? selected ?? tables.first?.name ?? "")
        _intoExisting = State(initialValue: match != nil)
    }

    private func preview(for csv: CSVTable) -> SQLiteResult {
        SQLiteResult(columns: csv.header, rows: csv.rows.prefix(8).map { row in
            csv.header.indices.map { index in
                let text = index < row.count ? row[index] : ""
                return text.isEmpty ? .null : .text(text)
            }
        })
    }

    private var target: String { intoExisting ? existing : newName.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                Form {
                    if let failure {
                        Text(failure)
                            .font(.system(size: 13, design: .monospaced))
                            .foregroundStyle(CrabrixTheme.coral)
                            .accessibilityIdentifier("import-error")
                    }
                    Section {
                        Picker("Separator", selection: $separator) {
                            Text("Automatic").tag(nil as Character?)
                            Text("Comma (,)").tag(Optional<Character>(","))
                            Text("Semicolon (;)").tag(Optional<Character>(";"))
                            Text("Tab").tag(Optional<Character>("\t"))
                        }
                        .disabled(isImporting)
                        .accessibilityIdentifier("import-separator")
                        if let csv {
                            if separator == nil {
                                LabeledContent("Detected separator", value: csv.delimiter == "\t" ? "Tab" : String(csv.delimiter))
                            }
                            LabeledContent("Rows", value: "\(csv.rows.count)")
                            LabeledContent("Columns", value: "\(csv.header.count)")
                        }
                    } header: {
                        Text(fileName).font(.caption.monospaced())
                    }
                    Section("Import into") {
                        Picker("Into", selection: $intoExisting) {
                            Text("New table").tag(false)
                            Text("Existing table").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .disabled(tables.isEmpty)
                        if intoExisting {
                            Picker("Table", selection: $existing) {
                                ForEach(tables) { Text($0.name).tag($0.name) }
                            }
                            Text("Header names are matched to columns; other columns are left out. Empty cells become NULL.")
                                .font(.caption).foregroundStyle(CrabrixTheme.muted)
                        } else {
                            TextField("table name", text: $newName)
                                .font(.system(size: 15, design: .monospaced))
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .accessibilityIdentifier("import-table-name")
                            if let csv {
                                Text(csv.header.indices.map { "\(csv.header[$0]) \(csv.inferredType(column: $0))" }.joined(separator: ", "))
                                    .font(.caption.monospaced())
                                    .foregroundStyle(CrabrixTheme.violet)
                            }
                            Text("Types come from the values: INTEGER, REAL or TEXT. Empty cells become NULL.")
                                .font(.caption).foregroundStyle(CrabrixTheme.muted)
                        }
                    }
                    if let csv {
                        let result = preview(for: csv)
                        Section("First rows") {
                            DatabaseResultGrid(result: result, onTap: nil)
                                .frame(height: min(CGFloat(result.rows.count + 1) * 34 + 4, 310))
                                .listRowInsets(EdgeInsets())
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .background(CrabrixTheme.background.ignoresSafeArea())
            .navigationTitle("Import CSV")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: separator, initial: true) { _, selected in
                do {
                    csv = try CSVTable.parse(text, delimiter: selected)
                    failure = nil
                } catch {
                    csv = nil
                    failure = error.localizedDescription
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Import") {
                        guard let csv else { return }
                        let table = target
                        Task {
                            isImporting = true
                            defer { isImporting = false }
                            if let message = await onImport(csv, table) { failure = message } else { dismiss() }
                        }
                    }
                    .bold()
                    .disabled(csv == nil || target.isEmpty || isImporting)
                    .accessibilityIdentifier("import-confirm")
                }
            }
        }
    }
}

extension UTType {
    /// What Import accepts: CSV and TSV for rows, .sql for statements.
    static let databaseImports: [UTType] = [.commaSeparatedText, .tabSeparatedText, .plainText,
                                            UTType(filenameExtension: "sql") ?? .plainText]
}
