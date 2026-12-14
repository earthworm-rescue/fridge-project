import SwiftUI
import Testing
import UIKit
@testable import DesignSystem

@Suite("장보기 컴포넌트 — Dropdown · Receipt · List Row/Shopping · List Header")
@MainActor
struct ShoppingComponentTests {
    private func size<V: View>(_ view: V, width: CGFloat = 362) -> CGSize {
        let host = UIHostingController(rootView: view.environment(\.dynamicTypeSize, .large))
        return host.sizeThatFits(in: CGSize(width: width, height: 2000))
    }

    @Test("Dropdown 설정: 기본 5개 · 칸 44, 44 미만은 44, 음수 개수는 0")
    func dropdownConfiguration() {
        typealias C = Dropdown<DropdownTestItem, EmptyView>.Configuration
        let base = C()
        #expect(base.maxCount == 5 && base.rowHeight == 44 && base.placement == .automatic)
        #expect(C(rowHeight: 36).rowHeight == 44)
        #expect(C(maxCount: -1).maxCount == 0)
        #expect(Dropdown<DropdownTestItem, EmptyView>.height(count: 8) == 220)
    }

    @Test("Dropdown 방향: 자동은 아래 자리가 모자라고 위가 더 넓을 때만 위로")
    func dropdownPlacement() {
        typealias D = Dropdown<DropdownTestItem, EmptyView>
        #expect(!D.resolvedPlacementIsAbove(.automatic, height: 220, spaceBelow: 300, spaceAbove: 500))
        #expect(D.resolvedPlacementIsAbove(.automatic, height: 220, spaceBelow: 100, spaceAbove: 500))
        #expect(!D.resolvedPlacementIsAbove(.automatic, height: 220, spaceBelow: 100, spaceAbove: 50))
        #expect(D.resolvedPlacementIsAbove(.above, height: 0, spaceBelow: 900, spaceAbove: 0))
        #expect(!D.resolvedPlacementIsAbove(.below, height: 900, spaceBelow: 0, spaceAbove: 900))
    }

    @Test("Dropdown 크기: 칸 5개 = 220, 최대 개수 넘는 항목은 안 보여요, 폭은 내용에 맞춤")
    func dropdownSize() {
        let items = (0..<7).map { DropdownTestItem(id: $0) }
        let view = Dropdown(items, itemLabel: { "\($0.id)" }, onSelect: { _ in }) { item in
            Text("항목\(item.id)").dsFont(DSFont.bodyLarge)
        }
        let measured = size(view, width: 400)
        #expect(abs(measured.height - 220) < 0.5)
        #expect(measured.width < 200)
    }

    @Test("Dropdown Item 눌림: Default bg/default · Pressed bg/subtle-pressed")
    func dropdownItemColors() {
        #expect(DropdownItemStyle.background(pressed: false) == .clear) // 기본 줄 바탕 없음 (Figma Default 바탕 숨김)
        #expect(DropdownGlass.tint == DSColor.Background.subtle.opacity(0.5)) // 틀 subtle 50%
        #expect(DropdownItemStyle.background(pressed: true) == DSColor.Background.subtlePressed)
    }

