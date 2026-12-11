import SwiftUI
import UIKit
import DesignSystem

/// 입력 칸 글자를 코드에서 바꿀 때 쓰는 값 (줄을 옮기거나 return · ⌫로 글자가 바뀔 때).
/// `token`이 바뀔 때만 칸에 넣어요 — 사용자가 치는 글자와 다투지 않게.
struct MealEditorReset: Equatable {
    var token = 0
    var text = ""
    /// 커서 자리 (글자 수). nil이면 끝.
    var cursor: Int?

    func next(text: String, cursor: Int? = nil) -> MealEditorReset {
        MealEditorReset(token: token + 1, text: text, cursor: cursor)
    }
}

/// 식단표 한 줄 입력 칸 (UIKit `UITextField`).
///
/// SwiftUI `TextField` 대신 쓰는 까닭:
/// - **⌫ 메모장 규칙** (사용자 결정 2026-12-11): 빈 칸 · 맨 앞에서 누른 ⌫를 알아야 해요. `deleteBackward`를 받아요.
///   한글 조합 중(`markedTextRange`가 있음)에는 보통 ⌫(자모 지우기)로 두고 줄을 지우거나 합치지 않아요.
/// - **return = 다음 줄, 포커스 유지** (1단계 QA B2): `textFieldShouldReturn`이 `false`를 돌려줘 포커스를 놓지 않아요.
///   SwiftUI 한 줄 `TextField`는 return 때 포커스를 잠깐(약 70 ms) 놓았다가 다시 잡아서 그 사이 친 글자가 사라졌어요.
/// - **글자가 끊기지 않게**: 화면은 이 칸 하나를 줄 사이로 옮겨 써요(같은 뷰 ID). return · ⌫로 줄이 바뀌면 콜백이 돌려준
///   새 글자 · 커서를 **그 자리에서 바로** 칸에 넣어서, 화면이 다시 그려지기 전에 친 글자도 새 줄에 들어가요.
/// - **태그가 글자 오른쪽에**: 칸 폭 = 글자(없으면 안내 글자) 폭이라, 바로 옆 태그가 글자 끝을 따라가요.
///
/// 칸이 처음 화면(창)에 들어오는 순간 바로 포커스를 잡아요 (한 박자 늦게 주면 그 사이 친 글자가 사라져요 — B2).
struct MealLineField: UIViewRepresentable {
    @Binding var text: String
    /// 코드에서 넣는 글자 · 커서 (`token`이 바뀔 때만).
    var reset: MealEditorReset
    /// 비었을 때 회색 안내 글자.
    var placeholder: String
    /// 안내 글자 스타일 (빈 장 첫 줄은 `Round/Headline`, 다른 줄은 `Round/Body Large`).
    var placeholderStyle: DSTextStyle = DSFont.bodyLarge
    var maxLength: Int = MealPlanStore.maxNameLength
    /// return. 커서 · 고른 범위(글자 단위, 한글 조합은 끝낸 뒤)를 받아요. 칸 글자가 바뀌면(다음 줄 · 두 줄로 나누기)
    /// 새 값을 돌려줘요 — 바로 칸에 넣어요.
    var onReturn: (_ selection: Range<Int>) -> MealEditorReset?
    /// 빈 칸 · 맨 앞 ⌫ (한글 조합 중 아님). 칸 글자가 바뀌면 새 값을 돌려줘요.
    var onBackspaceAtStart: () -> MealEditorReset?
    var onFocusChange: (Bool) -> Void

    /// 커서가 보이도록 글자 폭에 더하는 자리.
    static let caretSlack: CGFloat = DSSpacing.s1

