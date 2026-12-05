//  HealthDataInput.swift
//  Studienfinder
//
//  Text input for health data (spec section 6, OWASP MASVS keyboard cache):
//  • `.healthDataInput()` for SwiftUI text and search fields: no autocorrection (so the system keyboard does not
//    learn words such as "Glioblastom" and offer them in other apps or sync them via iCloud), no Writing Tools
//    (they may process text off the device). `.healthDataSearch()` for `.searchable` views additionally switches off
//    spell checking and inline predictions of the search field, so the QuickType bar stays empty.
//  • `ProtectedTextField` / `ProtectedTextEditor` for free text that the user might copy: Copy and Cut go through
//    `PrivatePasteboard` (local only, expiring), Share, Look Up, Translate and Writing Tools are not offered.
//  • `PrivatePasteboard.copy(_:)`: the only way the app writes to the pasteboard.

import SwiftUI
import UIKit
import UniformTypeIdentifiers

extension View {
    /// Applies the input traits for health data to this field – or, on a view with `.searchable`, to its search
    /// field (apply after `.searchable`, so the search field reads it from the environment).
    func healthDataInput() -> some View {
        autocorrectionDisabled()
            .writingToolsBehavior(.disabled)
    }

    /// `healthDataInput()` for a view with `.searchable` (apply after it). Also switches off spell checking and
    /// inline predictions of the search field, which SwiftUI does not expose: with only autocorrection off, the
    /// QuickType bar keeps suggesting words while the user types a diagnosis or substance.
    func healthDataSearch() -> some View {
        healthDataInput()
            .background(SearchFieldConfigurator())
    }
}

// MARK: - Pasteboard

/// Copies text without Universal Clipboard (`localOnly`) and with an expiry (spec section 6).
enum PrivatePasteboard {
    static let lifetime: TimeInterval = 10 * 60

    @MainActor
    static func copy(_ text: String) {
        UIPasteboard.general.setItems(
            [[UTType.utf8PlainText.identifier: text]],
            options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(lifetime)]
        )
    }
}

// MARK: - Shared UIKit behaviour

/// Input traits and edit-menu filtering shared by `LocalOnlyTextField` and `LocalOnlyTextView`.
@MainActor
private enum ProtectedInput {
    static func configure(_ field: UITextField) {
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.inlinePredictionType = .no
        field.smartInsertDeleteType = .no
        field.writingToolsBehavior = .none
    }

    static func configure(_ view: UITextView) {
        view.autocorrectionType = .no
        view.spellCheckingType = .no
        view.inlinePredictionType = .no
        view.smartInsertDeleteType = .no
        view.writingToolsBehavior = .none
    }

    /// Text colour of read-only fields (AA contrast, like `Theme.Colors.secondaryText`).
    static var disabledTextColor: UIColor { UIColor(Theme.Colors.secondaryText) }

    /// Edit-menu groups that would hand the text to other apps or services.
    private static let removedMenus: Set<UIMenu.Identifier> = [.share, .lookup, .learn]
    /// Fallback for systems that offer these as plain actions (private selectors, compared by name only).
    static let blockedActions: Set<String> = ["_share:", "_define:", "_lookup:", "_translate:", "_searchWeb:", "_learn:"]

    static func filteredMenu(_ suggestedActions: [UIMenuElement]) -> UIMenu {
        UIMenu(children: filtered(suggestedActions))
    }

    private static func filtered(_ elements: [UIMenuElement]) -> [UIMenuElement] {
        elements.compactMap { element in
            guard let menu = element as? UIMenu else { return element }
            if removedMenus.contains(menu.identifier) { return nil }
            let children = filtered(menu.children)
            return children.isEmpty ? nil : menu.replacingChildren(children)
        }
    }

    static func isBlocked(_ action: Selector) -> Bool {
        blockedActions.contains(NSStringFromSelector(action))
    }
}

/// `UITextField` whose Copy and Cut never reach other devices or stay on the pasteboard indefinitely.
final class LocalOnlyTextField: UITextField {
    override func copy(_ sender: Any?) {
        guard let range = selectedTextRange, let selected = text(in: range), !selected.isEmpty else { return }
        PrivatePasteboard.copy(selected)
    }

    override func cut(_ sender: Any?) {
        guard let range = selectedTextRange, let selected = text(in: range), !selected.isEmpty else { return }
        PrivatePasteboard.copy(selected)
        replace(range, withText: "")
        sendActions(for: .editingChanged)
    }

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        ProtectedInput.isBlocked(action) ? false : super.canPerformAction(action, withSender: sender)
    }
}

/// `UITextView` counterpart of `LocalOnlyTextField`.
final class LocalOnlyTextView: UITextView {
    override func copy(_ sender: Any?) {
        guard let range = selectedTextRange, let selected = text(in: range), !selected.isEmpty else { return }
        PrivatePasteboard.copy(selected)
    }

    override func cut(_ sender: Any?) {
        guard isEditable, let range = selectedTextRange, let selected = text(in: range), !selected.isEmpty else { return }
        PrivatePasteboard.copy(selected)
        replace(range, withText: "")
        delegate?.textViewDidChange?(self)
    }

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        ProtectedInput.isBlocked(action) ? false : super.canPerformAction(action, withSender: sender)
    }
}

// MARK: - Search field

/// Invisible helper for `healthDataSearch()`: finds the `UISearchController` that `.searchable` installs on the
/// hosting controller's navigation item and applies `ProtectedInput.configure` to its text field. If it finds
/// none, nothing changes (the SwiftUI traits from `healthDataInput()` still apply).
private struct SearchFieldConfigurator: UIViewRepresentable {
    func makeUIView(context: Context) -> Probe { Probe() }

