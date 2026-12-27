import SwiftUI
import Testing
import UIKit
@testable import DesignSystem

@Suite("칸 고르기 — Group Header · Option · Radio · Button Group · 시트 상태")
@MainActor
struct CompartmentPickerTests {
    typealias Choice = CompartmentPickerState.Choice

    private func size<V: View>(_ view: V, width: CGFloat = 322) -> CGSize {
        let host = UIHostingController(rootView: view.environment(\.dynamicTypeSize, .large))
        return host.sizeThatFits(in: CGSize(width: width, height: 2000))
    }

    // MARK: 상태

    @Test("처음(현재칸 없음): 모두 접힘 · 고른 칸 없음 · 버튼 꺼짐")
    func initialEmpty() {
        let state = CompartmentPickerState()
        #expect(state.expandedGroup == nil)
        #expect(state.selection == nil)
        #expect(!state.canConfirm)
        #expect(state.radio(for: Choice(group: "freezer", option: "snacksIce")) == .off)
    }

    @Test("칸을 고르면 버튼이 켜지고 그 칸만 On")
    func selectEnables() {
        var state = CompartmentPickerState()
        state.toggle(group: "freezer")
        let picked = state.select(Choice(group: "freezer", option: "snacksIce"))
        #expect(picked)
        #expect(state.canConfirm)
        #expect(state.radio(for: Choice(group: "freezer", option: "snacksIce")) == .on)
        #expect(state.radio(for: Choice(group: "freezer", option: "riceBread")) == .off)
        state.select(Choice(group: "freezer", option: "riceBread"))
        #expect(state.radio(for: Choice(group: "freezer", option: "snacksIce")) == .off)
    }

    @Test("한 번에 한 무리만 펼쳐요 · 다시 누르면 접혀요 · 접어도 고른 칸은 남아요")
    func accordion() {
        var state = CompartmentPickerState()
        state.toggle(group: "fridge")
        state.select(Choice(group: "fridge", option: "drinks"))
        state.toggle(group: "freezer")
        #expect(state.isExpanded("freezer") && !state.isExpanded("fridge"))
        state.toggle(group: "freezer")
        #expect(state.expandedGroup == nil)
        #expect(state.selection == Choice(group: "fridge", option: "drinks"))
    }

    @Test("이미 고른 줄을 다시 열면: 그 무리 펼침 + 현재칸 + 그 칸을 고른 채로 (버튼 켜짐)")
    func reopenWithCurrent() {
        let current = Choice(group: "freezer", option: "snacksIce")
        let state = CompartmentPickerState(current: current)
        #expect(state.isExpanded("freezer"))
        #expect(state.isCurrent(current))
        #expect(state.selection == current)
        #expect(state.canConfirm)
    }

    @Test("고를 수 없는 칸(흐림)은 Disabled · 눌러도 안 골라져요 (내 주방 지금 칸)")
    func disabledChoice() {
        let current = Choice(group: "fridge", option: "dairyEgg")
        var state = CompartmentPickerState(current: current, disabled: [current])
        #expect(state.isExpanded("fridge"))
        #expect(state.selection == nil && !state.canConfirm)
        #expect(state.radio(for: current) == .disabled)
        let picked = state.select(current)
        #expect(!picked)
        #expect(state.selection == nil)
    }

    // MARK: 컴포넌트 크기 · 색

    @Test("Radio: 지름 20, Off 테 1 border/default · On 테 7 border/selected · Disabled 테 7 border/default")
    func radio() {
        #expect(Radio.diameter == 20)
        #expect(Radio.ringWidth(.off) == 1 && Radio.ringColor(.off) == DSColor.Border.default)
        #expect(Radio.ringWidth(.on) == 7 && Radio.ringColor(.on) == DSColor.Border.selected)
        #expect(Radio.ringWidth(.disabled) == 7 && Radio.ringColor(.disabled) == DSColor.Border.default)
        #expect(size(Radio(.on)) == CGSize(width: 20, height: 20))
    }

    @Test("List Row/Group Header: 높이 44 · 아이콘 24")
    func groupHeader() {
        #expect(ListGroupHeader<EmptyView>.height == 44)
        #expect(ListGroupHeader<EmptyView>.iconSide == 24)
        let view = ListGroupHeader("냉장", isExpanded: false, action: {}) { DSIcon.energy.image }
        #expect(size(view).height == 44)
    }

    @Test("List Row/Option: 높이 40 · 가지 선 16×40 · 현재칸 태그가 있어도 40")
    func optionRow() {
        #expect(ListOptionRow<Radio>.height == 40)
        #expect(ListOptionRow<Radio>.branchSize == CGSize(width: 16, height: 40))
        #expect(size(ListOptionRow("간식, 얼음", radio: .off)).height == 40)
        #expect(size(ListOptionRow("유제품, 계란", branch: .last, tag: "현재칸", radio: .disabled)).height == 40)
        // 긴 이름은 줄을 넓히지 않고 잘려요 (오른쪽 슬롯이 밀려나지 않게).
        let long = String(repeating: "아주긴요리", count: 6)
        #expect(size(ListOptionRow(long, radio: .off), width: 295).width == 295)
        for branch in ListOptionRow<Radio>.Branch.allCases {
            #expect(UIImage(named: branch.assetName, in: .module, with: nil)?.size == CGSize(width: 16, height: 40))
        }
    }

