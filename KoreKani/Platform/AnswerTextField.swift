import SwiftUI
import UIKit
import KoreanCore

/// The text field for every typed answer (design §9, R10.3, R10.4). Never use a plain
/// SwiftUI `TextField` for answers.
///
/// - Autocorrection, capitalization, spell checking, smart quotes and dashes and inline
///   prediction are off; the return key (`Prüfen`) calls `onSubmit` and keeps the keyboard up.
/// - The keyboard follows the facet: Korean for Recall, the content locale (else any non-Korean
///   one) for Meaning. `reloadInputViews()` runs when the facet changes while focused.
/// - Keep the field in the view tree between questions (no `.id(question.id)`); it stays first
///   responder, so the keyboard does not drop and rise again. Clear `text` yourself.
/// - `keyboardFits` reports whether the keyboard in effect fits the facet. When it is false,
///   show `KeyboardSwitchHint` under the field (design §9 fallback).
struct AnswerTextField: UIViewRepresentable {
    @Binding var text: String
    @Binding var keyboardFits: Bool
    let facet: Facet
    /// The content locale (`AppModel.content.locale`).
    var locale: String = "de"
    /// Localized VoiceOver label of the field.
    var accessibilityLabel: String = ""
    /// False resigns first responder (for example while the feedback is shown on a tap-only step).
    var isFocused = true
    let onSubmit: () -> Void

    /// Colours and border follow the theme; the field keeps the system font (R22.4).
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> AnswerUITextField {
        let field = AnswerUITextField()
        field.delegate = context.coordinator
        context.coordinator.fieldIfAny = field
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.spellCheckingType = .no
        field.smartQuotesType = .no
        field.smartDashesType = .no
        field.smartInsertDeleteType = .no
        field.inlinePredictionType = .no
        field.returnKeyType = .go
        field.enablesReturnKeyAutomatically = true
        field.borderStyle = .none
        field.font = .preferredFont(forTextStyle: .title2)
        field.adjustsFontForContentSizeCategory = true
        field.setContentHuggingPriority(.defaultHigh, for: .vertical)
        field.addTarget(context.coordinator, action: #selector(Coordinator.textChanged(_:)), for: .editingChanged)
        field.onModeChange = { [weak coordinator = context.coordinator] in coordinator?.reportFit() }
        return field
    }

    func updateUIView(_ field: AnswerUITextField, context: Context) {
        context.coordinator.parent = self
        if field.text != text { field.text = text }
        field.accessibilityLabel = accessibilityLabel
        field.accessibilityLanguage = facet == .recall ? "ko" : nil
        field.locale = locale
        if field.facet != facet {
            field.facet = facet
            if field.isFirstResponder { field.reloadInputViews() }
        }
        // Only when the design or the appearance changed, not on every keystroke.
        let themeKey = "\(theme.id.rawValue)-\(colorScheme == .dark)"
        if context.coordinator.appliedThemeKey != themeKey {
            context.coordinator.appliedThemeKey = themeKey
            field.applyTheme(
                fill: UIColor(theme.surface), border: UIColor(theme.border), text: UIColor(theme.text),
                tint: UIColor(theme.tint), borderWidth: max(1, theme.cardStyle.borderWidth)
            )
        }
        field.wantsFocus = isFocused
        if isFocused, !field.isFirstResponder, field.window != nil, !field.isBehindDialog {
            field.becomeFirstResponder()
        } else if !isFocused, field.isFirstResponder {
            field.resignFirstResponder()
        }
        context.coordinator.reportFit()
    }

    @MainActor final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: AnswerTextField
        /// Design and appearance the field's colours were last set for.
        var appliedThemeKey: String?

        init(_ parent: AnswerTextField) {
            self.parent = parent
        }

        @objc func textChanged(_ field: UITextField) {
            parent.text = field.text ?? ""
        }

        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            parent.onSubmit()
            return false
        }

        /// Reports asynchronously: this may run during a SwiftUI view update.
        func reportFit() {
            guard let field = fieldIfAny else { return }
            let fits = field.keyboardFitsFacet
            guard fits != parent.keyboardFits else { return }
            Task { @MainActor in self.parent.keyboardFits = fits }
        }

