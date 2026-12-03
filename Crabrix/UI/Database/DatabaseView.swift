import SwiftUI
import UniformTypeIdentifiers

/// Browses and edits one project database: its tables' rows, their schema,
/// and SQL. Changes made in the terminal appear after Reload, and the
/// terminal sees every change made here at once.
struct DatabaseView: View {
    let entry: ProjectDatabaseDirectory.Entry
    let onOpenInTerminal: () -> Void
    var onDelete: (() -> Void)?
    @StateObject private var model: DatabaseBrowserModel
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingDelete = false
    private enum Designer: Identifiable {
        case newTable, addColumn(String)
        var id: String { switch self { case .newTable: "new"; case let .addColumn(table): "add-" + table } }
    }
    @State private var designer: Designer?
    @State private var choosingImport = false
    @State private var pendingCSV: (name: String, table: CSVTable)?
    @State private var importFailure: String?

    init(entry: ProjectDatabaseDirectory.Entry, onOpenInTerminal: @escaping () -> Void, onDelete: (() -> Void)? = nil) {
        self.entry = entry
        self.onOpenInTerminal = onOpenInTerminal
        self.onDelete = onDelete
        _model = StateObject(wrappedValue: DatabaseBrowserModel(name: entry.name, url: entry.url))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                Rectangle().fill(CrabrixTheme.border).frame(height: 1)
                content
            }
            .background(CrabrixTheme.editor.ignoresSafeArea())
            .foregroundStyle(CrabrixTheme.primary)
            .navigationTitle(entry.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
        }
        .task { await model.reload() }
        .sheet(item: $model.editing) { edit in
            DatabaseRowEditor(
                edit: edit, columns: model.columns, table: model.selectedTable?.name ?? "",
                onSave: { await model.save($0) }, onDelete: { await model.delete($0) }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $designer, onDismiss: nil) { purpose in
            switch purpose {
            case .newTable:
                DatabaseTableDesigner(purpose: .newTable, targets: model.graph.nodes,
                                      onCreate: { await model.createTable($0) })
            case let .addColumn(table):
                DatabaseTableDesigner(purpose: .addColumn(table: table), targets: model.graph.nodes,
                                      onAddColumn: { column in
                                          await model.change("Added column \(column.name).") { try $0.addColumn(column, to: table) }
                                      })
            }
        }
        .sheet(isPresented: Binding(get: { pendingCSV != nil }, set: { if !$0 { pendingCSV = nil } })) {
            if let pendingCSV {
                DatabaseImportSheet(fileName: pendingCSV.name, csv: pendingCSV.table, tables: model.tables,
                                    selected: model.selectedTable?.name) { target in
                    await model.importCSV(pendingCSV.table, into: target)
                }
            }
        }
        .fileImporter(isPresented: $choosingImport, allowedContentTypes: UTType.databaseImports) { result in
            Task { await openImport(result) }
        }
        .alert("Cannot import", isPresented: Binding(get: { importFailure != nil }, set: { if !$0 { importFailure = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importFailure ?? "")
        }
        .onChange(of: model.mode) { _, mode in
            model.notice = nil
            if mode == .diagram { Task { await model.loadGraph() } }
        }
        .alert("Delete \(entry.name)?", isPresented: $confirmingDelete) {
            Button("Delete", role: .destructive) { onDelete?() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Its tables and rows are removed for good.")
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarLeading) {
            Menu {
                Button("New Table…", systemImage: "plus.rectangle.on.rectangle") { openDesigner(.newTable) }
                    .accessibilityIdentifier("database-new-table")
                Button("Import CSV or SQL File…", systemImage: "square.and.arrow.down") { choosingImport = true }
                    .accessibilityIdentifier("database-import")
                Divider()
                Button("Open in the Terminal", systemImage: "terminal", action: onOpenInTerminal)
                ShareLink(item: entry.url) { Label("Share Database File", systemImage: "square.and.arrow.up") }
                if onDelete != nil {
                    Button("Delete Database…", systemImage: "trash", role: .destructive) { confirmingDelete = true }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .accessibilityLabel("Database actions")
            .accessibilityIdentifier("database-actions")
            Button { Task { await model.reload() } } label: {
                Image(systemName: "arrow.clockwise")
            }
            .accessibilityLabel("Reload")
            .accessibilityIdentifier("database-reload")
        }
        CrabrixModalCloseAction(label: "Close database") { dismiss() }
    }

    @ViewBuilder
    private var content: some View {
        if let failure = model.openFailure {
            ContentUnavailableView("Cannot open this database", systemImage: "cylinder.split.1x2", description: Text(failure))
        } else if !model.hasLoaded {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if model.tables.isEmpty && model.mode != .sql {
            ContentUnavailableView {
                Label("No tables yet", systemImage: "tablecells")
            } description: {
                Text("Design a table, import a CSV or .sql file, or write SQL. The terminal opens the same file with sqlite3 \(entry.name).")
            } actions: {
                Button("Create Table") { openDesigner(.newTable) }
                    .buttonStyle(.borderedProminent).tint(CrabrixTheme.cyan).foregroundStyle(CrabrixTheme.onAccent)
                    .accessibilityIdentifier("database-empty-create-table")
                Button("Import CSV or SQL File") { choosingImport = true }
                Button("Write SQL") { model.mode = .sql }
            }
        } else {
            VStack(spacing: 0) {
                if let notice = model.notice {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(CrabrixTheme.mint)
                        Text(notice).font(.system(size: 13, weight: .medium)).lineLimit(3)
                        Spacer(minLength: 0)
                        Button { model.notice = nil } label: { Image(systemName: "xmark") }
                            .buttonStyle(.plain).foregroundStyle(CrabrixTheme.muted)
                            .accessibilityLabel("Dismiss")
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(CrabrixTheme.mint.opacity(0.10))
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("database-notice")
                }
                switch model.mode {
                case .data: dataPane
                case .schema:
                    DatabaseSchemaPane(model: model, onAddColumn: {
                        if let table = model.selectedTable?.name { openDesigner(.addColumn(table)) }
                    })
                case .diagram:
                    DatabaseDiagramView(graph: model.graph, selected: model.selectedTable?.name) { table in
                        Task {
                            await model.select(table)
                            model.mode = .data
                        }
                    }
                case .sql: DatabaseSQLPane(model: model)
                }
            }
        }
    }

    /// The designer lists tables as foreign key targets, so they are read first.
    private func openDesigner(_ purpose: Designer) {
        Task {
            await model.loadGraph()
            designer = purpose
        }
    }

    private func openImport(_ result: Result<URL, any Error>) async {
        guard case let .success(url) = result else {
            if case let .failure(error) = result { importFailure = error.localizedDescription }
            return
        }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let values = try url.resourceValues(forKeys: [.fileSizeKey])
            guard (values.fileSize ?? 0) <= 8 * 1024 * 1024 else {
                importFailure = "The file is larger than 8 MB, the most a project database holds."
                return
            }
            let data = try Data(contentsOf: url)
            guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                importFailure = "The file is not text."
                return
            }
            if url.pathExtension.lowercased() == "sql" {
                if let message = await model.runScript(text, named: url.lastPathComponent) { importFailure = message }
            } else {
                pendingCSV = (url.lastPathComponent, try CSVTable.parse(text))
            }
        } catch {
            importFailure = error.localizedDescription
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Menu {
                Button("New Table…", systemImage: "plus") { openDesigner(.newTable) }
                Divider()
                ForEach(model.tables) { table in
                    Button { Task { await model.select(table.name) } } label: {
                        Label("\(table.name)  (\(table.rows))",
                              systemImage: model.selectedTable?.name == table.name ? "checkmark" : table.isView ? "eye" : "tablecells")
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: model.selectedTable?.isView == true ? "eye" : "tablecells").foregroundStyle(CrabrixTheme.blue)
                    Text(model.selectedTable?.name ?? "No tables")
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                        .foregroundStyle(CrabrixTheme.primary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if let table = model.selectedTable {
                        Text("\(table.rows) row\(table.rows == 1 ? "" : "s")" + (table.isEditable ? "" : " · read-only"))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(CrabrixTheme.muted)
                            .fixedSize()
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 11, weight: .semibold)).foregroundStyle(CrabrixTheme.muted)
                }
                .padding(.horizontal, 10)
                .frame(height: 36)
                .crabrixPanel(cornerRadius: 9)
            }
            .accessibilityLabel("Table: \(model.selectedTable?.name ?? "none")")
            .accessibilityIdentifier("database-table-picker")
            Picker("View", selection: $model.mode) {
                ForEach(DatabaseBrowserModel.Mode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("database-mode")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(CrabrixTheme.panel)
    }

    // MARK: Data

    private var dataPane: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(CrabrixTheme.muted)
                TextField("Filter rows", text: $model.filter)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit { Task { await model.applyFilter() } }
                    .accessibilityIdentifier("database-filter")
                if !model.filter.isEmpty {
                    Button {
                        model.filter = ""
                        Task { await model.applyFilter() }
                    } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain)
                        .foregroundStyle(CrabrixTheme.muted)
                        .accessibilityLabel("Clear filter")
                }
                if model.canEditRows {
                    Button(action: model.startAdding) {
                        Label("Add Row", systemImage: "plus")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .buttonStyle(.bordered)
                    .tint(CrabrixTheme.mint)
                    .accessibilityIdentifier("database-add-row")
                }
            }
            .font(.system(size: 15))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            Rectangle().fill(CrabrixTheme.border).frame(height: 1)
            if let failure = model.failure {
                Text(failure)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(CrabrixTheme.coral)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            DatabaseResultGrid(
                result: model.page.result,
                onTap: model.canEditRows ? { model.startEditing(row: $0) } : nil,
                onDuplicate: model.canEditRows ? { index in Task { model.failureNotice(await model.duplicate(row: index)) } } : nil,
                onDelete: model.canEditRows ? { index in Task { model.failureNotice(await model.delete(row: index)) } } : nil
            )
            if model.canShowMore {
                Button("Show \(SQLiteBrowserConnection.pageSize) More") { Task { await model.showMore() } }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(CrabrixTheme.blue)
                    .padding(10)
                    .accessibilityIdentifier("database-show-more")
            }
        }
    }
}
