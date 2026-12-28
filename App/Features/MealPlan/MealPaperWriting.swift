import SwiftUI
import DesignSystem

/// 포스트잇 뷰에서 바로 적기 (결정 2026-12-28) — 지금 어느 종이의 어디에 쓰는지.
/// 글자 · 커서 · return · ⌫ 처리는 리스트 뷰와 같은 입력 칸(`MealLineField`)과 규칙(`MealLineEditing`)을 써요.
/// ⌫는 전부터 있던 요리까지 리스트 뷰처럼 올라가요 (사용자 결정 2026-12-28 "리스트뷰처럼 글자 지울 수는 없나?").
struct MealPaperSession: Equatable {
    /// 쓰는 종이: 1(월)–7(일), nil = 요일 미정.
    let weekday: Int?
    /// 새 줄이 들어갈 자리: 이 요리 바로 아래 (적힌 요리에서 return). nil이면 종이 맨 아래.
    var after: UUID?
    /// 이름을 눌러 고치기 시작한 요리 (`MealPressHintRecord`).
    var tapped: UUID?
}

/// "꾹 누르면 요일을 바꿀 수 있어요." 안내를 벌써 보여 줬는지 — 요리 이름을 눌러 처음 고치고 키보드를 닫았을 때 한 번만 (결정 2026-12-28).
/// 앞 버전은 짧게 누를 때마다 떠서 저장한 게 없어요 — 업데이트한 뒤에도 한 번은 떠요.
struct MealPressHintRecord {
    var defaults: UserDefaults = .standard

    static let key = "mealPlan.pressHintShown"

    var isShown: Bool { defaults.bool(forKey: Self.key) }
    func markShown() { defaults.set(true, forKey: Self.key) }
}

/// 종이의 한 줄: 적은 요리, 또는 지금 쓰는 줄. 쓰는 줄은 어느 자리에 있든 같은 ID라서 return · ⌫로 줄이 바뀌어도 키보드가 안 끊겨요.
enum MealPaperLine: Identifiable {
    case row(MealPlanEntry)
    case editor

    var id: String {
        switch self {
        case .row(let entry): entry.id.uuidString
        case .editor: "paper-editor"
        }
    }

    /// `editing`: 고쳐 쓰는 줄. 새 줄이면 nil — `after` 바로 아래, 그것도 없으면 맨 아래.
    /// 그 줄이 다른 기기에서 지워졌거나 옮겨 갔어도 쓰는 줄은 남아요.
    static func lines(_ entries: [MealPlanEntry], isWriting: Bool, editing: UUID?, after: UUID? = nil) -> [MealPaperLine] {
        guard isWriting else { return entries.map(MealPaperLine.row) }
        let top = above(entries, editing: editing, after: after)
        let below = entries.dropFirst(top.count).filter { $0.id != editing }
        return top.map(MealPaperLine.row) + [.editor] + below.map(MealPaperLine.row)
    }

    /// 쓰는 줄 위에 있는 요리들. 맨 뒤가 ⌫로 올라갈 윗줄이에요.
    static func above(_ entries: [MealPlanEntry], editing: UUID?, after: UUID? = nil) -> [MealPlanEntry] {
        if let index = entries.firstIndex(where: { $0.id == editing }) { return Array(entries[..<index]) }
        if let index = entries.firstIndex(where: { $0.id == after }) { return Array(entries[...index]) }
        return entries
    }
}

/// 종이가 그릴 쓰는 줄 (화면 `MealPlanView`가 만들어요).
struct MealPaperEditor {
    /// 쓰는 종이: 1(월)–7(일), nil = 요일 미정.
    let weekday: Int?
    /// 고쳐 쓰는 줄. 새 줄이면 nil.
    let entryID: UUID?
    /// 새 줄이 들어갈 자리 (`MealPaperSession.after`).
    var afterID: UUID?
    let text: Binding<String>
    let reset: MealEditorReset
    let onReturn: (Range<Int>) -> MealEditorReset?
    let onBackspaceAtStart: () -> MealEditorReset?
    let onFocusChange: (Bool) -> Void
    let onClose: () -> Void

    func lines(_ entries: [MealPlanEntry]) -> [MealPaperLine] {
        MealPaperLine.lines(entries, isWriting: true, editing: entryID, after: afterID)
    }

    func above(_ entries: [MealPlanEntry]) -> [MealPlanEntry] {
        MealPaperLine.above(entries, editing: entryID, after: afterID)
    }

    /// 쓰는 글자가 요리로 셀 만한지 (빈 칸만 있으면 아님).
    @MainActor var hasName: Bool { !MealPlanStore.normalizedName(text.wrappedValue).isEmpty }
}

/// 종이 위 쓰는 줄 (이름 줄과 같은 자리 · 높이 28). 태그 · 안내 글자는 없어요.
struct MealPaperEditorRow: View {
    let editor: MealPaperEditor
    var style: DSTextStyle = DSFont.bodyLarge
    var ink: Color = DSColor.Text.primary

    var body: some View {
        MealLineField(text: editor.text, reset: editor.reset, placeholder: "", textStyle: style, ink: ink,
                      fieldLabel: "\(MealPaperText.place(editor.weekday)), 요리 이름",
                      onReturn: editor.onReturn, onBackspaceAtStart: editor.onBackspaceAtStart,
                      onFocusChange: editor.onFocusChange)
            // 이름 줄(`MealRow`)처럼 글자 크기와 상관없이 28 칸 가운데.
            .frame(maxWidth: .infinity, minHeight: MealPlannerView.Layout.rowHeight,
                   maxHeight: MealPlannerView.Layout.rowHeight, alignment: .leading)
    }
}

