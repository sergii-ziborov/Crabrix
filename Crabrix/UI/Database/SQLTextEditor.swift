import SwiftUI
import UIKit

/// The SQL tab's editor: SQL highlighted as you type, no autocorrection, and
/// a key row with the words and symbols SQL needs most.
struct SQLTextEditor: UIViewRepresentable {
    @Binding var text: String
    var placeholder: String
    var fontSize: CGFloat = 14
    var accessibilityIdentifier = "database-sql"

    static let snippets = ["SELECT", "FROM", "WHERE", "*", "=", "'", "(", ")", ",", ";",
                           "JOIN", "ON", "GROUP BY", "ORDER BY", "LIMIT", "INSERT INTO", "VALUES", "UPDATE", "SET", "DELETE"]

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.delegate = context.coordinator
        view.backgroundColor = .clear
        view.autocorrectionType = .no
        view.autocapitalizationType = .none
        view.spellCheckingType = .no
        view.smartQuotesType = .no
        view.smartDashesType = .no
        view.smartInsertDeleteType = .no
        view.keyboardType = .asciiCapable
        view.textContainerInset = UIEdgeInsets(top: 10, left: 6, bottom: 10, right: 6)
        view.accessibilityIdentifier = accessibilityIdentifier
        view.accessibilityLabel = "SQL"
        view.inputAccessoryView = context.coordinator.makeKeyRow()
        context.coordinator.placeholderLabel.text = placeholder
        context.coordinator.placeholderLabel.font = .monospacedSystemFont(ofSize: fontSize, weight: .regular)
        context.coordinator.placeholderLabel.textColor = UIColor(CrabrixTheme.muted)
        context.coordinator.placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(context.coordinator.placeholderLabel)
        NSLayoutConstraint.activate([
            context.coordinator.placeholderLabel.topAnchor.constraint(equalTo: view.topAnchor, constant: 10),
            context.coordinator.placeholderLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 11),
        ])
        context.coordinator.apply(text, to: view)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.placeholderLabel.text = placeholder
        if view.text != text { context.coordinator.apply(text, to: view) }
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: SQLTextEditor
        let placeholderLabel = UILabel()
        weak var textView: UITextView?

        init(parent: SQLTextEditor) { self.parent = parent }

        func apply(_ text: String, to view: UITextView) {
            textView = view
            let selection = view.selectedRange
            view.attributedText = Self.highlighted(text, fontSize: parent.fontSize)
            let length = (text as NSString).length
            view.selectedRange = NSRange(location: min(selection.location, length), length: 0)
            placeholderLabel.isHidden = !text.isEmpty
        }

        static func highlighted(_ text: String, fontSize: CGFloat) -> NSAttributedString {
            let result = NSMutableAttributedString(string: text, attributes: [
                .font: UIFont.monospacedSystemFont(ofSize: fontSize, weight: .regular),
                .foregroundColor: UIColor(CrabrixTheme.primary),
            ])
            for token in SyntaxHighlighter.tokens(in: text, filePath: "query.sql")
            where NSMaxRange(token.range) <= result.length {
                result.addAttribute(.foregroundColor, value: SyntaxTheme.uiColor(for: token.kind), range: token.range)
                if token.kind == .keyword {
                    result.addAttribute(.font, value: UIFont.monospacedSystemFont(ofSize: fontSize, weight: .semibold), range: token.range)
                }
            }
            return result
        }

        func textViewDidChange(_ view: UITextView) {
            let text = view.text ?? ""
            parent.text = text
            // Re-colour in place; the caret and undo stack stay where they are.
            let selection = view.selectedRange
            let colored = Self.highlighted(text, fontSize: parent.fontSize)
            view.textStorage.beginEditing()
            colored.enumerateAttributes(in: NSRange(location: 0, length: colored.length)) { attributes, range, _ in
                view.textStorage.setAttributes(attributes, range: range)
            }
            view.textStorage.endEditing()
            view.selectedRange = selection
            view.typingAttributes = [
                .font: UIFont.monospacedSystemFont(ofSize: parent.fontSize, weight: .regular),
                .foregroundColor: UIColor(CrabrixTheme.primary),
            ]
            placeholderLabel.isHidden = !text.isEmpty
        }

        func makeKeyRow() -> UIView {
            let bar = UIInputView(frame: CGRect(x: 0, y: 0, width: 320, height: 46), inputViewStyle: .keyboard)
            let scroll = UIScrollView()
            scroll.showsHorizontalScrollIndicator = false
            scroll.translatesAutoresizingMaskIntoConstraints = false
            let stack = UIStackView()
            stack.axis = .horizontal
            stack.spacing = 6
            stack.translatesAutoresizingMaskIntoConstraints = false
            for snippet in SQLTextEditor.snippets {
                var configuration = UIButton.Configuration.gray()
                configuration.title = snippet
                configuration.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 10, bottom: 6, trailing: 10)
                configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                    var outgoing = incoming
                    outgoing.font = .monospacedSystemFont(ofSize: 13, weight: .semibold)
                    return outgoing
                }
                let button = UIButton(configuration: configuration, primaryAction: UIAction { [weak self] _ in
                    self?.insert(snippet)
                })
                button.accessibilityLabel = "Insert \(snippet)"
                stack.addArrangedSubview(button)
            }
            scroll.addSubview(stack)
            bar.addSubview(scroll)
            NSLayoutConstraint.activate([
                scroll.leadingAnchor.constraint(equalTo: bar.leadingAnchor),
                scroll.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
                scroll.topAnchor.constraint(equalTo: bar.topAnchor),
                scroll.bottomAnchor.constraint(equalTo: bar.bottomAnchor),
                stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 8),
                stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -8),
                stack.centerYAnchor.constraint(equalTo: scroll.centerYAnchor),
                stack.heightAnchor.constraint(equalToConstant: 34),
            ])
            return bar
        }

        private func insert(_ snippet: String) {
            guard let view = textView else { return }
            let isWord = snippet.first?.isLetter == true
            let before = view.selectedRange.location > 0
                ? (view.text as NSString).substring(with: NSRange(location: view.selectedRange.location - 1, length: 1)) : ""
            let needsSpace = isWord && !before.isEmpty && before != " " && before != "\n" && before != "("
            view.insertText((needsSpace ? " " : "") + snippet + (isWord ? " " : ""))
        }
    }
}
