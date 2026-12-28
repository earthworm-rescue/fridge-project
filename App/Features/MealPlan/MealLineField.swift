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
/// - **⌫ 길게 누르기가 윗줄까지** (사용자 결정 2026-12-13): 칸 맨 앞에 보이지 않는 글자(`MealLineSentinel`)를 늘 둬서
///   키보드가 빈 칸 · 맨 앞에서도 ⌫ 반복을 멈추지 않아요. 줄을 지우거나 합치면 같은 칸(같은 first responder)에 윗줄 글자를
///   넣을 뿐이라 키보드 반복이 그대로 이어져 윗줄 글자를 지워요. 그래서 칸 글자 · 커서는 늘 `logicalText` · `characterSelection`
///   (숨은 글자를 뺀 값)으로 읽고, 안내 글자는 UITextField 기본(글자가 완전히 비어야 보임) 대신 칸이 직접 그려요.
///
/// 칸이 처음 화면(창)에 들어오는 순간 바로 포커스를 잡아요 (한 박자 늦게 주면 그 사이 친 글자가 사라져요 — B2).
struct MealLineField: UIViewRepresentable {
    @Binding var text: String
    /// 코드에서 넣는 글자 · 커서 (`token`이 바뀔 때만).
    var reset: MealEditorReset
    /// 비었을 때 회색 안내 글자.
    var placeholder: String
    /// 안내 글자 스타일 (기본 `Round/Body Large` — 키보드가 올라온 빈 장 첫 줄도 18/28, 사용자 결정 2026-12-14).
    var placeholderStyle: DSTextStyle = DSFont.bodyLarge
    /// 쓰는 글자 스타일 · 색 (커서도 같은 색). 포스트잇은 종이마다 달라요.
    var textStyle: DSTextStyle = DSFont.bodyLarge
    var ink: Color = DSColor.Text.primary
    var maxLength: Int = MealPlanStore.maxNameLength
    /// VoiceOver 칸 이름 (식단표 "요리 이름", 장보기 "재료 이름").
    var fieldLabel: String = "요리 이름"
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
        field.textColor = UIColor(ink)
        field.tintColor = UIColor(ink)
        field.accessibilityLabel = fieldLabel
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        // 긴 이름은 포커스를 잡기 전까지 끝이 "…"로 줄어 보여요 — 줄이지 않고 그대로 잘라요.
        let clipped = NSMutableParagraphStyle()
        clipped.lineBreakMode = .byClipping
        field.defaultTextAttributes[.paragraphStyle] = clipped
        field.text = MealLineSentinel.shown("")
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
        let font = Self.scaledFont(textStyle, traits: field.traitCollection)
        if field.font != font { field.font = font }
        let placeholderFont = Self.scaledFont(placeholderStyle, traits: field.traitCollection)
        if field.placeholderLabel.attributedText?.string != placeholder || field.placeholderFont != placeholderFont {
            field.placeholderFont = placeholderFont
            field.placeholderLabel.attributedText = NSAttributedString(string: placeholder, attributes: [
                .font: placeholderFont, .foregroundColor: UIColor(DSColor.Text.placeholder),
            ])
            field.setNeedsLayout()
        }
        if coordinator.appliedToken != reset.token { coordinator.apply(reset, to: field) }
        // 처음 한 번만 포커스를 잡아요 (나중에 키보드를 내리면 다시 잡지 않아요).
        field.focusIfWanted()
    }

    /// 칸 크기: 폭 = 보이는 글자(비면 안내 글자) 폭 + 커서 자리, 제안 폭을 넘지 않음. 높이 = 그 글자 스타일 줄 높이.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView field: Field, context: Context) -> CGSize? {
        let shown = field.logicalText
        let isPlaceholder = shown.isEmpty
        let font = (isPlaceholder ? field.placeholderFont : field.font) ?? .systemFont(ofSize: textStyle.size)
        let width = ceil((isPlaceholder ? placeholder : shown).size(withAttributes: [.font: font]).width) + Self.caretSlack
        let style = isPlaceholder ? placeholderStyle : textStyle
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
            // 숨은 글자 + 새 글자. 같은 칸에 넣기만 해서 ⌫ 반복이 끊기지 않아요 (시뮬레이터 확인 2026-12-13).
            let shown = MealLineSentinel.shown(reset.text)
            if field.text != shown { field.text = shown }
            field.pendingCursor = reset.cursor
            if field.isFirstResponder { field.placeCursor() }
            field.invalidateIntrinsicContentSize()
        }

        @objc func editingChanged(_ field: UITextField) {
            // 30자 상한은 `shouldChangeCharactersIn`에서 막아요 (QA 버그 2). 여기서는 앞 30자로 자르지 않아요 —
            // 합쳐질 줄 알고 받은 자모가 안 합쳐져 넘쳤을 때만, 치기 전 글자 · 커서로 통째 되돌려요 (조합 중엔 안 건드려요).
            guard let field = field as? Field else { return }
            if field.markedTextRange == nil, let snapshot = pendingSnapshot {
                pendingSnapshot = nil
                if field.logicalText.count > parent.maxLength {
                    field.text = snapshot.text
                    field.restoreSelection(utf16Offset: snapshot.cursor)
                    field.resetKeyboardComposition()
                }
            }
            // 모두 골라 지우기 · 바꾸기 · 실행취소로 숨은 글자가 빠지면 다시 넣어요 (한글 조합이 끝난 뒤).
            if field.markedTextRange == nil { field.repairSentinel() }
            field.updatePlaceholder()
            let text = field.logicalText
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
            // 글자 수는 숨은 글자(`MealLineSentinel`)를 빼고 세요.
            switch MealLineEditing.lengthDecision(current: MealLineSentinel.logical(current),
                                                  replacement: MealLineSentinel.logical(string),
                                                  result: MealLineSentinel.logical(result),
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
            // 조합 중이 아니면, 이 return 처리 안에서 키보드가 커서를 단어 끝으로 옮겼을 때 옮기기 전 자리에서 나눠요.
            let field = textField as? Field
            var selection = field?.characterSelection ?? 0..<0
            if let marked = textField.markedTextRange {
                let caret = textField.offset(from: textField.beginningOfDocument, to: marked.end)
                textField.unmarkText()
                field?.restoreSelection(utf16Offset: caret)
                editingChanged(textField)
                selection = field?.characterSelection ?? selection
            } else {
                selection = caretTracker.selectionForReturn(current: selection)
            }
            caretTracker.endTurn()
            if let reset = parent.onReturn(selection), let field = textField as? Field { apply(reset, to: field) }
            return false  // 포커스를 놓지 않아요 — 키보드가 그대로예요.
        }

        /// return 직전 화면 키보드가 커서를 단어 끝으로 옮기는 것을 걸러 내요 (`MealReturnCaretTracker`).
        var caretTracker = MealReturnCaretTracker()

        func textFieldDidChangeSelection(_ textField: UITextField) {
            guard let field = textField as? Field else { return }
            // 커서 · 고른 범위가 숨은 글자 앞으로 가지 않게 (누르기 · 트랙패드 · 화살표 · 단어 지우기).
            if field.clampSelectionAfterSentinel() { return }
            if caretTracker.selectionChanged(text: field.logicalText, selection: field.characterSelection) {
                DispatchQueue.main.async { [weak self] in self?.caretTracker.endTurn() }
            }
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

    class Field: UITextField {
        @MainActor static weak var focused: Field?

        var wantsFocus = false
        var pendingCursor: Int?
        var placeholderFont: UIFont?
        var onBackspaceAtStart: (() -> Void)?
        /// 안내 글자. 칸 글자가 숨은 글자만 있어도(진짜로는 빈 칸) 보여야 해서 UITextField 기본 안내 글자 대신 직접 그려요.
        let placeholderLabel = UILabel()

        override init(frame: CGRect) {
            super.init(frame: frame)
            placeholderLabel.isUserInteractionEnabled = false
            placeholderLabel.isAccessibilityElement = false
            addSubview(placeholderLabel)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override var text: String? {
            didSet { updatePlaceholder() }
        }

        /// 숨은 글자를 뺀 진짜 글자.
        var logicalText: String { MealLineSentinel.logical(text ?? "") }

        /// 커서가 갈 수 있는 가장 앞 자리 (숨은 글자 바로 뒤).
        private var floorOffset: Int { MealLineSentinel.floorUTF16(text ?? "") }

        override var accessibilityValue: String? {
            get { logicalText.isEmpty ? placeholderLabel.attributedText?.string : logicalText }
            set { super.accessibilityValue = newValue }
        }

        /// VoiceOver 닫기(두 손가락 문지르기): 키보드를 내려요. 화면이 `onFocusChange`를 받아 다른 닫기처럼 저장하고 끝내요.
        /// UIKit 칸이라 SwiftUI `.accessibilityAction(.escape)`는 여기까지 안 와요.
        override func accessibilityPerformEscape() -> Bool {
            isFirstResponder ? resignFirstResponder() : super.accessibilityPerformEscape()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            // UITextField 기본 안내 글자와 같은 자리 (글자 칸, 세로 가운데). `placeholderRect`는 기본 안내 글자가 없으면 0이라 안 써요.
            placeholderLabel.frame = textRect(forBounds: bounds)
        }

        func updatePlaceholder() {
            placeholderLabel.isHidden = !logicalText.isEmpty || markedTextRange != nil
        }

        override func deleteBackward() {
            // 한글 조합 중이면 보통 ⌫(자모 지우기). 커서가 맨 앞(숨은 글자 바로 뒤, 고른 글자 없음)이면 줄 규칙 —
            // 키보드가 ⌫ 반복을 멈추지 않고 계속 불러 줘요 (`MealLineSentinel`).
            guard markedTextRange == nil, let range = selectedTextRange else { return super.deleteBackward() }
            let floor = floorOffset
            let start = offset(from: beginningOfDocument, to: range.start)
            let end = offset(from: beginningOfDocument, to: range.end)
            if end <= floor {
                onBackspaceAtStart?()
                return
            }
            // 고른 범위(단어 지우기 등)가 숨은 글자까지 걸치면 숨은 글자는 남겨요.
            if start < floor { select(utf16: floor..<end) }
            super.deleteBackward()
        }

        /// 지금 커서 · 고른 범위 (진짜 글자 단위, 숨은 글자 뺌). 없으면 글자 끝.
        var characterSelection: Range<Int> {
            let current = text ?? ""
            guard let range = selectedTextRange else { let end = logicalText.count; return end..<end }
            let start = MealLineSentinel.characterOffset(utf16: offset(from: beginningOfDocument, to: range.start), in: current)
            let end = MealLineSentinel.characterOffset(utf16: offset(from: beginningOfDocument, to: range.end), in: current)
            return start..<max(start, end)
        }

        private func select(utf16 range: Range<Int>) {
            guard let start = position(from: beginningOfDocument, offset: range.lowerBound),
                  let end = position(from: beginningOfDocument, offset: range.upperBound) else { return }
            selectedTextRange = textRange(from: start, to: end)
        }

        /// 커서 · 고른 범위가 숨은 글자 앞에 있으면 뒤로 옮겨요. 옮겼으면 `true`.
        func clampSelectionAfterSentinel() -> Bool {
            guard markedTextRange == nil, let range = selectedTextRange else { return false }
            let floor = floorOffset
            let start = offset(from: beginningOfDocument, to: range.start)
            guard start < floor else { return false }
            let end = offset(from: beginningOfDocument, to: range.end)
            select(utf16: floor..<max(floor, end))
            return true
        }

        /// 숨은 글자가 빠지거나 자리를 벗어났으면 진짜 글자 · 커서는 그대로 두고 다시 맞춰요.
        func repairSentinel() {
            let current = text ?? ""
            guard MealLineSentinel.needsRepair(current) else { return }
            let selection = characterSelection
            text = MealLineSentinel.shown(MealLineSentinel.logical(current))
            let shown = text ?? ""
            select(utf16: MealLineSentinel.utf16Offset(character: selection.lowerBound, in: shown)
                     ..< MealLineSentinel.utf16Offset(character: selection.upperBound, in: shown))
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
            // 화면과 함께 사라지면 `textFieldDidEndEditing`이 안 올 수 있어요 — 없는 칸을 쓰는 중으로 기억하지 않게.
            if window == nil, Field.focused === self { Field.focused = nil }
            focusIfWanted()
        }

        /// 처음 한 번 포커스를 잡아요. 다른 칸에서 넘겨받을 땐 바로 — 키보드가 그대로 떠 있고 그 사이 친 글자도 안 사라져요 (B2).
        /// 아무 칸도 안 쓰던 중이면 화면을 그리는 일이 끝난 바로 다음에 — 그리는 중에 잡으면, 내려가던 키보드가 움직임 없이 툭 올라와요.
        func focusIfWanted() {
            guard window != nil, wantsFocus else { return }
            guard Field.focused == nil else { return focusNow() }
            DispatchQueue.main.async { [weak self] in
                guard let self, window != nil, wantsFocus else { return }
                focusNow()
            }
        }

        /// 바로 포커스를 잡고 커서를 놓아요.
        func focusNow() {
            guard becomeFirstResponder() else { return }
            wantsFocus = false
            placeCursor()
        }

        /// 커서를 `pendingCursor` 글자째(없으면 끝)에 놓아요 (숨은 글자 뒤에서 셈).
        func placeCursor() {
            let utf16 = MealLineSentinel.utf16Offset(character: pendingCursor ?? logicalText.count, in: text ?? "")
            select(utf16: utf16..<utf16)
        }
    }
}

extension MealLineField {
    /// 다른 종이로 옮겨 가는 동안 포커스를 잠깐 맡아요. 종이가 한 덩어리로 움직여서(`geometryGroup`) 옛 칸이 새 칸보다 먼저 없어지는데,
    /// 그 사이 포커스를 쥔 칸이 없으면 키보드가 내려갔다 올라와요. 새 칸이 받아 가면(`focusIfWanted`) 없어져요.
    @MainActor static func holdFocus() {
        guard let field = Field.focused, let window = field.window else { return }
        let holder = Holder(frame: .zero)
        holder.autocorrectionType = field.autocorrectionType
        holder.spellCheckingType = field.spellCheckingType
        holder.smartInsertDeleteType = field.smartInsertDeleteType
        holder.returnKeyType = field.returnKeyType
        holder.enablesReturnKeyAutomatically = field.enablesReturnKeyAutomatically
        holder.accessibilityElementsHidden = true
        holder.alpha = 0
        window.addSubview(holder)
        guard holder.becomeFirstResponder() else { return holder.removeFromSuperview() }
        Field.focused = holder
        // 새 칸이 안 생기면 키보드를 붙잡고 있지 않아요.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak holder] in
            if let holder, holder.isFirstResponder { holder.resignFirstResponder() }
        }
    }

    private final class Holder: Field {
        override func resignFirstResponder() -> Bool {
            guard super.resignFirstResponder() else { return false }
            if Field.focused === self { Field.focused = nil }
            DispatchQueue.main.async { self.removeFromSuperview() }
            return true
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
