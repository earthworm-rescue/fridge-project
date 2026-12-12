import CoreGraphics
import SwiftUI
import Testing
@testable import DesignSystem

/// 디자인 시스템 점검(2026-12-07) 묶음 A — 컴포넌트 값이 Figma와 같은지.
@Suite("Component specs")
struct ComponentSpecTests {
    // MARK: Progress Counter `814:1158` — Progress Ring

    @Test("Progress Ring: 지름 40 · 두께 2, 채움 = 완료 ÷ 전체 (전체 0이면 0)")
    func progressRing() {
        #expect(ProgressCounter.ringDiameter == 40)
        #expect(ProgressCounter.ringWidth == 2)
        #expect(ProgressCounter.fraction(done: 0, total: 7) == 0)
        #expect(ProgressCounter.fraction(done: 3, total: 6) == 0.5)
        #expect(ProgressCounter.fraction(done: 7, total: 7) == 1)
        #expect(ProgressCounter.fraction(done: 0, total: 0) == 0)
    }

    @Test("Toast 보여 주는 시간: 글자만 3초 · 버튼 6초 · VoiceOver 버튼 10초")
    func toastDuration() {
        #expect(Toast.displayDuration(hasAction: false, voiceOver: false) == .seconds(3))
        #expect(Toast.displayDuration(hasAction: false, voiceOver: true) == .seconds(3))
        #expect(Toast.displayDuration(hasAction: true, voiceOver: false) == .seconds(6))
        #expect(Toast.displayDuration(hasAction: true, voiceOver: true) == .seconds(10))
    }

    // MARK: Button/Text `1045:1590`

    @Test("Button/Text 크기: Large 44 · Medium 40 · Small 28, 모서리 12 · 12 · 8")
    func textButtonSizes() {
        typealias Size = TextButtonStyle.Size
        #expect(Size.large.height == 44)
        #expect(Size.medium.height == 40)
        #expect(Size.small.height == 28)
        #expect(Size.large.cornerRadius == 12)
        #expect(Size.medium.cornerRadius == 12)
        #expect(Size.small.cornerRadius == 8)
        #expect(Size.large.horizontalPadding == 16 && Size.large.verticalPadding == 8)
        #expect(Size.medium.horizontalPadding == 16 && Size.medium.verticalPadding == 8)
        #expect(Size.small.horizontalPadding == 8 && Size.small.verticalPadding == 4)
        #expect(Size.large.rimHeight == 4 && Size.medium.rimHeight == 4 && Size.small.rimHeight == 2)
        #expect(Size.large.textStyle == DSFont.bodyLarge)
        #expect(Size.medium.textStyle == DSFont.body)
        #expect(Size.small.textStyle == DSFont.label)
    }

    @Test("Button/Text 내용(줄 높이 + 위아래 여백)이 높이 안에 들어가요 — Medium은 36 → 고정 높이 40")
    func textButtonContentFitsHeight() {
        for size in TextButtonStyle.Size.allCases {
            #expect(size.textStyle.lineHeight + size.verticalPadding * 2 <= size.height)
        }
        #expect(DSFont.body.lineHeight + TextButtonStyle.Size.medium.verticalPadding * 2 == 36)
    }