    func updateUIView(_ probe: Probe, context: Context) {
        probe.configureSearchField()
    }

    final class Probe: UIView {
        private weak var configuredField: UITextField?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            isAccessibilityElement = false
        }

        required init?(coder: NSCoder) {
            nil
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            configureSearchField()
            // `.searchable` may install its search controller only after this view has joined the window.
            Task { @MainActor [weak self] in self?.configureSearchField() }
        }

        func configureSearchField() {
            guard window != nil, let field = searchField(), field !== configuredField else { return }
            ProtectedInput.configure(field)
            configuredField = field
        }

        /// The search field of the nearest view controller up the responder chain that has one.
        private func searchField() -> UISearchTextField? {
            var responder: UIResponder? = self
            while let current = responder {
                if let controller = current as? UIViewController {
                    let candidates = [controller, (controller as? UINavigationController)?.topViewController]
                    for candidate in candidates.compactMap({ $0 }) {
                        if let searchController = candidate.navigationItem.searchController {
                            return searchController.searchBar.searchTextField
                        }
                    }
                }
                responder = current.next
            }
            return nil
        }
    }
}

// MARK: - SwiftUI wrappers

/// Single-line text field for health free text (e.g. the name of a diagnosis). Grows with Dynamic Type, at least
/// 44 pt high; the placeholder doubles as the visible label, `accessibilityLabel` names the field for VoiceOver.
struct ProtectedTextField: UIViewRepresentable {
    let accessibilityLabel: String
    @Binding var text: String
    var placeholder: String?

    func makeUIView(context: Context) -> LocalOnlyTextField {
        let field = LocalOnlyTextField()
        ProtectedInput.configure(field)
        field.delegate = context.coordinator
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.autocapitalizationType = .sentences
        field.returnKeyType = .done
        field.clearButtonMode = .whileEditing
        field.accessibilityLabel = accessibilityLabel
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.addTarget(context.coordinator, action: #selector(Coordinator.textChanged(_:)), for: .editingChanged)
        field.text = text
        return field
    }

    func updateUIView(_ field: LocalOnlyTextField, context: Context) {
        context.coordinator.text = $text
        if field.text != text { field.text = text }
        field.placeholder = placeholder ?? accessibilityLabel
        field.accessibilityLabel = accessibilityLabel
        // `.disabled(_:)` (read-only example profile) does not reach UIKit views by itself.
        field.isEnabled = context.environment.isEnabled
        field.textColor = context.environment.isEnabled ? .label : ProtectedInput.disabledTextColor
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView field: LocalOnlyTextField, context: Context) -> CGSize? {
        let width = proposal.width ?? field.intrinsicContentSize.width
        return CGSize(width: width, height: max(Theme.minTapTarget, field.intrinsicContentSize.height))
    }

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {
        var text: Binding<String>

        init(text: Binding<String>) {
            self.text = text
        }

        @objc func textChanged(_ field: UITextField) {
            text.wrappedValue = field.text ?? ""
        }

        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            field.resignFirstResponder()
            return true
        }

        func textField(
            _ textField: UITextField,
            editMenuForCharactersIn range: NSRange,
            suggestedActions: [UIMenuElement]
        ) -> UIMenu? {
            ProtectedInput.filteredMenu(suggestedActions)
        }
    }
}

/// Multi-line editor for health free text (the contact e-mail). Shows the whole text (no inner scrolling, so it
/// stays readable at large Dynamic Type sizes) and is at least `minHeight` high.
struct ProtectedTextEditor: UIViewRepresentable {
    let accessibilityLabel: String
    @Binding var text: String
    var minHeight: CGFloat = Theme.minTapTarget
    /// `false` for single-paragraph text such as an e-mail subject: Return ends editing.
    var allowsLineBreaks = true

    func makeUIView(context: Context) -> LocalOnlyTextView {
        let view = LocalOnlyTextView()
        ProtectedInput.configure(view)
        view.delegate = context.coordinator
        view.font = .preferredFont(forTextStyle: .body)
        view.adjustsFontForContentSizeCategory = true
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = UIEdgeInsets(top: 10, left: 4, bottom: 10, right: 4)
        view.autocapitalizationType = .sentences
        view.returnKeyType = allowsLineBreaks ? .default : .done
        view.accessibilityLabel = accessibilityLabel
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.text = text
        return view
    }

    func updateUIView(_ view: LocalOnlyTextView, context: Context) {
        context.coordinator.parent = self
        if view.text != text { view.text = text }
        view.accessibilityLabel = accessibilityLabel
        view.isEditable = context.environment.isEnabled
        view.textColor = context.environment.isEnabled ? .label : ProtectedInput.disabledTextColor
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView view: LocalOnlyTextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        let fitted = view.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: max(minHeight, fitted.height))
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: ProtectedTextEditor

        init(parent: ProtectedTextEditor) {
            self.parent = parent
        }

        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
            textView.invalidateIntrinsicContentSize()
        }

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            guard !parent.allowsLineBreaks, text.contains(where: \.isNewline) else { return true }
            if text == "\n" {
                textView.resignFirstResponder()
                return false
            }
            // Pasted text with line breaks: keep it on one line.
            let flattened = text.split(whereSeparator: \.isNewline).joined(separator: " ")
            if let start = textView.position(from: textView.beginningOfDocument, offset: range.location),
               let end = textView.position(from: start, offset: range.length),
               let textRange = textView.textRange(from: start, to: end) {
                textView.replace(textRange, withText: flattened)
                textViewDidChange(textView)
            }
            return false
        }

        func textView(
            _ textView: UITextView,
            editMenuForTextIn range: NSRange,
            suggestedActions: [UIMenuElement]
        ) -> UIMenu? {
            ProtectedInput.filteredMenu(suggestedActions)
        }
    }
}
