import Testing
@testable import Fridge

/// ⌫ 길게 누르기로 윗줄까지 이어 지우려고 칸 맨 앞에 숨겨 두는 글자 (사용자 결정 2026-12-13).
@Suite("식단표 입력 칸 맨 앞 숨은 글자")
struct MealLineSentinelTests {
    typealias S = MealLineSentinel

    @Test("칸 글자 ↔ 진짜 글자")
    func shownAndLogical() {
        #expect(S.shown("카레") == "\u{200B}카레")
        #expect(S.logical(S.shown("카레")) == "카레")
        #expect(S.logical(S.shown("")) == "")
        #expect(S.shown("").utf16.count == 1)   // 빈 줄도 키보드가 볼 글자가 하나 있어요
    }

    @Test("모양이 깨지면 다시 맞춰요")
    func repair() {
        #expect(!S.needsRepair(S.shown("")))
        #expect(!S.needsRepair(S.shown("김치")))
        #expect(S.needsRepair(""))                       // 모두 지움
        #expect(S.needsRepair("김치"))                   // 모두 골라 바꿈
        #expect(S.needsRepair("a\u{200B}김치"))          // 맨 앞보다 앞에 씀
        #expect(S.needsRepair("\u{200B}\u{200B}김치"))   // 두 개
    }

    @Test("커서 자리: 칸 UTF-16 ↔ 진짜 글자 수")
    func offsets() {
        let shown = S.shown("김치찌개")
        #expect(S.floorUTF16(shown) == 1)
        #expect(S.floorUTF16("김치") == 0)
        #expect(S.characterOffset(utf16: 0, in: shown) == 0)   // 숨은 글자 앞
        #expect(S.characterOffset(utf16: 1, in: shown) == 0)   // 숨은 글자 뒤 = 맨 앞
        #expect(S.characterOffset(utf16: 3, in: shown) == 2)
        #expect(S.characterOffset(utf16: 99, in: shown) == 4)
        #expect(S.utf16Offset(character: 0, in: shown) == 1)
        #expect(S.utf16Offset(character: 2, in: shown) == 3)
        #expect(S.utf16Offset(character: 99, in: shown) == 5)
        // 이모지(UTF-16 둘)도 글자 하나로 세요.
        let emoji = S.shown("🍛카레")
        #expect(S.utf16Offset(character: 1, in: emoji) == 3)
        #expect(S.characterOffset(utf16: 3, in: emoji) == 1)
    }
}
