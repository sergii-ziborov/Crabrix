import SwiftUI

/// An entity–relationship diagram of the database: every table and view with
/// its columns, and a line from each foreign key column to the column it
/// references. Tables that others point at stand to the left.
struct DatabaseDiagramView: View {
    let graph: SQLiteSchemaGraph
    let selected: String?
    let onOpen: (String) -> Void

    /// Nil until the reader zooms: the diagram opens fitted to the width.
    @State private var scale: CGFloat?
    @GestureState private var pinch: CGFloat = 1

    static let cardWidth: CGFloat = 210
    static let headerHeight: CGFloat = 34
    static let rowHeight: CGFloat = 24
    static let gapX: CGFloat = 80
    static let gapY: CGFloat = 26
    static let margin: CGFloat = 20

    struct Placement {
        var frames: [String: CGRect] = [:]
        var size: CGSize = .zero

        /// Where a column's row sits, on the given side of its card.
        func anchor(table: String, column: String?, columns: [SQLiteColumn], leading: Bool) -> CGPoint? {
            guard let frame = frames[table.lowercased()] else { return nil }
            let index = column.flatMap { name in columns.firstIndex { $0.name.caseInsensitiveCompare(name) == .orderedSame } }
                ?? columns.firstIndex(where: \.primaryKey) ?? 0
            let y = frame.minY + DatabaseDiagramView.headerHeight + (CGFloat(index) + 0.5) * DatabaseDiagramView.rowHeight
            return CGPoint(x: leading ? frame.minX : frame.maxX, y: y)
        }
    }

    static func placement(for graph: SQLiteSchemaGraph) -> Placement {
        var placement = Placement()
        var maxY: CGFloat = 0
        for (levelIndex, level) in graph.levels.enumerated() {
            var y = margin
            let x = margin + CGFloat(levelIndex) * (cardWidth + gapX)
            for node in level.sorted(by: { $0.table.name.localizedStandardCompare($1.table.name) == .orderedAscending }) {
                let height = headerHeight + CGFloat(max(node.columns.count, 1)) * rowHeight + 6
                placement.frames[node.table.name.lowercased()] = CGRect(x: x, y: y, width: cardWidth, height: height)
                y += height + gapY
            }
            maxY = max(maxY, y)
        }
        let columns = CGFloat(graph.levels.count)
        placement.size = CGSize(width: margin * 2 + columns * cardWidth + max(0, columns - 1) * gapX + 40,
                                height: maxY + margin)
        return placement
    }

    var body: some View {
        if graph.nodes.isEmpty {
            ContentUnavailableView("No tables to draw", systemImage: "point.3.connected.trianglepath.dotted",
                                   description: Text("Create a table and its relations appear here."))
        } else {
            let placement = Self.placement(for: graph)
            GeometryReader { geometry in
                let fit = min(1, max(0.45, geometry.size.width / max(placement.size.width, 1)))
                let zoom = min(max((scale ?? fit) * pinch, 0.4), 2.2)
                VStack(spacing: 0) {
                    legend(fit: fit)
                    ScrollView([.horizontal, .vertical]) {
                        ZStack(alignment: .topLeading) {
                            Canvas { context, _ in drawLinks(in: &context, placement: placement) }
                                .frame(width: placement.size.width, height: placement.size.height)
                            ForEach(graph.nodes) { node in
                                if let frame = placement.frames[node.table.name.lowercased()] {
                                    card(node)
                                        .frame(width: frame.width, height: frame.height, alignment: .top)
                                        .offset(x: frame.minX, y: frame.minY)
                                }
                            }
                        }
                        .frame(width: placement.size.width, height: placement.size.height, alignment: .topLeading)
                        .scaleEffect(zoom, anchor: .topLeading)
                        .frame(width: placement.size.width * zoom, height: placement.size.height * zoom, alignment: .topLeading)
                    }
                    .defaultScrollAnchor(.topLeading)
                    .gesture(MagnifyGesture().updating($pinch) { value, state, _ in state = value.magnification }
                        .onEnded { value in scale = min(max((scale ?? fit) * value.magnification, 0.4), 2.2) })
                    .accessibilityIdentifier("database-diagram")
                }
            }
        }
    }

    private func legend(fit: CGFloat) -> some View {
        HStack(spacing: 14) {
            Label("primary key", systemImage: "key.fill").foregroundStyle(CrabrixTheme.amber)
            Label("foreign key", systemImage: "link").foregroundStyle(CrabrixTheme.cyan)
            Spacer()
            Text("\(graph.nodes.count) tables · \(graph.foreignKeys.count) relations")
                .foregroundStyle(CrabrixTheme.muted)
            Button { scale = max((scale ?? fit) / 1.25, 0.4) } label: { Image(systemName: "minus.magnifyingglass") }
                .accessibilityLabel("Zoom out")
            Button { scale = min((scale ?? fit) * 1.25, 2.2) } label: { Image(systemName: "plus.magnifyingglass") }
                .accessibilityLabel("Zoom in")
            Button { scale = nil } label: { Image(systemName: "arrow.up.left.and.arrow.down.right") }
                .accessibilityLabel("Fit to width")
        }
        .font(.system(size: 11, weight: .semibold))
        .labelStyle(.titleAndIcon)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(CrabrixTheme.panel)
    }

