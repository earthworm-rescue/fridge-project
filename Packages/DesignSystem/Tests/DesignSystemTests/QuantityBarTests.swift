import CoreGraphics
import Testing
@testable import DesignSystem

@Suite("Quantity bar")
struct QuantityBarTests {
    @Test("값 → 단계: 0–33 조금 · 34–66 보통 · 67–100 넉넉 (경계 33/34 · 66/67)", arguments: [
        (0, QuantityLevel.low), (33, .low), (34, .normal), (66, .normal), (67, .plenty), (100, .plenty),
        (-1, .low), (101, .plenty),
    ])
    func levelBoundaries(percent: Int, level: QuantityLevel) {
        #expect(QuantityLevel(percent: percent) == level)
    }

    @Test("단계 글자")
    func labels() {
        #expect(QuantityLevel.allCases.map(\.label) == ["조금", "보통", "넉넉"])
    }

    @Test("손가락 위치 → 값은 끊김 없이 0–100 (단계로 맞추지 않아요)")
    func dragPercent() {
        #expect(QuantityBar.percent(atX: 0, width: 322) == 0)
        #expect(QuantityBar.percent(atX: 322, width: 322) == 100)
        #expect(QuantityBar.percent(atX: 161, width: 322) == 50)
        #expect(QuantityBar.percent(atX: 132, width: 322) == 41) // 단계 위치(53%)로 튀지 않아요
        #expect(QuantityBar.percent(atX: -40, width: 322) == 0)
        #expect(QuantityBar.percent(atX: 400, width: 322) == 100)
    }

    @Test("채움 폭 = 값 ÷ 100 × 막대 폭, 0에서도 손잡이가 보이게 최소 32pt")
    func fillWidth() {
        #expect(QuantityBar.fillWidth(percent: 100, width: 322) == 322)
        #expect(QuantityBar.fillWidth(percent: 50, width: 322) == 161)
        #expect(QuantityBar.fillWidth(percent: 0, width: 322) == 32)
        #expect(QuantityBar.fillWidth(percent: 5, width: 322) == 32)
    }

    @Test("47에서 손을 떼면 47 그대로 — 단계 가운데나 25/53/82로 맞추지 않아요, 막대도 47% 자리, 단계는 보통")
    func releaseAt47StaysAt47() {
        let width: CGFloat = 322
        let x = width * 0.47
        let released = QuantityBar.percent(atX: x, width: width)
        #expect(released == 47)
        #expect(abs(QuantityBar.fillWidth(percent: released, width: width) - x) < 0.0001)
        #expect(QuantityLevel(percent: released) == .normal)
        #expect(QuantityLevel(percent: released).label == "보통")
        // 옛 단계 위치(보통 53%)로 튀지 않아요
        #expect(QuantityBar.fillWidth(percent: released, width: width) != width * 0.53)
    }

    @Test("VoiceOver 조절: 한 번에 ±10, 0과 100에서 멈춰요")
    func accessibilityAdjust() {
        #expect(QuantityBar.adjusted(50, increment: true) == 60)
        #expect(QuantityBar.adjusted(50, increment: false) == 40)
        #expect(QuantityBar.adjusted(95, increment: true) == 100)
        #expect(QuantityBar.adjusted(100, increment: true) == 100)
        #expect(QuantityBar.adjusted(4, increment: false) == 0)
        #expect(QuantityBar.adjusted(0, increment: false) == 0)
    }
}

@Suite("Status tag")
struct StatusTagTests {
    @Test("양 단계 → 태그 색: 넉넉 success · 보통 warning · 조금 danger, 글자는 조금 / 보통 / 넉넉")
    func levelTone() {
        #expect(StatusTag.tone(for: .plenty) == .success)
        #expect(StatusTag.tone(for: .normal) == .warning)
        #expect(StatusTag.tone(for: .low) == .danger)
        #expect(StatusTag.tone(for: QuantityLevel(percent: 33)) == .danger)
        #expect(StatusTag.tone(for: QuantityLevel(percent: 34)) == .warning)
        #expect(StatusTag.tone(for: QuantityLevel(percent: 66)) == .warning)
        #expect(StatusTag.tone(for: QuantityLevel(percent: 67)) == .success)
    }
}