/// 입력 칸 ↔ 이름 줄이 바뀌는 모습. 같은 글자라 서서히 바꾸면 겹쳐 보여요 (긴 이름은 한 줄 ↔ 두 줄, 사용자 폰 2026-12-28) — 바로 바꿔요.
/// 종이 높이는 그대로 움직여요. 쓰는 것과 상관없는 줄(삭제 · 옮기기 · 실행취소)은 전처럼 서서히.
enum MealPaperSwap {
    static func isInstant(_ id: UUID, isWriting: Bool, settledID: UUID?) -> Bool { isWriting || id == settledID }

    static func row(_ id: UUID, isWriting: Bool, settledID: UUID?) -> AnyTransition {
        isInstant(id, isWriting: isWriting, settledID: settledID) ? .identity : .opacity
    }
}

/// 포스트잇 뷰에서 막 옮겨 온 요리 강조 (`MealArrivalHighlight`).
struct MealPaperArrival {
    /// 보여 줄 자리: 이름 위로 머리 높이만큼, 아래로 토스트에 안 가리는 만큼 (`Layout.arrivalBottom`). 다 보이면 스크롤하지 않아요.
    static let scrollID = "paper-arrival"

    let arrival: MealArrival
    let isLit: Bool
    /// 스크롤 → 켜기 → 끄기. 스크롤만 화면이 해요.
    let run: @MainActor (_ scroll: () -> Void) async -> Void

    /// 이름 · 그은 선의 색: 띠가 켜진 동안만 다른 요일 종이처럼 검은색 — 토 · 일의 흰 글자는 연한 띠 위에서 안 읽혀요 (사용자 결정 2026-12-28).
    /// 띠와 같은 값(`isLit`)에서 나와서 같이 켜지고 같이 꺼져요.
    func ink(_ id: UUID, on paper: Int?, paperInk: Color) -> Color {
        isLit && arrival.marks(id, on: .init(weekday: paper)) ? DSColor.Text.primary : paperInk
    }
}

/// 종이 높이는 부드럽게, 줄은 바로 바뀌는 움직임 (⌫로 줄이 줄어듦 · 두 줄 이름이 한 줄 ↔ 두 줄, `MealPlanView.animatePaper`) —
/// 줄까지 같이 움직이면 서로 다른 줄의 글자가 겹쳐 지나가요. 높이만 따로 움직이게 하면(`transaction(_:body:)`) 종이와 아래 종이들이 한 번에 튀어서,
/// 화면 전체를 움직이고 종이 안의 줄만 빼요.
private struct MealPaperKeepsRowsKey: TransactionKey {
    static let defaultValue = false
}

extension Transaction {
    var keepsPaperRows: Bool {
        get { self[MealPaperKeepsRowsKey.self] }
        set { self[MealPaperKeepsRowsKey.self] = newValue }
    }
}

extension View {
    /// 종이의 줄 목록: `keepsPaperRows`면 움직임 없이 바로 바뀌어요.
    func paperRows() -> some View {
        transaction { if $0.keepsPaperRows { $0.animation = nil } }
    }

    /// 종이 높이. 종이 자리는 한 덩어리로 움직여서(`geometryGroup`), 위 종이가 줄고 늘 때 바로 바뀌는 줄도 종이와 같이 가요.
    func paperHeight(_ height: CGFloat) -> some View { frame(height: height, alignment: .top) }
}

/// 쓰는 종이에서 스크롤로 보여 줄 만큼. 다 보이면 스크롤하지 않아요 (`MealPlannerView.reveal`).
struct MealPaperReveal: ViewModifier {
    static let id = "paper-reveal"

    let isWriting: Bool
    let paperHeight: CGFloat
    /// 쓰는 줄 위 끝 (종이 위 끝 기준).
    let rowTop: CGFloat
    /// 키보드 위로 보이는 높이.
    let viewport: CGFloat

    func body(content: Content) -> some View {
        content.background(alignment: .top) {
            if isWriting {
                let range = Self.range(paperHeight: paperHeight, rowTop: rowTop, viewport: viewport)
                Color.clear
                    .frame(height: range.upperBound - range.lowerBound)
                    .id(Self.id)
                    .padding(.top, range.lowerBound)
                    .accessibilityHidden(true)
            }
        }
    }

    /// 보여 줄 세로 자리 (순수 계산, 종이 위 끝 기준). 머리까지 종이 전체가 들어가면 전체(위아래 8),
    /// 안 들어가면 쓰는 줄이 먼저고 그 위로 들어가는 만큼.
    static func range(paperHeight: CGFloat, rowTop: CGFloat, viewport: CGFloat) -> ClosedRange<CGFloat> {
        let gap = DSSpacing.s2
        guard paperHeight + gap * 2 > viewport else { return -gap...paperHeight + gap }
        let bottom = rowTop + MealPlannerView.Layout.rowHeight + gap
        return min(max(-gap, bottom - viewport), rowTop)...bottom
    }

    /// 쓰는 줄 위 끝 (순수 계산). `firstRow`: 첫 줄 위 끝, `lineCounts`: 쓰는 줄 위에 있는 요리마다 이름 줄 수.
    static func rowTop(firstRow: CGFloat, lineCounts: [Int]) -> CGFloat {
        firstRow + CGFloat(lineCounts.reduce(0) { $0 + max($1, 1) }) * MealPlannerView.Layout.lineSpacing
    }
}

enum MealPaperText {
    static func place(_ weekday: Int?) -> String { weekday.map { MealDayText.weekdays[$0 - 1] } ?? MealUnsetLayout.title }
    /// VoiceOver 동작 이름 (빈 곳 누르기 대신).
    static func writeAction(_ weekday: Int?) -> String { "\(place(weekday))에 요리 적기" }
}
