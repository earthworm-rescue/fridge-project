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

    // 막대 322pt (Figma). 손잡이 자리 32 → 값 0–100이 32…322 (290pt)에 고르게.
    static let width: CGFloat = 322

    @Test("손가락 x → 값: 끊김 없이 0–100, 32pt 손잡이 자리 안은 0 (단계로 맞추지 않아요)")
    func dragPercent() {
        let w = Self.width
        #expect(QuantityBar.percent(atX: 32, width: w) == 0)
        #expect(QuantityBar.percent(atX: 16, width: w) == 0)
        #expect(QuantityBar.percent(atX: -40, width: w) == 0)
        #expect(QuantityBar.percent(atX: 322, width: w) == 100)
        #expect(QuantityBar.percent(atX: 400, width: w) == 100)
        #expect(QuantityBar.percent(atX: 32 + 145, width: w) == 50)
        #expect(QuantityBar.percent(atX: 32 + 290 * 0.41, width: w) == 41) // 단계 위치(53%)로 튀지 않아요
    }

    @Test("채움 끝 = 손가락 x — 낮은 값(0 · 1 · 5 · 10 · 19 · 20 · 33)에서도 1pt 단위로 따라가요 (QA B1)",
          arguments: [0, 1, 5, 10, 19, 20, 33, 47, 66, 67, 100])
    func fillTracksFingerEverywhere(percent: Int) {
        let w = Self.width
        let fill = QuantityBar.fillWidth(percent: percent, width: w)
        // 그 채움 끝에 손가락을 두면 같은 값 (왕복이 맞음)
        #expect(QuantityBar.percent(atX: fill, width: w) == percent)
        // 값이 1 바뀌면 채움도 바뀌어요 — 0–10에서 32pt에 멈추지 않아요
        if percent < 100 {
            #expect(QuantityBar.fillWidth(percent: percent + 1, width: w) > fill)
        }
    }

    @Test("채움 폭: 0 → 32(손잡이만, 여백 4 + 24 + 4), 100 → 막대 끝, 50 → 가운데")
    func fillWidth() {
        let w = Self.width
        #expect(QuantityBar.fillWidth(percent: 0, width: w) == 32)
        #expect(QuantityBar.fillWidth(percent: 100, width: w) == 322)
        #expect(QuantityBar.fillWidth(percent: 50, width: w) == 177)
        #expect(QuantityBar.fillWidth(percent: -10, width: w) == 32)
        #expect(QuantityBar.fillWidth(percent: 140, width: w) == 322)
        #expect(QuantityBar.knobArea == DSSpacing.s1 + DSSize.s6 + DSSpacing.s1)
    }

    @Test("47에서 손을 떼면 47 그대로 — 단계 가운데나 25/53/82로 맞추지 않아요, 막대도 그 자리, 단계는 보통")
    func releaseAt47StaysAt47() {
        let w = Self.width
        let x = 32 + 290 * 0.47
        let released = QuantityBar.percent(atX: x, width: w)
        #expect(released == 47)
        #expect(abs(QuantityBar.fillWidth(percent: released, width: w) - x) < 0.0001) // 다시 그려도 손 뗀 자리
        #expect(QuantityLevel(percent: released) == .normal)
        #expect(QuantityLevel(percent: released).label == "보통")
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
