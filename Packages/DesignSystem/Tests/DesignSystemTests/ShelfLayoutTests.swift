import CoreGraphics
import Testing
@testable import DesignSystem

@Suite("Shelf layout")
struct ShelfLayoutTests {
    private func size(_ w: Double, _ h: Double) -> CGSize { ShelfCellSize(width: w, height: h).points }

    @Test("셀 크기 = 칸 수 × 24pt (우유 24×48, 버터 48×24, 대파 72×36)")
    func cellPoints() {
        #expect(size(1, 2) == CGSize(width: 24, height: 48))
        #expect(size(2, 1) == CGSize(width: 48, height: 24))
        #expect(size(3, 1.5) == CGSize(width: 72, height: 36))
    }

    @Test("폭 100에서 줄바꿈 · 바닥 정렬 · 간격 8")
    func wrapsAndBottomAligns() {
        // 우유 24×48, 버터 48×24 → 첫 줄 (24 + 8 + 48 = 80). 치즈 36×36은 80 + 8 + 36 = 124 > 100 → 둘째 줄.
        let result = ShelfLayout.arrange(sizes: [size(1, 2), size(2, 1), size(1.5, 1.5)], maxWidth: 100)
        #expect(result.frames == [
            CGRect(x: 0, y: 0, width: 24, height: 48),    // 줄 높이 48
            CGRect(x: 32, y: 24, width: 48, height: 24),  // 아랫변 48에 맞춤
            CGRect(x: 0, y: 56, width: 36, height: 36),   // 48 + 8
        ])
        #expect(result.isVisible == [true, true, true])
        #expect(result.size == CGSize(width: 80, height: 92))
    }

    @Test("정확히 폭에 맞으면 같은 줄에 둬요")
    func exactFitStaysOnRow() {
        // 48 + 8 + 48 = 104
        let result = ShelfLayout.arrange(sizes: [size(2, 1), size(2, 2)], maxWidth: 104)
        #expect(result.frames[0] == CGRect(x: 0, y: 24, width: 48, height: 24))
        #expect(result.frames[1] == CGRect(x: 56, y: 0, width: 48, height: 48))
    }

    @Test("폭보다 큰 셀은 혼자 한 줄을 써요")
    func oversizedCellGetsOwnRow() {
        let result = ShelfLayout.arrange(sizes: [size(1, 1), size(3, 1), size(1, 1)], maxWidth: 60)
        #expect(result.frames.map(\.origin) == [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 32), CGPoint(x: 0, y: 64)])
    }

    @Test("높이를 넘는 줄은 보이지 않아요")
    func overflowRowsHidden() {
        let result = ShelfLayout.arrange(sizes: [size(1, 2), size(2, 1), size(1.5, 1.5)],
                                         maxWidth: 100, maxHeight: 60)
        #expect(result.isVisible == [true, true, false])
        #expect(result.size.height == 48)
    }

    @Test("기울기는 재료마다 고정이고 ±8° 안이에요")
    func tiltIsStable() {
        let keys = ["milk", "unsalted_butter", "green_onion", "tofu", "egg", "water"]
        for key in keys {
            let angle = ShelfTilt.degrees(for: key)
            #expect(abs(angle) <= 8)
            #expect(angle == ShelfTilt.degrees(for: key))
        }
        #expect(Set(keys.map { ShelfTilt.degrees(for: $0) }).count > 1)
    }
}

@Suite("Shelf fixes")
struct ShelfFixTests {
    @Test("기울인 그림의 바깥 상자가 셀 안에 들어가요 (QA B7)")
    func tiltFitsCell() {
        for (w, h) in [(24.0, 48.0), (48.0, 24.0), (72.0, 36.0), (36.0, 72.0), (24.0, 24.0)] {
            for degrees in [-8.0, -3.0, 0.0, 5.0, 8.0] {
                let s = ShelfTilt.fitScale(width: w, height: h, degrees: degrees)
                let r = abs(degrees) * .pi / 180
                let bw = s * (w * cos(r) + h * sin(r))
                let bh = s * (w * sin(r) + h * cos(r))
                #expect(bw <= w + 0.001 && bh <= h + 0.001)
                #expect(s <= 1 && s > 0.7)
            }
        }
    }

    @Test("카드 이름은 낱말 단위로 나눠요 (QA B5)")
    func cardNameLines() {
        #expect(IngredientSelectCard.lines(for: "리코타치즈") == ["리코타치즈"])
        #expect(IngredientSelectCard.lines(for: "토마토파스타 소스") == ["토마토파스타", "소스"])
        #expect(IngredientSelectCard.lines(for: "a b c") == ["a", "b c"])
    }
}

@Suite("Shelf capacity (QA B2-2)")
struct ShelfCapacityTests {
    private func size(_ w: Double, _ h: Double) -> CGSize { ShelfCellSize(width: w, height: h).points }

    @Test("6개 중 높이 100pt에 4개만 들어가면 최근 4개만 놓아요")
    func showsMostRecentThatFit() {
        // 폭 60: 24×36 두 개씩 한 줄. 두 줄 = 36 + 8 + 36 = 80, 세 줄 = 124 > 100.
        let sizes = Array(repeating: size(1, 1.5), count: 6)
        #expect(ShelfLayout.fittingCount(sizes: sizes, maxWidth: 60, maxHeight: 100) == 4)
        let result = ShelfLayout.arrange(sizes: sizes, maxWidth: 60, maxHeight: 100)
        #expect(result.isVisible == [true, true, true, true, false, false])
        #expect(result.size.height == 80)
    }

    @Test("QA 재현: 우유가 있는 유제품 6개, 선반 223×100 → 앞 5개, 피자치즈(48×48)만 빠져요")
    func dairyRepro() {
        // 최근 순: 우유, 계란, 슬라이스치즈, 요거트, 크림치즈, 피자치즈
        let sizes = [size(1, 2), size(2, 1), size(1.5, 1.5), size(1.5, 1), size(2, 1), size(2, 2)]
        #expect(ShelfLayout.fittingCount(sizes: sizes, maxWidth: 223, maxHeight: 100) == 5)
        let result = ShelfLayout.arrange(sizes: sizes, maxWidth: 223, maxHeight: 100)
        // 크림치즈는 둘째 줄 혼자, 바닥 정렬로 y = 48 + 8
        #expect(result.frames[4] == CGRect(x: 0, y: 56, width: 48, height: 24))
        for (frame, visible) in zip(result.frames, result.isVisible) where visible {
            #expect(frame.maxY <= 100 && frame.maxX <= 223)
        }
        // 높이가 넉넉하면 6개 다
        #expect(ShelfLayout.fittingCount(sizes: sizes, maxWidth: 223, maxHeight: 104) == 6)
    }

    @Test("높이 제한이 없으면 전부, 첫 그림도 안 들어가면 0개")
    func edges() {
        let sizes = [size(1, 2), size(2, 1)]
        #expect(ShelfLayout.fittingCount(sizes: sizes, maxWidth: 100, maxHeight: .infinity) == 2)
        #expect(ShelfLayout.fittingCount(sizes: sizes, maxWidth: 100, maxHeight: 40) == 0)
    }
}
