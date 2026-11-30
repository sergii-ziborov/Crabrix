import SwiftUI
import UIKit

/// The DATABASES group of the project navigator: SQLite files the terminal's
/// `sqlite3 name.db` and `cargo run --database` use, opened in the browser.
struct ProjectDatabasesSection: View {
    @ObservedObject var navigator: ProjectDatabaseNavigator
    @State private var pendingDeletion: ProjectDatabaseDirectory.Entry?
    @State private var deletionFailure: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text("DATABASES")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(CrabrixTheme.muted)
                Spacer(minLength: 0)
                Button { navigator.isCreating = true } label: {
                    Image(systemName: "plus.circle").foregroundStyle(CrabrixTheme.mint)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("New SQLite database")
                .accessibilityIdentifier("project-new-database")
            }
            .padding(.bottom, 3)
            if navigator.entries.isEmpty {
                Text("No databases yet. Add one here, or run sqlite3 tasks.db 'CREATE TABLE …' in the terminal.")
                    .font(.caption2)
                    .foregroundStyle(CrabrixTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(navigator.entries) { entry in
                row(entry)
            }
            if let deletionFailure {
                Text(deletionFailure).font(.caption2).foregroundStyle(CrabrixTheme.coral)
            }
        }
        .onAppear(perform: navigator.refresh)
        .alert(
            "Delete \(pendingDeletion?.name ?? "database")?",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            presenting: pendingDeletion
        ) { entry in
            Button("Delete", role: .destructive) { deletionFailure = navigator.delete(entry) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Its tables and rows are removed for good. The terminal can no longer open it.")
        }
    }

    private func row(_ entry: ProjectDatabaseDirectory.Entry) -> some View {
        let isOpen = navigator.opened?.name == entry.name
        return Button { navigator.opened = entry } label: {
            HStack(spacing: 8) {
                Image(systemName: "cylinder.split.1x2.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(CrabrixTheme.cyan)
                    .frame(width: 16)
                Text(entry.name)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(CrabrixTheme.primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 4)
                Text(ByteCountFormatter.string(fromByteCount: entry.byteCount, countStyle: .file))
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(CrabrixTheme.muted)
                    .fixedSize()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(isOpen ? CrabrixTheme.cyan.opacity(0.14) : .clear)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Database \(entry.name)")
        .accessibilityHint("Opens its tables, schema and SQL")
        .accessibilityIdentifier("project-database-\(entry.name)")
        .contextMenu {
            Button { navigator.opened = entry } label: { Label("Open", systemImage: "tablecells") }
            Button(role: .destructive) { pendingDeletion = entry } label: {
                Label("Delete Database…", systemImage: "trash")
            }
        }
    }
}

/// Names a new, empty SQLite database for the project.
struct NewDatabaseSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var failure: String?
    let onCreate: (String) -> String?

    private var resolvedName: String? { try? ProjectDatabaseDirectory.newDatabaseName(name) }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Label("New SQLite Database", systemImage: "cylinder.split.1x2.fill")
                    .font(.title2.bold())
                    .foregroundStyle(CrabrixTheme.cyan)
                Text("Creates an empty database next to this project. The terminal opens the same file with sqlite3 and cargo run --database.")
                    .font(.subheadline)
                    .foregroundStyle(CrabrixTheme.muted)
                TextField("tasks.db", text: $name)
                    .font(.body.monospaced())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.done)
                    .onSubmit(create)
                    .onChange(of: name) { failure = nil }
                    .accessibilityIdentifier("new-database-name")
                Group {
                    if let failure {
                        Label(failure, systemImage: "exclamationmark.triangle.fill").foregroundStyle(CrabrixTheme.amber)
                    } else if let resolvedName {
                        Label("Terminal: sqlite3 \(resolvedName) 'SELECT …'", systemImage: "terminal")
                            .foregroundStyle(CrabrixTheme.muted)
                    } else if !name.isEmpty {
                        Label("Letters, digits, _ and - only, ending in .db or .sqlite.", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(CrabrixTheme.amber)
                    }
                }
                .font(.caption.monospaced())
                Button("Create Database", action: create)
                    .buttonStyle(.borderedProminent)
                    .tint(CrabrixTheme.cyan)
                    .foregroundStyle(CrabrixTheme.onAccent)
                    .frame(maxWidth: .infinity)
                    .disabled(resolvedName == nil)
                    .accessibilityIdentifier("new-database-create")
                Spacer()
            }
            .padding(22)
            .background(CrabrixTheme.background.ignoresSafeArea())
            .foregroundStyle(CrabrixTheme.primary)
            .toolbar {
                CrabrixModalCloseAction(label: "Close new database") { dismiss() }
            }
        }
    }

    private func create() {
        guard resolvedName != nil else { return }
        if let message = onCreate(name) { failure = message } else { dismiss() }
    }
}

extension View {
    /// Presents New Database and the database browser for the navigator.
    func projectDatabaseSheets(_ navigator: ProjectDatabaseNavigator, onOpenInTerminal: @escaping (String) -> Void) -> some View {
        modifier(ProjectDatabaseSheets(navigator: navigator, onOpenInTerminal: onOpenInTerminal))
    }
}

private struct ProjectDatabaseSheets: ViewModifier {
    @ObservedObject var navigator: ProjectDatabaseNavigator
    let onOpenInTerminal: (String) -> Void

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $navigator.isCreating, onDismiss: navigator.openPending) {
                NewDatabaseSheet(onCreate: navigator.create(named:))
                    .presentationDetents([.medium])
                    .presentationDragIndicator(.visible)
            }
            .sheet(item: $navigator.opened, onDismiss: navigator.refresh) { entry in
                DatabaseView(entry: entry, onOpenInTerminal: { onOpenInTerminal(entry.name) },
                             onDelete: { _ = navigator.delete(entry) })
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
    }
}
