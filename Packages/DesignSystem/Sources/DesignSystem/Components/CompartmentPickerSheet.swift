import SwiftUI

/// 칸 고르기 시트의 상태 (순수 값 — 테스트로 확인해요). 명세 `kitchen-space.md` 4-12 · `shopping.md` 3-4 (결정 2026-12-14 · 12-15).
/// - 한 번에 한 무리(공간)만 펼쳐요. 다른 무리를 펴면 앞 무리는 접혀요. 펼친 무리를 다시 누르면 접혀요.
/// - 고른 칸은 무리를 접어도 남아요 (하나만).
/// - 처음: `current`가 없으면 모두 접힘 · 고른 칸 없음 · 버튼 꺼짐. 있으면 그 무리 펼침 + 그 칸에 `현재칸` 태그,
///   고를 수 있는 칸이면(= `disabled`에 없으면) 그 칸을 고른 채로 시작해요.
/// - `disabled` 칸은 흐린 `Radio`(Disabled — Figma "current location (cannot pick)")이고 눌러도 안 골라져요.
///   내 주방 칸 옮기기 · 장보기 모두 지금 칸을 `current`이자 `disabled`로 넘겨요 (Figma `1116:36922`, 결정 2026-12-15).
public struct CompartmentPickerState: Equatable, Sendable {
    /// 고른 칸 = 무리 id + 칸 id.
    public struct Choice: Hashable, Sendable {
        public var group: String
        public var option: String

        public init(group: String, option: String) {
            self.group = group
            self.option = option
        }
    }

    public private(set) var expandedGroup: String?
    public private(set) var selection: Choice?
    public let current: Choice?
    public let disabled: Set<Choice>

    public init(current: Choice? = nil, disabled: Set<Choice> = []) {
        self.current = current
        self.disabled = disabled
        expandedGroup = current?.group
        selection = current.flatMap { disabled.contains($0) ? nil : $0 }
    }

    public func isExpanded(_ group: String) -> Bool { expandedGroup == group }

    /// 무리 머리 누르기.
    public mutating func toggle(group: String) {
        expandedGroup = expandedGroup == group ? nil : group
    }

    /// 칸 누르기. 고를 수 없는 칸이면 그대로 두고 false.
    @discardableResult
    public mutating func select(_ choice: Choice) -> Bool {
        guard !disabled.contains(choice) else { return false }
        selection = choice
        return true
    }

    /// 아래 버튼이 켜지는지 — 칸을 하나 골랐을 때.
    public var canConfirm: Bool { selection != nil }

    public func radio(for choice: Choice) -> Radio.State {
        if disabled.contains(choice) { return .disabled }
        return selection == choice ? .on : .off
    }

    public func isCurrent(_ choice: Choice) -> Bool { current == choice }
}

/// 공용 `칸 고르기` 시트 (Figma 장보기 `1756:33998` 처음 · `1756:34571` 고르는 중, 내 주방 칸 옮기기 `1116:36922` · `1116:40360`).
/// 흰 판(모서리 32 `Radius/8`, 그림자 `Shadow/Float`) 안: `SheetHeader`(손잡이 + 제목 + 닫기 `Button/Icon` Subtle)
/// · 내용(위 12 · 좌우 20 · 사이 20): 무리 목록(`ListGroupHeader` + 펼친 무리의 `ListOptionRow`) · `ButtonGroup`(Primary) · 아래 24.
/// 화면에 띄우기(뒤 어둡게 · 아래 20 · 좌우 12)는 `dsFloatingSheet`가 맡아요.
/// 다른 시트 안에서 내용만 바꿔 칸을 고를 때는 `CompartmentPickerContent`를 써요.
public struct CompartmentPickerSheet: View {
    /// 무리 (공간).
    public struct Group: Identifiable {
        public var id: String
        public var title: String
        /// 머리 앞 아이콘 (24, 원래 색).
        public var icon: Image?
        public var options: [Option]

        public init(id: String, title: String, icon: Image? = nil, options: [Option]) {
            self.id = id
            self.title = title
            self.icon = icon
            self.options = options
        }
    }

    /// 고르는 줄 (칸).
    public struct Option: Identifiable {
        public var id: String
        public var title: String

        public init(id: String, title: String) {
            self.id = id
            self.title = title
        }
    }