        weak var fieldIfAny: AnswerUITextField?
    }
}

/// Picks the input mode per facet by overriding `textInputMode`.
final class AnswerUITextField: UITextField {
    var facet: Facet = .meaning
    var locale = "de"
    var onModeChange: (() -> Void)?
    /// Smallest height at the default text size; scales with Dynamic Type.
    private static let minimumHeight: CGFloat = 64
    private static let horizontalInset: CGFloat = 18
    /// Whether the field should take focus as soon as it is in a window.
    var wantsFocus = true
    private var observing = false
    private var borderColor = UIColor.separator

    func applyTheme(fill: UIColor, border: UIColor, text: UIColor, tint: UIColor, borderWidth: CGFloat) {
        backgroundColor = fill
        textColor = text
        self.tintColor = tint
        borderColor = border
        layer.borderWidth = borderWidth
        layer.borderColor = border.resolvedColor(with: traitCollection).cgColor
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        // Replaced by the theme's colours in `applyTheme`; these keep it visible before that.
        backgroundColor = .secondarySystemFill
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        layer.borderWidth = 1
        layer.borderColor = UIColor.separator.cgColor
        registerForTraitChanges([UITraitUserInterfaceStyle.self, UITraitPreferredContentSizeCategory.self]) { (field: AnswerUITextField, _) in
            field.layer.borderColor = field.borderColor.resolvedColor(with: field.traitCollection).cgColor
            field.invalidateIntrinsicContentSize()
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    /// At least `minimumHeight`, scaled with the title2 text style, so large Dynamic Type grows it.
    override var intrinsicContentSize: CGSize {
        var size = super.intrinsicContentSize
        let scaled = UIFontMetrics(forTextStyle: .title2).scaledValue(for: Self.minimumHeight, compatibleWith: traitCollection)
        size.height = max(size.height + 24, scaled)
        return size
    }

    private var insets: UIEdgeInsets { UIEdgeInsets(top: 0, left: Self.horizontalInset, bottom: 0, right: Self.horizontalInset) }
    override func textRect(forBounds bounds: CGRect) -> CGRect { bounds.inset(by: insets) }
    override func editingRect(forBounds bounds: CGRect) -> CGRect { bounds.inset(by: insets) }
    override func placeholderRect(forBounds bounds: CGRect) -> CGRect { bounds.inset(by: insets) }

    override var textInputMode: UITextInputMode? {
        let modes = UITextInputMode.activeInputModes
        let index = KeyboardLanguage.preferredIndex(recall: facet == .recall, locale: locale, in: modes.map(\.primaryLanguage))
        return index.map { modes[$0] } ?? super.textInputMode
    }

    /// Whether the keyboard actually in use fits the facet (design §9 fallback). Judged on
    /// `super.textInputMode` (the system's current keyboard), not on the override: the hint is
    /// for the case where the override did not switch. Unknown counts as fitting.
    var keyboardFitsFacet: Bool {
        guard let language = super.textInputMode?.primaryLanguage else { return true }
        return KeyboardLanguage.fits(recall: facet == .recall, language: language)
    }

    /// A dialog with its own text field ("Synonym hinzufügen") is in front: it keeps the keyboard.
    var isBehindDialog: Bool {
        var responder: UIResponder? = self
        while let current = responder {
            if let controller = current as? UIViewController { return controller.presentedViewController != nil }
            responder = current.next
        }
        return false
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil, wantsFocus {
            DispatchQueue.main.async { [weak self] in
                guard let self, self.wantsFocus, self.window != nil else { return }
                self.becomeFirstResponder()
            }
        }
        if window != nil, !observing {
            observing = true
            // Removed automatically when the field is deallocated.
            NotificationCenter.default.addObserver(
                self, selector: #selector(inputModeChanged), name: UITextInputMode.currentInputModeDidChangeNotification, object: nil
            )
        }
    }

    @objc private func inputModeChanged() {
        onModeChange?()
    }
}