    @Test("Checkbox: 20×20 · Off는 테만, On은 bg/accent · 꺼짐은 bg/disabled, 일부만 고름은 가로줄")
    func selectionCheckbox() {
        typealias Box = SelectionCheckbox
        #expect(Box.State.allCases.allSatisfy { size(Box($0)) == CGSize(width: 20, height: 20) } && Box.iconSide == 16)
        #expect(Box.fill(.off) == nil && Box.icon(.off) == nil)
        #expect(Box.fill(.on) == DSColor.Background.accent && Box.fill(.onMultiple) == DSColor.Background.accent)
        #expect(Box.fill(.disabled) == DSColor.Background.disabled && Box.fill(.disabledMultiple) == DSColor.Background.disabled)
        #expect(Box.icon(.on) == .check && Box.icon(.disabled) == .check)
        #expect(Box.icon(.onMultiple) == .dash && Box.icon(.disabledMultiple) == .dash && DSIcon.dash.isTemplate)
        #expect(size(ListOptionRow("카레", branch: nil, strikeSeed: 3) { SelectionCheckbox(isOn: true) }).height == 40)
    }

    @Test("FitHeightLayout: 내용이 짧으면 내용 높이, 길면 정한 높이까지")
    func fitHeightLimit() {
        func height(_ rows: CGFloat) -> CGFloat {
            size(FitHeightLayout(maxHeight: 200) { ScrollView { Color.clear.frame(height: rows) } }).height
        }
        #expect(height(120) == 120)
        #expect(height(500) == 200)
    }

    @Test("Button Group: Primary 높이 44 · 폭 채움, Secondary 폭 115")
    func buttonGroup() {
        let primaryOnly = ButtonGroup(primary: .init("이 칸으로 정하기", icon: .arrowCurl) {}, isPrimaryEnabled: false)
        #expect(size(primaryOnly) == CGSize(width: 322, height: 44))
        #expect(ButtonGroup.secondaryWidth == 115)
    }

    @Test("칸 고르기 시트 처음: 판 높이 358 (머리 82 + 위 12 + 공간 4줄 176 + 20 + 버튼 44 + 아래 24, Figma `1756:33998`)")
    func sheetHeight() {
        let groups = ["fridge", "freezer", "pantry", "seasoning"].map {
            CompartmentPickerSheet.Group(id: $0, title: $0, icon: DSIcon.energy.image,
                                         options: [.init(id: "a", title: "a")])
        }
        let sheet = CompartmentPickerSheet(title: "칸 고르기", confirmTitle: "이 칸으로 정하기", groups: groups,
                                           onConfirm: { _ in }, onCancel: {})
        #expect(size(sheet, width: 362) == CGSize(width: 362, height: 358))
    }

    @Test("떠 있는 시트: 아래 · 좌우 20, 끌어 닫기 120 넘게 또는 예상 끝이 판 절반 넘게")
    func floatingSheet() {
        #expect(FloatingSheetMotion.inset == 20)
        #expect(FloatingSheetMotion.shouldDismiss(translation: 121, predictedEnd: 121, sheetHeight: 358))
        #expect(!FloatingSheetMotion.shouldDismiss(translation: 60, predictedEnd: 100, sheetHeight: 358))
        #expect(FloatingSheetMotion.shouldDismiss(translation: 60, predictedEnd: 200, sheetHeight: 358))
    }

    @Test("꺾쇠 아이콘은 템플릿 20×20")
    func carets() {
        for icon in [DSIcon.caretDown, .caretUp] {
            #expect(icon.isTemplate && icon.nativeSide == 20)
        }
    }

    @Test("VoiceOver 칸 줄 이름: 지금 칸 · 고를 수 없음 (QA B2)")
    func optionAccessibilityLabel() {
        #expect(CompartmentPickerSheet.optionAccessibilityLabel(group: "냉동", option: "간식, 얼음", isCurrent: true, isDisabled: true)
                == "냉동 간식, 얼음, 현재칸, 고를 수 없음")
        #expect(CompartmentPickerSheet.optionAccessibilityLabel(group: "냉동", option: "밥, 면, 빵", isCurrent: false, isDisabled: false)
                == "냉동 밥, 면, 빵")
    }

    @Test("크기만 바뀌는 배치(목록이 판에 안 들어가 스크롤이 될 때 포함)에서 칸 줄을 새로 만들지 않아요 — 기기 강제종료(2026-12-15) 회귀")
    func layoutDoesNotRebuildRows() {
        let groups = ["fridge", "freezer"].map { id in
            CompartmentPickerSheet.Group(id: id, title: id, icon: DSIcon.energy.image,
                                         options: (0..<5).map { .init(id: "o\($0)", title: "칸 \($0)") })
        }
        let sheet = CompartmentPickerSheet(title: "칸 고르기", confirmTitle: "이 칸으로 정하기", groups: groups,
                                           current: .init(group: "freezer", option: "o1"),
                                           onConfirm: { _ in }, onCancel: {})
        let host = UIHostingController(rootView: sheet.environment(\.dynamicTypeSize, .large))
        let tall = host.sizeThatFits(in: CGSize(width: 362, height: 2000))
        let built = CompartmentPickerSheet.debugOptionRowBuilds
        #expect(built > 0)
        // 판이 목록보다 작으면 목록은 스크롤로 줄어들어요 (예전 ViewThatFits와 같은 결과).
        let short = host.sizeThatFits(in: CGSize(width: 362, height: 300))
        #expect(short.height <= 300 + 0.5 && short.height < tall.height)
        let again = host.sizeThatFits(in: CGSize(width: 362, height: 2000))
        #expect(again == tall)
        #expect(CompartmentPickerSheet.debugOptionRowBuilds == built)
    }
}