    /// `현재칸` 태그 글자 (Figma `Current Tag`).
    public static let currentTagTitle = "현재칸"

    let title: String
    let onCancel: () -> Void
    let content: CompartmentPickerContent

    /// - Parameters:
    ///   - current: 지금 고른 · 놓인 칸 (`현재칸`). 없으면 처음 모양(모두 접힘 · 버튼 꺼짐).
    ///   - disabled: 고를 수 없는 칸 (흐림).
    public init(title: String, confirmTitle: String, groups: [Group],
                current: CompartmentPickerState.Choice? = nil, disabled: Set<CompartmentPickerState.Choice> = [],
                onConfirm: @escaping (CompartmentPickerState.Choice) -> Void, onCancel: @escaping () -> Void) {
        self.title = title
        self.onCancel = onCancel
        content = CompartmentPickerContent(confirmTitle: confirmTitle, groups: groups, current: current, disabled: disabled,
                                           halvesLastRow: false, onConfirm: onConfirm)
    }

    public var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title) {
                IconButton(.close, label: "닫기", action: onCancel)
                    .padding(.trailing, -SheetHeader<EmptyView>.touchOutset) // 그리는 28pt를 Figma 자리(오른쪽 20)에
            }
            content
        }
        .dsFloatingSheetPanel(onCancel: onCancel)
    }

    /// VoiceOver 칸 줄 이름: "냉동 간식, 얼음" · 지금 칸이면 ", 현재칸" · 고를 수 없으면 ", 고를 수 없음".
    static func optionAccessibilityLabel(group: String, option: String, isCurrent: Bool, isDisabled: Bool) -> String {
        var parts = ["\(group) \(option)"]
        if isCurrent { parts.append(currentTagTitle) }
        if isDisabled { parts.append("고를 수 없음") }
        return parts.joined(separator: ", ")
    }

    #if DEBUG
    /// 테스트용: 칸 줄을 만든 횟수. 크기만 바뀌는 배치(시트 끌기 · 닫기 움직임)에서 늘면 안 돼요 — 배치 중에 줄을 새로 만들면
    /// iOS 26 기기의 비동기 렌더 스레드에서 만들어져 Swift 6 격리 검사로 앱이 꺼졌어요 (2026-12-15 강제종료).
    static var debugOptionRowBuilds = 0
    #endif
}

/// `칸 고르기`의 내용 — 제목 아래 부분(위 12 · 좌우 20 · 사이 20 · 아래 24): 무리 목록 + `ButtonGroup`.
/// `CompartmentPickerSheet`가 쓰고, 이미 떠 있는 시트 안에서 내용만 바꿔 칸을 고를 때 바로 써요 (장보기 정리 시트 `1904:47728`).
public struct CompartmentPickerContent: View {
    let confirmTitle: String
    let groups: [CompartmentPickerSheet.Group]
    /// 자리가 모자랄 때 마지막 줄이 반쯤 보이게 목록 높이를 맞춰요 (`SheetList` — 바깥 시트에 `.sheetListHeightLimit()`이 있을 때).
    let halvesLastRow: Bool
    let onConfirm: (CompartmentPickerState.Choice) -> Void
    @State private var state: CompartmentPickerState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(confirmTitle: String, groups: [CompartmentPickerSheet.Group],
                current: CompartmentPickerState.Choice? = nil, disabled: Set<CompartmentPickerState.Choice> = [],
                halvesLastRow: Bool = true, onConfirm: @escaping (CompartmentPickerState.Choice) -> Void) {
        self.confirmTitle = confirmTitle
        self.groups = groups
        self.halvesLastRow = halvesLastRow
        self.onConfirm = onConfirm
        _state = State(initialValue: CompartmentPickerState(current: current, disabled: disabled))
    }

    /// 무리 펴기 · 접기 움직임 (임시 0.2초, 손 움직임 줄이기면 없음).
    static let expandAnimation: Animation = .easeInOut(duration: 0.2)