    @Test("Button/Text 색: Plain 글자 text/primary, 비활성 글자 text/on-disabled, 비활성 테 shadow/neutral")
    func textButtonColors() {
        typealias S = TextButtonStyle
        #expect(S.foreground(.plain, isEnabled: true) == DSColor.Text.primary)
        #expect(S.foreground(.filled, isEnabled: true) == DSColor.Text.primary)
        #expect(S.foreground(.tinted, isEnabled: true) == DSColor.Text.onTinted)
        for kind in S.Kind.allCases {
            #expect(S.foreground(kind, isEnabled: false) == DSColor.Text.onDisabled)
        }
        #expect(S.background(.plain, pressed: false, isEnabled: true) == nil)
        #expect(S.background(.plain, pressed: true, isEnabled: true) == DSColor.Background.subtlePressed)
        #expect(S.background(.filled, pressed: false, isEnabled: true) == DSColor.Background.filled)
        #expect(S.background(.filled, pressed: true, isEnabled: true) == DSColor.Background.filledPressed)
        #expect(S.background(.tinted, pressed: true, isEnabled: true) == DSColor.Background.tintedPressed)
        #expect(S.background(.tinted, pressed: false, isEnabled: false) == DSColor.Background.disabled)
        #expect(S.rim(.plain, isEnabled: true) == nil)
        #expect(S.rim(.tinted, isEnabled: true) == DSColor.Shadow.tinted)
        #expect(S.rim(.filled, isEnabled: true) == DSColor.Shadow.filled)
        #expect(S.rim(.tinted, isEnabled: false) == DSColor.Shadow.neutral)
        #expect(S.rim(.filled, isEnabled: false) == DSColor.Shadow.neutral)
    }

    @Test("Button/Text 속성 기본값 = Figma에 있는 조합: Tinted·Filled Extrude · Plain Flat · Radius Basic(12 · 12 · 8) (지금 화면 그대로)")
    func textButtonTypeRadiusDefaults() {
        typealias S = TextButtonStyle
        for size in S.Size.allCases {
            for kind in [S.Kind.tinted, .filled] {
                let style = S(kind, size: size)
                #expect(style.type == .extrude)
                #expect(style.radius == .basic)
            }
            let plain = S(.plain, size: size)
            #expect(plain.type == .flat)
            #expect(plain.radius == .basic)
            #expect(S.Radius.basic.value(for: size) == size.cornerRadius)
            #expect(S.Radius.full.value(for: size) == DSRadius.full)
        }
        #expect(S.Radius.basic.value(for: .large) == 12 && S.Radius.basic.value(for: .small) == 8)
        // 테는 Extrude에만 — 같은 Tinted라도 Flat이면 없어요.
        #expect(S.rim(.tinted, type: .flat, isEnabled: true) == nil)
        #expect(S.rim(.tinted, type: .extrude, isEnabled: true) == DSColor.Shadow.tinted)
    }

    @Test("Button/Text Info: Flat · Full · Medium 40 · 바탕 bg/info · 글자 text/on-info(cyan/800) · 꺼짐 bg/disabled + text/on-disabled · 눌림 임시 bg/info-strong")
    func textButtonInfo() {
        typealias S = TextButtonStyle
        let info = S(.info, size: .medium)
        #expect(info.type == .flat)
        #expect(info.radius == .full)
        #expect(!info.fillsWidth)
        #expect(S.Size.medium.height == 40)
        #expect(S.Size.medium.horizontalPadding == 16 && S.Size.medium.verticalPadding == 8)
        #expect(S.foreground(.info, isEnabled: true) == DSColor.Text.onInfo)
        #expect(DSColor.Text.onInfo == DSColor.Primitive.cyan800)
        #expect(S.background(.info, pressed: false, isEnabled: true) == DSColor.Background.info)
        #expect(DSColor.Background.info == DSColor.Primitive.cyan300)
        #expect(S.background(.info, pressed: true, isEnabled: true) == DSColor.Background.infoStrong)
        #expect(S.background(.info, pressed: false, isEnabled: false) == DSColor.Background.disabled)
        #expect(S.foreground(.info, isEnabled: false) == DSColor.Text.onDisabled)
        #expect(S.rim(.info, isEnabled: true) == nil)
        #expect(S.rim(.info, type: .extrude, isEnabled: true) == nil)
    }

    @Test("Button/Text 폭: Large는 꽉 채움, Medium·Small은 내용 폭 (기본값)")
    func textButtonWidthDefaults() {
        #expect(TextButtonStyle(.tinted).fillsWidth)
        #expect(!TextButtonStyle(.filled, size: .medium).fillsWidth)
        #expect(!TextButtonStyle(.tinted, size: .small).fillsWidth)
        #expect(TextButtonStyle(.plain, size: .small, fillsWidth: true).fillsWidth)
    }

