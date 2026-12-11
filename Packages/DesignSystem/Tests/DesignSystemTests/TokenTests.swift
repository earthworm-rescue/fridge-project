import SwiftUI
import Testing
@testable import DesignSystem

@Suite("Tokens")
struct TokenTests {
    @Test("간격은 4단위만 써요 (0_5 = 2 제외)")
    func spacingUsesFourPointSteps() {
        let values = [DSSpacing.s1, DSSpacing.s2, DSSpacing.s3, DSSpacing.s4, DSSpacing.s5,
                      DSSpacing.s6, DSSpacing.s8, DSSpacing.s10, DSSpacing.s12]
        for value in values {
            #expect(value.truncatingRemainder(dividingBy: 4) == 0)
        }
    }

    @Test("선반 칸은 24pt 단위의 1 · 1.5 · 2 · 3배")
    func shelfUnitsFollowGrid() {
        #expect(DSSize.Shelf.unit1 == 24)
        #expect(DSSize.Shelf.unit1_5 == 36)
        #expect(DSSize.Shelf.unit2 == 48)
        #expect(DSSize.Shelf.unit3 == 72)
    }
}

@Suite("Shadow tokens")
struct ShadowTokenTests {
    @Test("Figma 효과 스타일: SwiftUI radius = blur ÷ 2")
    func shadowsFollowFigma() {
        #expect(DSShadow.float.radius == 8 && DSShadow.float.x == 0 && DSShadow.float.y == 0)
        #expect(DSShadow.toast.radius == 7 && DSShadow.toast.y == 8)
        #expect(DSShadow.bar.radius == 20 && DSShadow.bar.y == 8)
        #expect(DSShadow.float.color == DSColor.Shadow.ambient)
        #expect(DSShadow.toast.color == DSColor.Shadow.ambient)
    }

    @Test("새 색 변수: shadow/ambient 검정 8%, bg/dim 검정 50%")
    func newColorVariables() {
        #expect(DSColor.Shadow.ambient == Color(hex: 0x000000, opacity: 0.08))
        #expect(DSColor.Background.dim == Color(hex: 0x000000, opacity: 0.5))
        #expect(DSShadow.bar.color == Color(hex: 0x000000, opacity: 0.12))
    }

    @Test("투명 검정 primitive: black-12 → shadow/bar, black-50 → bg/dim-sheet (시트 뒤 50%, 2026-12-11)")
    func blackAlphaPrimitives() {
        #expect(DSColor.Primitive.black12 == Color(hex: 0x000000, opacity: 0.12))
        #expect(DSColor.Primitive.black20 == Color(hex: 0x000000, opacity: 0.2))
        #expect(DSColor.Shadow.bar == DSColor.Primitive.black12)
        #expect(DSColor.Primitive.black50 == Color(hex: 0x000000, opacity: 0.5))
        #expect(DSColor.Background.dimSheet == DSColor.Primitive.black50)
        // 시트 뒤와 확인 창 뒤 어둡게는 같은 값이에요.
        #expect(DSColor.Background.dimSheet == DSColor.Background.dim)
        #expect(DSShadow.bar.color == DSColor.Shadow.bar)
    }

    @Test("Notebook Column 간격 44 = DSSize.s11")
    func size11Exists() {
        #expect(DSSize.s11 == 44)
    }
}