    @Test("List Row/Shopping 높이 28, 칸 29 · 32 · 이름 229 · 8 · 64 = 362 (디자인 QA D4)")
    func shoppingRowSize() {
        for state in [ShoppingRowItem.State.default, .checked(strikeSeed: 1), .stored(strikeSeed: 2)] {
            let measured = size(ShoppingRow("당근", category: "냉장", state: state))
            #expect(abs(measured.height - 28) < 0.5)
        }
        #expect(ReceiptColumns.checkWidth + ReceiptColumns.checkToName == 61) // 이름 칸 시작 = 화면 x 81 (좌우 20 안쪽)
        #expect(ReceiptColumns.categoryWidth == 64)
        // 402 화면(좌우 20 안쪽 = 362)에서 이름 칸 229 (81 ~ 310)
        #expect(362 - ReceiptColumns.checkWidth - ReceiptColumns.checkToName - ReceiptColumns.nameToCategory
                - ReceiptColumns.categoryWidth == 229)
        #expect(ShoppingRowItem.storedLabelSpacing == 8) // `넣음` 앞 8 (D5)
        #expect(abs(size(ShoppingRow("", category: nil)).height - 28) < 0.5)
    }

    @Test("체크 점: 지름 9 동그라미, 줄 왼쪽 위에서 (10, 10) — 체크 칸 29 · 줄 28 가운데 (결정 cc241d4)")
    func checkDot() {
        typealias Row = ShoppingRow<ShoppingRowItem>
        #expect(Row.dotDiameter == 9)
        #expect(Row.dotOrigin == CGPoint(x: 10, y: 10))
        let center = CGPoint(x: Row.dotOrigin.x + Row.dotDiameter / 2, y: Row.dotOrigin.y + Row.dotDiameter / 2)
        #expect(center.x == ReceiptColumns.checkWidth / 2) // 14.5 = 대괄호 가운데
        #expect(abs(center.y - ReceiptColumns.rowHeight / 2) <= 0.5) // 14.5 (Figma 잉크 y 312~321, 줄 위 302)
        // 점을 그려도 줄 높이는 28 그대로
        #expect(abs(size(ShoppingRow("토마토", category: "냉장", state: .checked(strikeSeed: 1))).height - 28) < 0.5)
    }

    @Test("체크 칸 누르는 자리 44 × 44: 이름 칸 · 옆 줄 누르는 자리와 안 겹치고, 그림 · 크기는 그대로")
    func checkHitArea() {
        #expect(ReceiptColumns.checkHitSize == 44)
        let sideOutset = (ReceiptColumns.checkHitSize - ReceiptColumns.checkWidth) / 2 // 7.5
        let verticalOutset = (ReceiptColumns.checkHitSize - ReceiptColumns.rowHeight) / 2 // 8
        #expect(sideOutset == 7.5 && sideOutset < ReceiptColumns.checkToName) // 오른쪽 끝 36.5 < 이름 칸 시작 37
        #expect(verticalOutset == DSSpacing.s4 / 2) // 줄 사이 16의 반 — 위 · 아래 줄 자리와 맞닿기만
        // 누르는 자리를 붙여도 줄 크기는 그대로 (28 높이, 362 폭)
        for state in [ShoppingRowItem.State.default, .checked(strikeSeed: 1)] {
            let measured = size(ShoppingRow("당근", category: "냉장", state: state, onCheckTap: {}))
            #expect(abs(measured.height - 28) < 0.5)
            #expect(abs(measured.width - 362) < 0.5)
        }
    }

    @Test("List Header 높이 28 — 정렬 버튼(누르는 자리 44)을 넣어도")
    func listHeaderSize() {
        let header = ListHeader("ITEM", trailing: "CATEGORY") {
            IconButton(.sort, label: "정렬", style: .plain) {}
                .padding(-ListHeader<EmptyView>.accessoryOutset)
        }
        #expect(abs(size(header).height - 28) < 0.5)
    }

    @Test("List Header 체크 칸(선택): `[●]` · 누르는 자리 44를 붙여도 높이 28 · 폭 그대로, 기본은 없음")
    func listHeaderCheck() {
        let plain = ListHeader("ITEM", trailing: "CATEGORY")
        #expect(!plain.isChecked && plain.checkAction == nil) // 다른 화면은 그대로
        for checked in [false, true] {
            let header = ListHeader("ITEM", trailing: "CATEGORY", isChecked: checked,
                                    checkAction: .init(accessibilityLabel: "모두 샀어요") {}) {
                IconButton(.sort, label: "정렬", style: .plain) {}
                    .padding(-ListHeader<EmptyView>.accessoryOutset)
            }
            let measured = size(header)
            #expect(abs(measured.height - 28) < 0.5)
            #expect(abs(measured.width - 362) < 0.5)
        }
        // 누르는 자리 오른쪽 끝 36.5 < 제목 시작 37 → 제목 뒤 정렬 버튼(누르는 자리 왼쪽으로 8 넓힘)과도 안 겹쳐요
        #expect(ReceiptColumns.checkWidth + (ReceiptColumns.checkHitSize - ReceiptColumns.checkWidth) / 2
                < ReceiptColumns.checkWidth + ReceiptColumns.checkToName)
    }

    @Test("List Header 정렬 아이콘은 icon/primary, 다른 Plain 버튼은 icon/secondary 그대로")
    func listHeaderIconColor() {
        #expect(ListHeader<EmptyView>.accessoryIconColor == DSColor.Icon.primary)
        #expect(IconButtonStyle.foreground(.plain, isEnabled: true, override: DSColor.Icon.primary) == DSColor.Icon.primary)
        #expect(IconButtonStyle.foreground(.plain, isEnabled: true, override: nil) == DSColor.Icon.secondary)
        #expect(IconButtonStyle.foreground(.plain, isEnabled: false, override: DSColor.Icon.primary)
                == IconButtonStyle.subtleDisabledIcon)
    }

    @Test("영수증: 점선 2 · 4 · 1, 수량 줄 글자 · 높이 20, 안쪽 12 · 20 · 40, 구역 사이 16")
    func receipt() {
        #expect(ReceiptDivider.dash == [2, 4])
        #expect(ReceiptDivider.lineWidth == 1)
        #expect(abs(size(ReceiptDivider()).height) < 0.5) // 레이아웃 높이 0 (D3)
        #expect(QuantityLine.text(need: 7, buy: 4) == "** QTY : NEED 7 ITEM, BUY 4 ITEM.")
        #expect(abs(size(QuantityLine(need: 7, buy: 4, accessibilityLabel: "")).height - 20) < 0.5)
        #expect(ReceiptPaper<EmptyView>.insets == EdgeInsets(top: 12, leading: 20, bottom: 40, trailing: 20))
        #expect(ReceiptPaper<EmptyView>.sectionSpacing == 16)
        let paper = ReceiptPaper { ReceiptDivider(); ReceiptDivider() }
        #expect(abs(size(paper).height - (12 + 0 + 16 + 0 + 40)) < 0.5)
    }

    @Test("Button/Text Inverse: 바탕 bg/inverse · 눌림 bg/inverse-pressed · 글자 text/inverse, Flat · Full, 비활성 회색")
    func inverseButton() {
        typealias S = TextButtonStyle
        #expect(S.background(.inverse, pressed: false, isEnabled: true) == DSColor.Background.inverse)
        #expect(S.background(.inverse, pressed: true, isEnabled: true) == DSColor.Background.inversePressed)
        #expect(S.background(.inverse, pressed: false, isEnabled: false) == DSColor.Background.disabled)
        #expect(S.foreground(.inverse, isEnabled: true) == DSColor.Text.inverse)
        #expect(S.rim(.inverse, isEnabled: true) == nil)
        let style = S(.inverse, size: .medium)
        #expect(style.type == .flat && style.radius == .full)
        #expect(S.background(.info, pressed: true, isEnabled: true) == DSColor.Background.infoPressed)
    }

    @Test("수정테이프: 100×64 그림, 닿는 점은 테이프 끝(왼쪽 아래), 누르는 모양은 몸통")
    func correctionTape() throws {
        #expect(StationeryTool.size(.correctionTape) == CGSize(width: 100, height: 64))
        #expect(StationeryTool.contact(.correctionTape) == StationeryTool.correctionTapeContact)
        #expect(StationeryTool.contact(.pencil) == StationeryTool.pencilTip)
        let image = try #require(UIImage(named: "stationery_correction_tape", in: .module, with: nil))
        #expect(image.size == CGSize(width: 100, height: 64))
        let hit = StationeryTool.hitShape(.correctionTape)
        #expect(hit.contains(CGPoint(x: 70, y: 28)))
        #expect(!hit.contains(CGPoint(x: 2, y: 2)))
    }

    @Test("Date Field Tone: 식단표 border/info · text/info, 장보기 border/strong · text/primary")
    func dateFieldTone() {
        #expect(DateField.border(.info) == DSColor.Border.info)
        #expect(DateField.caption(.info) == DSColor.Text.info)
        #expect(DateField.border(.strong) == DSColor.Border.strong)
        #expect(DateField.caption(.strong) == DSColor.Text.primary)
    }

    @Test("공용 Check Box (Figma 1733:33246): 29 × 28, 점 지름 9 at (10, 10) — 줄 · 머리가 같은 값")
    func checkBox() {
        #expect(CheckBox.size == CGSize(width: 29, height: 28))
        #expect(CheckBox.dotDiameter == 9 && CheckBox.dotOrigin == CGPoint(x: 10, y: 10))
        #expect(ShoppingRow<EmptyView>.dotDiameter == CheckBox.dotDiameter)
        #expect(ShoppingRow<EmptyView>.dotOrigin == CheckBox.dotOrigin)
        for checked in [false, true] {
            let measured = size(CheckBox(isChecked: checked, action: .init {}), width: 100)
            #expect(abs(measured.width - 29) < 0.5 && abs(measured.height - 28) < 0.5) // 누르는 자리 44는 겹쳐 그려 크기에 안 들어가요
        }
        // 큰 글자에서도 `[  ]`가 줄지 않아요
        let host = UIHostingController(rootView: CheckBox().environment(\.dynamicTypeSize, .xLarge))
        #expect(abs(host.sizeThatFits(in: CGSize(width: 100, height: 100)).width - 29) < 0.5)
    }

    @Test("넣은 줄 Tag (Figma 1690:32716): Neutral · 아이콘 12 · 높이 24, 줄은 28 그대로, 긴 이름은 이름이 줄어요")
    func storedTag() {
        let tag = size(Tag("넣음", icon: DSIcon.checkCircle.image), width: 200)
        #expect(abs(tag.height - 24) < 0.5)
        #expect(abs(tag.width - 47) < 1.5) // Figma 47 (좌우 8 + 아이콘 12 + 2 + 글자 17)
        let long = ShoppingRow(String(repeating: "아주긴재료", count: 6), category: "양념", state: .stored(strikeSeed: 3))
        let measured = size(long)
        #expect(abs(measured.height - 28) < 0.5)
        #expect(abs(measured.width - 362) < 0.5)
    }
}

struct DropdownTestItem: Identifiable {
    let id: Int
}