    /// 지금 식단표 입력 칸이 포커스를 갖고 있는지.
    @MainActor static var isAnyFieldFocused: Bool { Field.focused != nil }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> Field {
        let field = Field()
        field.delegate = context.coordinator
        field.borderStyle = .none
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.smartInsertDeleteType = .no
        field.returnKeyType = .default
        field.enablesReturnKeyAutomatically = false
        field.textColor = UIColor(DSColor.Text.primary)
        field.tintColor = UIColor(DSColor.Text.primary)
        field.accessibilityLabel = "요리 이름"
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged(_:)), for: .editingChanged)
        field.onBackspaceAtStart = { [weak coordinator = context.coordinator, weak field] in
            guard let coordinator, let field, let reset = coordinator.parent.onBackspaceAtStart() else { return }
            coordinator.apply(reset, to: field)
        }
        field.wantsFocus = true
        return field
    }

    func updateUIView(_ field: Field, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        let font = Self.scaledFont(DSFont.bodyLarge, traits: field.traitCollection)
        if field.font != font { field.font = font }
        let placeholderFont = Self.scaledFont(placeholderStyle, traits: field.traitCollection)
        if field.attributedPlaceholder?.string != placeholder || field.placeholderFont != placeholderFont {
            field.placeholderFont = placeholderFont
            field.attributedPlaceholder = NSAttributedString(string: placeholder, attributes: [
                .font: placeholderFont, .foregroundColor: UIColor(DSColor.Text.placeholder),
            ])
        }
        if coordinator.appliedToken != reset.token { coordinator.apply(reset, to: field) }
        // 처음 한 번만 포커스를 잡아요 (나중에 키보드를 내리면 다시 잡지 않아요).
        if field.window != nil, field.wantsFocus { field.focusNow() }
    }

    /// 칸 크기: 폭 = 보이는 글자(비면 안내 글자) 폭 + 커서 자리, 제안 폭을 넘지 않음. 높이 = 그 글자 스타일 줄 높이.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView field: Field, context: Context) -> CGSize? {
        let shown = field.text ?? ""
        let isPlaceholder = shown.isEmpty
        let font = (isPlaceholder ? field.placeholderFont : field.font) ?? .systemFont(ofSize: DSFont.bodyLarge.size)
        let width = ceil((isPlaceholder ? placeholder : shown).size(withAttributes: [.font: font]).width) + Self.caretSlack
        let style = isPlaceholder ? placeholderStyle : DSFont.bodyLarge
        let height = max(style.lineHeight, ceil(font.lineHeight))
        return CGSize(width: min(width, proposal.width ?? width), height: height)
    }

    /// 글자 크기 설정(Dynamic Type)을 따라 키운 글꼴 (SwiftUI `.dsFont`와 같은 기준 텍스트 스타일).
    static func scaledFont(_ style: DSTextStyle, traits: UITraitCollection) -> UIFont {
        let base = style.uiFont ?? .systemFont(ofSize: style.size)
        return UIFontMetrics(forTextStyle: style.relativeTo.uiKit).scaledFont(for: base, compatibleWith: traits)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: MealLineField
        var appliedToken = -1
        /// 합쳐질 줄 알고 받은 자모 바로 전 글자 · 커서(UTF-16) — 넘치면 여기로 되돌려요.
        var pendingSnapshot: (text: String, cursor: Int)?

        init(_ parent: MealLineField) { self.parent = parent }

        /// 코드에서 정한 글자 · 커서를 바로 칸에 넣어요.
        func apply(_ reset: MealEditorReset, to field: Field) {
            appliedToken = reset.token
            if field.markedTextRange != nil { field.unmarkText() }
            if field.text != reset.text { field.text = reset.text }
            field.pendingCursor = reset.cursor
            if field.isFirstResponder { field.placeCursor() }
            field.invalidateIntrinsicContentSize()
        }

        @objc func editingChanged(_ field: UITextField) {
            // 30자 상한은 `shouldChangeCharactersIn`에서 막아요 (QA 버그 2). 여기서는 앞 30자로 자르지 않아요 —
            // 합쳐질 줄 알고 받은 자모가 안 합쳐져 넘쳤을 때만, 치기 전 글자 · 커서로 통째 되돌려요 (조합 중엔 안 건드려요).
            if field.markedTextRange == nil, let snapshot = pendingSnapshot {
                pendingSnapshot = nil
                if (field.text ?? "").count > parent.maxLength, let field = field as? Field {
                    field.text = snapshot.text
                    field.restoreSelection(utf16Offset: snapshot.cursor)
                    field.resetKeyboardComposition()
                }
            }
            let text = field.text ?? ""
            if parent.text != text { parent.text = text }
        }

        /// 31번째 글자부터 막아요 (명세 10-20, QA 버그 2).
        /// 이미 쓴 글자는 건드리지 않고, 결과가 30자를 넘는 바뀜만 거절해요. 한글 조합(자모 → 글자)은 결과가 30자 이하면
        /// 그대로 두고, 지우기 · 줄이기는 늘 허용해요 (⌫ 자모 지우기 그대로).
        func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange,
                       replacementString string: String) -> Bool {
            let current = textField.text ?? ""
            guard let swiftRange = Range(range, in: current) else { return true }
            let result = current.replacingCharacters(in: swiftRange, with: string)
            switch MealLineEditing.lengthDecision(current: current, replacement: string, result: result,
                                                  maxLength: parent.maxLength) {
            case .allow:
                pendingSnapshot = nil
                return true
            case .allowIfComposes:
                pendingSnapshot = (current, range.location)
                return true
            case .reject:
                pendingSnapshot = nil
                (textField as? Field)?.resetKeyboardComposition()
                return false
            }
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            // 한글 조합 중에 return이면 조합을 먼저 끝내고 글자를 넘겨요 (끝낸 글자가 다음 줄로 따라가지 않게).
            // 조합을 끝내면 커서가 글자 끝으로 가서, 조합 글자 바로 뒤 자리를 먼저 적어 두고 그 자리에서 나눠요 (사용자 결정 2026-12-11 "두 줄로 나누기").
            let field = textField as? Field
            var selection = field?.characterSelection ?? 0..<0
            if let marked = textField.markedTextRange {
                let caret = textField.offset(from: textField.beginningOfDocument, to: marked.end)
                textField.unmarkText()
                field?.restoreSelection(utf16Offset: caret)
                editingChanged(textField)
                selection = field?.characterSelection ?? selection
            } else if let jumped = endJumpAt, Date().timeIntervalSince(jumped) < Self.returnJumpWindow, let caret = lastCaret {
                selection = caret
            }
            endJumpAt = nil
            if let reset = parent.onReturn(selection), let field = textField as? Field { apply(reset, to: field) }
            return false  // 포커스를 놓지 않아요 — 키보드가 그대로예요.
        }

        /// 마지막으로 본 커서(글자 단위)와 그때 글자.
        var lastCaret: Range<Int>?
        var lastText: String?
        /// 글자는 그대로인데 커서만 글자 끝으로 튄 때. 화면 한글 키보드는 return을 알리기 바로 전에 조합을 끝내며
        /// 커서를 글자 끝으로 보내요(기기 확인 2026-12-11: "김치짐|치즈밥"에서 return → 커서 6). 이 튐 바로 뒤의 return은
        /// 튀기 전 커서 자리에서 나눠요. 사용자가 직접 끝을 누르고 return하면 시간이 더 걸려서(`returnJumpWindow`) 그대로 끝이에요.
        var endJumpAt: Date?
        static let returnJumpWindow: TimeInterval = 0.25

        func textFieldDidChangeSelection(_ textField: UITextField) {
            guard let field = textField as? Field else { return }
            let selection = field.characterSelection
            let text = textField.text ?? ""
            let count = text.count
            if textField.markedTextRange == nil, text == lastText, selection == count..<count,
               let last = lastCaret, last != selection {
                endJumpAt = Date()
            } else {
                lastCaret = selection
                endJumpAt = nil
            }
            lastText = text
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            Field.focused = textField as? Field
            parent.onFocusChange(true)
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            if Field.focused === textField { Field.focused = nil }
            parent.onFocusChange(false)
        }
    }

    final class Field: UITextField {
        @MainActor static weak var focused: Field?

        var wantsFocus = false
        var pendingCursor: Int?
        var placeholderFont: UIFont?
        var onBackspaceAtStart: (() -> Void)?

        override func deleteBackward() {
            // 한글 조합 중이거나 글자를 골랐으면 보통 ⌫. 빈 칸 · 맨 앞(고른 글자 없음)일 때만 줄 규칙.
            if markedTextRange == nil, let range = selectedTextRange, range.isEmpty,
               offset(from: beginningOfDocument, to: range.start) == 0 {
                onBackspaceAtStart?()
                return
            }
            super.deleteBackward()
        }

        /// 지금 커서 · 고른 범위 (글자 단위). 없으면 글자 끝.
        var characterSelection: Range<Int> {
            let current = text ?? ""
            guard let range = selectedTextRange else { return current.count..<current.count }
            func characters(_ position: UITextPosition) -> Int {
                let utf16 = offset(from: beginningOfDocument, to: position)
                let index = current.utf16.index(current.startIndex, offsetBy: min(max(utf16, 0), current.utf16.count))
                return current.distance(from: current.startIndex, to: index)
            }
            let start = characters(range.start)
            return start..<max(start, characters(range.end))
        }

        func restoreSelection(utf16Offset: Int) {
            if let position = position(from: beginningOfDocument, offset: utf16Offset) {
                selectedTextRange = textRange(from: position, to: position)
            }
        }

        /// 거절한 자모를 키보드가 "조합 중"으로 기억하지 않게 해요 — 그렇지 않으면 다음 모음이 앞 글자를 덮어써요 (QA 버그 2).
        func resetKeyboardComposition() {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if markedTextRange != nil { unmarkText() }
                inputDelegate?.textWillChange(self)
                inputDelegate?.textDidChange(self)
            }
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil, wantsFocus { focusNow() }
        }

        /// 바로 포커스를 잡고 커서를 놓아요.
        func focusNow() {
            guard becomeFirstResponder() else { return }
            wantsFocus = false
            placeCursor()
        }

        /// 커서를 `pendingCursor` 글자째(없으면 끝)에 놓아요.
        func placeCursor() {
            let current = text ?? ""
            let characters = min(pendingCursor ?? current.count, current.count)
            let utf16 = String(current.prefix(characters)).utf16.count
            if let position = position(from: beginningOfDocument, offset: utf16) {
                selectedTextRange = textRange(from: position, to: position)
            }
        }
    }
}

private extension Font.TextStyle {
    var uiKit: UIFont.TextStyle {
        switch self {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }
}