    public var body: some View {
        VStack(spacing: DSSpacing.s5) {
            if halvesLastRow {
                SheetList { rows }
            } else {
                // 목록이 판에 들어가면 목록 높이 그대로, 안 들어가면 남은 높이만큼 줄고 스크롤돼요.
                // `ViewThatFits { list; ScrollView { list } }`를 쓰지 않아요: 크기를 재다가 두 번째 목록을 그때 새로 만들어,
                // iOS 26 기기에선 그게 비동기 렌더 스레드에서 일어나 앱이 꺼졌어요 (2026-12-15). 목록은 한 벌만 만들어요.
                FitHeightLayout {
                    ScrollView { VStack(spacing: 0) { rows } }.scrollBounceBehavior(.basedOnSize)
                }
            }
            ButtonGroup(primary: .init(confirmTitle, icon: .arrowCurl) {
                if let selection = state.selection { onConfirm(selection) }
            }, isPrimaryEnabled: state.canConfirm)
        }
        .padding(.top, DSSpacing.s3)
        .padding(.horizontal, DSSpacing.s5)
        .padding(.bottom, DSSpacing.s6)
    }

    /// 무리 머리와 펼친 칸들 — 하나하나가 목록의 줄이에요.
    private var rows: some View {
        ForEach(groups) { group in
            ListGroupHeader(group.title, isExpanded: state.isExpanded(group.id), action: {
                withAnimation(reduceMotion ? nil : Self.expandAnimation) { state.toggle(group: group.id) }
            }) {
                if let icon = group.icon { icon.resizable().scaledToFit() }
            }
            if state.isExpanded(group.id) {
                ForEach(Array(group.options.enumerated()), id: \.element.id) { index, option in
                    optionRow(option, in: group, isLast: index == group.options.count - 1)
                        .transition(.opacity)
                }
            }
        }
    }

    private func optionRow(_ option: CompartmentPickerSheet.Option, in group: CompartmentPickerSheet.Group, isLast: Bool) -> some View {
        #if DEBUG
        CompartmentPickerSheet.debugOptionRowBuilds += 1
        #endif
        let choice = CompartmentPickerState.Choice(group: group.id, option: option.id)
        let radio = state.radio(for: choice)
        let isCurrent = state.isCurrent(choice)
        return Button {
            state.select(choice)
        } label: {
            ListOptionRow(option.title, branch: isLast ? .last : .middle,
                          tag: isCurrent ? CompartmentPickerSheet.currentTagTitle : nil, radio: radio)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // `.disabled`는 줄 전체(이름 · 태그)를 흐리게 해요. Figma `1116:36922`는 `Radio`만 회색이고 이름 · `현재칸`은 그대로라
        // 누르기만 막아요 (`select`도 고를 수 없는 칸은 거절).
        .allowsHitTesting(radio != .disabled)
        .accessibilityLabel(CompartmentPickerSheet.optionAccessibilityLabel(group: group.title, option: option.title,
                                                                            isCurrent: isCurrent, isDisabled: radio == .disabled))
        .accessibilityAddTraits(radio == .on ? .isSelected : [])
        // 고를 수 없는 칸(Figma `Radio` Disabled = current location)은 버튼으로 읽지 않아요 (QA 2026-12-15 B2, 보이는 건 그대로).
        .accessibilityRemoveTraits(radio == .disabled ? .isButton : [])
    }
}

#Preview("칸 고르기 시트") {
    let groups: [CompartmentPickerSheet.Group] = [
        .init(id: "fridge", title: "냉장", icon: DSIcon.energy.image,
              options: [.init(id: "a", title: "유제품, 계란"), .init(id: "b", title: "음료")]),
        .init(id: "freezer", title: "냉동", icon: DSIcon.energy.image,
              options: [.init(id: "c", title: "간식, 얼음"), .init(id: "d", title: "밥, 면, 빵")]),
    ]
    ZStack(alignment: .bottom) {
        DSColor.Background.dimSheet.ignoresSafeArea()
        CompartmentPickerSheet(title: "칸 고르기", confirmTitle: "이 칸으로 정하기", groups: groups,
                               onConfirm: { _ in }, onCancel: {})
            .padding(DSSpacing.s5)
    }
}

/// 자식 하나를 자기 원래 높이(스크롤 뷰면 내용 높이)로 두되, 받은 높이가 더 작으면 그만큼 줄여요.
/// 크기만 계산해서, 배치 중에 뷰를 새로 만들지 않아요 (`ViewThatFits`와 달라요).
struct FitHeightLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let ideal = child.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        let height = proposal.height.map { min($0, ideal.height) } ?? ideal.height
        return CGSize(width: proposal.width ?? ideal.width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading,
                              proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}
