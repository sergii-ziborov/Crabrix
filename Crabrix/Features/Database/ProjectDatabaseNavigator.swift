import Foundation

/// The project's SQLite databases as the file navigator lists them: the same
/// files `sqlite3 name.db` uses in the project terminal.
@MainActor
final class ProjectDatabaseNavigator: ObservableObject {
    @Published private(set) var projectID: UUID?
    @Published private(set) var entries: [ProjectDatabaseDirectory.Entry] = []
    /// The database shown in the browser.
    @Published var opened: ProjectDatabaseDirectory.Entry?
    @Published var isCreating = false
    private var pendingOpen: ProjectDatabaseDirectory.Entry?
    private let base: URL?

    init(base: URL? = nil) {
        self.base = base
    }

    func attach(projectID: UUID) {
        guard projectID != self.projectID else { return refresh() }
        self.projectID = projectID
        opened = nil
        isCreating = false
        pendingOpen = nil
        refresh()
    }

    func refresh() {
        guard let projectID else { entries = []; return }
        let listed = ProjectDatabaseDirectory.list(projectID: projectID, base: base)
        if listed != entries { entries = listed }
    }

    /// Creates a database from a typed name; returns an error message, or nil
    /// when created. The new database opens once the New Database sheet closes.
    func create(named raw: String) -> String? {
        guard let projectID else { return "Open a project first." }
        do {
            let entry = try ProjectDatabaseDirectory.create(
                projectID: projectID, name: ProjectDatabaseDirectory.newDatabaseName(raw), base: base)
            refresh()
            pendingOpen = entry
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    /// Opens the database created in the sheet that just closed.
    func openPending() {
        if let pendingOpen { opened = pendingOpen }
        pendingOpen = nil
    }

    func delete(_ entry: ProjectDatabaseDirectory.Entry) -> String? {
        guard let projectID else { return "Open a project first." }
        do {
            try ProjectDatabaseDirectory.delete(projectID: projectID, name: entry.name, base: base)
            if opened?.name == entry.name { opened = nil }
            refresh()
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}