    // MARK: Button/Icon `1032:1331`

    @Test("Button/Icon: 원 28 · 아이콘 자리 20 · 터치 44, 눌림 바탕 bg/subtle-pressed")
    func iconButton() {
        #expect(IconButton.diameter == 28)
        #expect(IconButton.iconSize == 20)
        #expect(IconButtonStyle.background(.subtle, pressed: false) == DSColor.Background.subtle)
        #expect(IconButtonStyle.background(.plain, pressed: false) == .clear)
        #expect(IconButtonStyle.background(.subtle, pressed: true) == DSColor.Background.subtlePressed)
        #expect(IconButtonStyle.background(.plain, pressed: true) == DSColor.Background.subtlePressed)
    }

    @Test("Button/Icon Muted (1629:23463): 원 40 · 아이콘 24 · bg/muted #EAEAEA · icon/secondary #7D7D7D · 눌림 gray/300 · 비활성 bg/disabled")
    func iconButtonMuted() {
        #expect(IconButton.diameter(.muted) == 40)
        #expect(IconButton.iconSize(.muted) == 24)
        #expect(IconButtonStyle.background(.muted, pressed: false) == DSColor.Background.muted)
        #expect(DSColor.Background.muted == DSColor.Primitive.gray200)
        #expect(IconButtonStyle.foreground(.muted) == DSColor.Icon.secondary)
        #expect(DSColor.Icon.secondary == DSColor.Primitive.gray600)
        #expect(IconButtonStyle.background(.muted, pressed: true) == DSColor.Primitive.gray300)
        #expect(IconButtonStyle.background(.muted, pressed: true) != DSColor.Background.muted)
        #expect(IconButtonStyle.background(.muted, pressed: false, isEnabled: false) == DSColor.Background.disabled)
        #expect(IconButtonStyle.foreground(.muted, isEnabled: false) == DSColor.Icon.onDisabled)
        // 누르는 영역은 Accent와 같이 사방 2씩 넓혀 44
        #expect(IconButton.diameter(.muted) + IconButtonStyle.accentHitOutset * 2 == 44)
    }

    @Test("Button/Icon 비활성 아이콘: Subtle · Plain primitive/gray/300 (투명도 없음) · Accent · Tinted · Muted icon/on-disabled")
    func iconButtonDisabledIcon() {
        #expect(DSColor.Icon.onDisabled == DSColor.Primitive.gray500)
        #expect(DSColor.Icon.onDisabled == DSColor.Text.onDisabled)
        #expect(IconButtonStyle.subtleDisabledIcon == DSColor.Primitive.gray300)
        #expect(IconButtonStyle.foreground(.subtle, isEnabled: false) == DSColor.Primitive.gray300)
        #expect(IconButtonStyle.foreground(.plain, isEnabled: false) == DSColor.Primitive.gray300)
        for style in [IconButton.Style.accent, .tinted, .muted] {
            #expect(IconButtonStyle.foreground(style, isEnabled: false) == DSColor.Icon.onDisabled)
        }
    }

