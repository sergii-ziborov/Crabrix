import SwiftUI

/// Rows and columns, scrolled both ways, with numbers to the right and NULL
/// told apart from an empty string.
struct DatabaseResultGrid: View {
    let result: SQLiteResult
    let onTap: ((Int) -> Void)?
    var onDuplicate: ((Int) -> Void)? = nil
    var onDelete: ((Int) -> Void)? = nil

    private var widths: [CGFloat] {
        result.columns.indices.map { index in
            let longest = max(result.columns[index].count,
                              result.rows.prefix(200).map { min($0[index].display.count, 40) }.max() ?? 0)
            return min(max(CGFloat(longest) * 8.4 + 20, 56), 360)
        }
    }

    var body: some View {
        if result.columns.isEmpty {
            Spacer()
        } else if result.rows.isEmpty {
            VStack(spacing: 0) {
                ScrollView(.horizontal) { headerRow(widths) }
                Text("No rows").foregroundStyle(CrabrixTheme.muted).padding(20)
                Spacer()
            }
        } else {
            let widths = widths
            let numeric = result.columns.indices.map(isNumeric)
            ScrollView([.horizontal, .vertical]) {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                    Section(header: headerRow(widths, numeric: numeric)) {
                        ForEach(result.rows.indices, id: \.self) { index in
                            row(index, widths: widths)
                        }
                    }
                }
            }
            .defaultScrollAnchor(.topLeading)
            .accessibilityIdentifier("database-grid")
        }
    }

    private func isNumeric(_ column: Int) -> Bool {
        let values = result.rows.prefix(200).map { $0[column] }.filter { $0 != .null }
        return !values.isEmpty && values.allSatisfy(\.isNumber)
    }

    private func headerRow(_ widths: [CGFloat], numeric: [Bool] = []) -> some View {
        HStack(spacing: 0) {
            ForEach(result.columns.indices, id: \.self) { index in
                Text(result.columns[index])
                    .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(CrabrixTheme.primary)
                    .lineLimit(1)
                    .frame(width: widths[index], alignment: numeric.indices.contains(index) && numeric[index] ? .trailing : .leading)
                    .padding(.horizontal, 8)
            }
        }
        .frame(height: 34)
        .background(CrabrixTheme.panel)
        .overlay(alignment: .bottom) { Rectangle().fill(CrabrixTheme.border).frame(height: 1) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func row(_ index: Int, widths: [CGFloat]) -> some View {
        HStack(spacing: 0) {
            ForEach(result.columns.indices, id: \.self) { column in
                let value = result.rows[index][column]
                Text(value.display.replacingOccurrences(of: "\n", with: " "))
                    .font(.system(size: 13, design: .monospaced))
                    .italic(value == .null)
                    .foregroundStyle(value == .null ? CrabrixTheme.muted : value.isNumber ? CrabrixTheme.blue : CrabrixTheme.primary)
                    .lineLimit(1)
                    .frame(width: widths[column], alignment: value.isNumber ? .trailing : .leading)
                    .padding(.horizontal, 8)
            }
        }
        .frame(height: 34)
        .background(index.isMultiple(of: 2) ? CrabrixTheme.editor : CrabrixTheme.panel.opacity(0.6))
        .contentShape(Rectangle())
        .onTapGesture { onTap?(index) }
        .contextMenu {
            if let onTap { Button("Edit Row", systemImage: "pencil") { onTap(index) } }
            if let onDuplicate { Button("Duplicate Row", systemImage: "plus.square.on.square") { onDuplicate(index) } }
            if let onDelete { Button("Delete Row", systemImage: "trash", role: .destructive) { onDelete(index) } }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(zip(result.columns, result.rows[index]).map { "\($0): \($1.display)" }.joined(separator: ", "))
        .accessibilityAddTraits(onTap == nil ? [] : .isButton)
        .accessibilityHint(onTap == nil ? "" : "Edits this row")
        .accessibilityIdentifier("database-row-\(index)")
    }
}
