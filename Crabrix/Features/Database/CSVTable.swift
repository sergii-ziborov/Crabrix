import Foundation

/// A CSV or TSV file read for import: the first row names the columns.
///
/// Follows RFC 4180: fields may be quoted, a quote inside a quoted field is
/// doubled, and quoted fields may hold the delimiter and line breaks. The
/// delimiter is the one of comma, semicolon and tab that appears most often
/// outside quoted fields in the first non-empty record.
struct CSVTable: Equatable, Sendable {
    static let maximumRows = 50_000

    var header: [String]
    var rows: [[String]]
    var delimiter: Character

    init(header: [String], rows: [[String]], delimiter: Character = ",") {
        self.header = header
        self.rows = rows
        self.delimiter = delimiter
    }

    static func parse(_ raw: String, delimiter explicitDelimiter: Character? = nil) throws -> CSVTable {
        var text = raw
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        let delimiter = explicitDelimiter ?? detectDelimiter(text)
        var records: [[String]] = []
        var record: [String] = []
        var field = ""
        var inQuotes = false
        var fieldWasQuoted = false
        var characters = text.makeIterator()
        var pending: Character? = nil

        func endField() {
            record.append(fieldWasQuoted ? field : field.trimmingCharacters(in: .whitespaces))
            field = ""
            fieldWasQuoted = false
        }
        func endRecord() throws {
            endField()
            if !(record.count == 1 && record[0].isEmpty) {
                guard records.count <= maximumRows else {
                    throw SQLiteBrowserFailure("The file has more than \(maximumRows) rows; split it first.")
                }
                records.append(record)
            }
            record = []
        }

        while let character = pending ?? characters.next() {
            pending = nil
            if inQuotes {
                if character == "\"" {
                    if let next = characters.next() {
                        if next == "\"" { field.append("\"") } else { inQuotes = false; pending = next }
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(character)
                }
                continue
            }
            switch character {
            case "\"" where field.trimmingCharacters(in: .whitespaces).isEmpty:
                field = ""
                inQuotes = true
                fieldWasQuoted = true
            case delimiter:
                endField()
            case "\n", "\r\n", "\r":
                try endRecord()
            default:
                field.append(character)
            }
        }
        guard !inQuotes else { throw SQLiteBrowserFailure("A quoted field is not closed (row \(records.count + 1)).") }
        if !field.isEmpty || !record.isEmpty || fieldWasQuoted { try endRecord() }

        guard let first = records.first else { throw SQLiteBrowserFailure("The file is empty.") }
        var header = first.map { $0.trimmingCharacters(in: .whitespaces) }
        for index in header.indices where header[index].isEmpty { header[index] = "column\(index + 1)" }
        var seen: [String: Int] = [:]
        for index in header.indices {
            let key = header[index].lowercased()
            if let count = seen[key] {
                seen[key] = count + 1
                header[index] += "_\(count + 1)"
            } else {
                seen[key] = 1
            }
        }
        return CSVTable(header: header, rows: Array(records.dropFirst()), delimiter: delimiter)
    }

    private static func detectDelimiter(_ text: String) -> Character {
        let candidates: [Character] = [",", ";", "\t"]
        var counts: [Character: Int] = [:]
        var atFieldStart = true
        var hasContent = false
        var inQuotes = false
        var characters = text.makeIterator()
        var pending: Character?

        while let character = pending ?? characters.next() {
            pending = nil
            if inQuotes {
                if character == "\"" {
                    let next = characters.next()
                    if next == "\"" {
                        hasContent = true
                    } else {
                        inQuotes = false
                        pending = next
                    }
                } else {
                    hasContent = true
                }
            } else if character == "\"" && atFieldStart {
                inQuotes = true
                atFieldStart = false
            } else if candidates.contains(character) {
                counts[character, default: 0] += 1
                atFieldStart = true
            } else if character.isNewline {
                if hasContent || !counts.isEmpty { break }
                atFieldStart = true
            } else if !character.isWhitespace {
                hasContent = true
                atFieldStart = false
            }
        }
        return candidates.max { counts[$0, default: 0] < counts[$1, default: 0] } ?? ","
    }

    /// INTEGER when every non-empty value is a whole number, REAL when every one
    /// is a number, TEXT otherwise.
    func inferredType(column: Int) -> String {
        let values = rows.lazy.map { column < $0.count ? $0[column] : "" }.filter { !$0.isEmpty }.prefix(1000)
        guard values.first(where: { _ in true }) != nil else { return "TEXT" }
        // Codes such as 007 or a ZIP 01234 lose their zeros as numbers.
        func leadingZero(_ value: String) -> Bool {
            let digits = value.hasPrefix("-") ? value.dropFirst() : Substring(value)
            return digits.count > 1 && digits.hasPrefix("0") && digits.dropFirst().first?.isNumber == true
        }
        if values.contains(where: leadingZero) { return "TEXT" }
        if values.allSatisfy({ Int64($0) != nil && !$0.hasPrefix("+") }) {
            return "INTEGER"
        }
        if values.allSatisfy({ Double($0).map(\.isFinite) == true && !$0.lowercased().contains("n") }) { return "REAL" }
        return "TEXT"
    }

    /// A table name from a file name: `My Tasks (2).csv` becomes `my_tasks_2`.
    static func tableName(fromFile name: String) -> String {
        let stem = (name as NSString).deletingPathExtension.lowercased()
        let mapped = stem.map { $0.isLetter || $0.isNumber ? $0 : "_" }
        let collapsed = String(mapped).split(separator: "_").joined(separator: "_")
        guard let first = collapsed.first else { return "imported" }
        return first.isNumber ? "t_" + collapsed : collapsed
    }
}