    @Test("Button/Icon Tinted: 원 44 · 아이콘 20 · 테 4, 색은 Button/Text Tinted와 같은 토큰 (모든 상태)")
    func iconButtonTinted() {
        #expect(IconButton.diameter(.tinted) == 44)
        #expect(IconButton.iconSize(.tinted) == 20)
        #expect(IconButton.tintedRimHeight == 4)
        typealias T = TextButtonStyle
        for pressed in [false, true] {
            for enabled in [false, true] {
                #expect(IconButtonStyle.background(.tinted, pressed: pressed, isEnabled: enabled)
                        == T.background(.tinted, pressed: pressed, isEnabled: enabled))
            }
        }
        for enabled in [false, true] {
            #expect(IconButtonStyle.foreground(.tinted, isEnabled: enabled) == T.foreground(.tinted, isEnabled: enabled))
            #expect(IconButtonStyle.rim(isEnabled: enabled) == T.rim(.tinted, isEnabled: enabled))
        }
        // Subtle · Accent는 그대로
        #expect(IconButton.diameter(.subtle) == 28)
        #expect(IconButton.diameter(.accent) == 40)
        #expect(IconButtonStyle.foreground(.subtle) == DSColor.Icon.secondary)
        #expect(IconButtonStyle.foreground(.accent) == DSColor.Icon.inverse)
    }

    // MARK: Dialog `1065:1928`

    @Test("Dialog 폭 320 (Figma 고정 폭)")
    func dialogWidth() {
        #expect(Dialog.width == 320)
    }

    // MARK: Button/Link `1063:1847`

    @Test("Button/Link 눌림은 바탕만 bg/subtle-pressed")
    func linkButtonPressed() {
        #expect(CompartmentBadge.background(pressed: false) == DSColor.Background.default)
        #expect(CompartmentBadge.background(pressed: true) == DSColor.Background.subtlePressed)
    }

    @Test("빈 칸 뱃지는 점 · 개수 없이 이름만 (Figma Show count 끔 `1456:32166`), 재료가 있으면 개수")
    func emptyCompartmentHidesCount() {
        #expect(CompartmentCard<EmptyView>.showsCount(0) == false)
        #expect(CompartmentCard<EmptyView>.showsCount(1))
        #expect(CompartmentBadge(title: "음료", count: 0, showsCount: false).showsCount == false)
        #expect(CompartmentBadge(title: "음료", count: 3).showsCount)
    }

    // MARK: Category Card — 실온 · 양념 판 (`648:7817` · `648:12471`)

    @Test("실온 · 양념 칸 아래 판은 8pt")
    func plankThickness() {
        #expect(CompartmentCard<EmptyView>.plankThickness == 8)
    }

    // MARK: Selected Item · Sheet

    @Test("선택 꺾쇠: 선반은 한 변 8 · 4pt 바깥(기본), 칸 상세 그림 칸은 12 · 안쪽")
    func selectionCorners() {
        let shelf = SelectionCorners()
        #expect(shelf.armLength == 8 && shelf.placement == .outside)
        #expect(SelectionCorners.padding(for: .outside) == -4)
        let tile = SelectionCorners(armLength: DSSize.s3, placement: .inside)
        #expect(tile.armLength == 12)
        #expect(SelectionCorners.padding(for: .inside) == 0.5)
    }

    @Test("Sheet Header: 뒤로 버튼은 터치 영역을 8pt씩 당겨 그리는 원(28) 기준으로 놓여요")
    func sheetHeaderBackOffset() {
        #expect(SheetHeader<EmptyView>.touchOutset == 8)
    }

    // MARK: Selectable Card · Ingredient Item 그림 자리

    @Test("카드 그림은 52×52 자리 안 가로 · 세로 가운데 (Figma Selectable Card, 2026-12-11)")
    func cardArtCentered() {
        // 우유 1×2 (세로로 긴 그림) → 26×52, 가로 가운데
        #expect(IngredientIllustration.cardArtFrame(for: .init(width: 1, height: 2)) == CGRect(x: 13, y: 0, width: 26, height: 52))
        // 대파 3×1.5 (가로로 긴 그림) → 52×26, 세로 가운데 (예전엔 바닥 y 26이라 적혀 있었어요)
        #expect(IngredientIllustration.cardArtFrame(for: .init(width: 3, height: 1.5)) == CGRect(x: 0, y: 13, width: 52, height: 26))
        // 가염버터 2×1 — Figma 예시 버터 y 13
        #expect(IngredientIllustration.cardArtFrame(for: .init(width: 2, height: 1)).minY == 13)
        // 정사각 → 자리 꽉
        #expect(IngredientIllustration.cardArtFrame(for: .init(width: 1, height: 1)) == CGRect(x: 0, y: 0, width: 52, height: 52))
        #expect(IngredientItem<EmptyView>.illustrationSide == IngredientIllustration.cardSide)
    }
}
