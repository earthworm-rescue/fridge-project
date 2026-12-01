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