    private func card(_ node: SQLiteSchemaGraph.Node) -> some View {
        let keyed = Set(node.foreignKeys.flatMap(\.columns).map { $0.lowercased() })
        let isSelected = node.table.name == selected
        return VStack(alignment: .leading, spacing: 0) {
            Button { onOpen(node.table.name) } label: {
                HStack(spacing: 6) {
                    Image(systemName: node.table.isView ? "eye" : "tablecells")
                        .font(.system(size: 11, weight: .bold))
                    Text(node.table.name)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 2)
                    Text("\(node.table.rows)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(CrabrixTheme.muted)
                }
                .foregroundStyle(CrabrixTheme.primary)
                .padding(.horizontal, 10)
                .frame(height: Self.headerHeight)
                .frame(maxWidth: .infinity)
                .background(node.table.isView ? CrabrixTheme.violet.opacity(0.16) : CrabrixTheme.cyan.opacity(0.16))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open \(node.table.name), \(node.table.rows) rows")
            .accessibilityIdentifier("diagram-table-\(node.table.name)")
            ForEach(node.columns) { column in
                HStack(spacing: 5) {
                    Group {
                        if column.primaryKey {
                            Image(systemName: "key.fill").foregroundStyle(CrabrixTheme.amber)
                        } else if keyed.contains(column.name.lowercased()) {
                            Image(systemName: "link").foregroundStyle(CrabrixTheme.cyan)
                        } else {
                            Color.clear
                        }
                    }
                    .font(.system(size: 9, weight: .bold))
                    .frame(width: 12)
                    Text(column.name)
                        .font(.system(size: 11.5, weight: column.primaryKey ? .semibold : .regular, design: .monospaced))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(column.type.isEmpty ? "any" : column.type.lowercased())
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(CrabrixTheme.violet)
                        .lineLimit(1)
                    if column.notNull && !column.primaryKey {
                        Text("!").font(.system(size: 10, weight: .heavy)).foregroundStyle(CrabrixTheme.muted)
                    }
                }
                .padding(.horizontal, 8)
                .frame(height: Self.rowHeight)
                .accessibilityElement(children: .combine)
            }
            Spacer(minLength: 0)
        }
        .background(CrabrixTheme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isSelected ? CrabrixTheme.cyan : CrabrixTheme.border,
                              style: StrokeStyle(lineWidth: isSelected ? 2 : 1, dash: node.table.isView ? [5, 3] : []))
        }
        .shadow(color: .black.opacity(0.12), radius: 6, y: 3)
    }

    private func drawLinks(in context: inout GraphicsContext, placement: Placement) {
        let columnsByTable = Dictionary(graph.nodes.map { ($0.table.name.lowercased(), $0.columns) },
                                        uniquingKeysWith: { first, _ in first })
        let color = CrabrixTheme.cyan
        for key in graph.foreignKeys {
            let sourceColumns = columnsByTable[key.table.lowercased()] ?? []
            let targetColumns = columnsByTable[key.target.lowercased()] ?? []
            guard let sourceFrame = placement.frames[key.table.lowercased()],
                  let targetFrame = placement.frames[key.target.lowercased()] else { continue }
            let selfReference = key.table.caseInsensitiveCompare(key.target) == .orderedSame
            // Referenced tables usually stand to the left; a cycle can put one to
            // the right, and a self-reference or same-column table gets a loop.
            let targetIsLeft = !selfReference && targetFrame.maxX <= sourceFrame.minX
            let targetIsRight = !selfReference && targetFrame.minX >= sourceFrame.maxX
            guard let start = placement.anchor(table: key.table, column: key.columns.first, columns: sourceColumns,
                                               leading: targetIsLeft),
                  let end = placement.anchor(table: key.target, column: key.targetColumns.first, columns: targetColumns,
                                             leading: targetIsRight)
            else { continue }
            var path = Path()
            path.move(to: start)
            if targetIsLeft || targetIsRight {
                let middle = (start.x + end.x) / 2
                path.addCurve(to: end, control1: CGPoint(x: middle, y: start.y), control2: CGPoint(x: middle, y: end.y))
            } else {
                let bulge = max(start.x, end.x) + 34
                path.addCurve(to: end, control1: CGPoint(x: bulge, y: start.y), control2: CGPoint(x: bulge, y: end.y))
            }
            context.stroke(path, with: .color(color.opacity(0.85)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            context.fill(Path(ellipseIn: CGRect(x: start.x - 3.5, y: start.y - 3.5, width: 7, height: 7)), with: .color(color))
            // An arrowhead at the referenced column, pointing into its card.
            let direction: CGFloat = targetIsRight ? -1 : 1
            var head = Path()
            head.move(to: end)
            head.addLine(to: CGPoint(x: end.x + 8 * direction, y: end.y - 4.5))
            head.addLine(to: CGPoint(x: end.x + 8 * direction, y: end.y + 4.5))
            head.closeSubpath()
            context.fill(head, with: .color(color))
        }
    }
}
