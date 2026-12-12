import SwiftUI

/// `Progress Counter` (Figma `814:1158`) — 완료 수 / 전체 수.
/// `Style=Filled` `814:1150` (식단표): 74×40 알약 트랙 `bg/info-strong`, 왼쪽 원(36, 안쪽 2) `bg/info`,
/// 왼쪽 원 가운데(x 20)에 완료 수 · 오른쪽(x 54)에 전체 수, 글자 `Mono/Label` `text/inverse`.
/// 왼쪽 원 둘레에 진행률 링(`Progress Ring`): 완료 수 ÷ 전체 수만큼, 12시에서 시계 방향으로 채워요 (사용자 실기기 결정 2026-12-11).
/// 링 값은 Figma `Ring` · `Count Only` 변형의 `Progress Ring`(`814:1156` · `1573:22725`)과 같아요 — 지름 40(트랙 왼쪽 끝에 붙음),
/// 두께 2(손잡이 36 바깥 ~ 트랙 끝 2pt 자리), 끝 둥글게, 색 `primitive/cyan/500`. Figma `Filled`(`814:1150`)엔 아직 링이 없어요(디자인에 알림).
/// 값이 바뀔 때 움직임은 바꾸는 쪽 애니메이션을 따라요 (Figma 모션 없음).
/// `Style=Count Only` (`1573:22726`, 식단표 요리 고르기): 트랙 없이 원 하나 40 — 손잡이(36, 안쪽 2) `bg/info`, 가운데에 수 하나.
/// 전체 수는 숨겨요. 링은 Filled와 같은 **진행률 링**이에요 (사용자 결정 2026-12-11 "메인과 같은 진행 링"):
/// 바깥에서 받은 `fraction`(식단표에선 이번 주 다 만든 ÷ 적은)만큼 12시에서 시계 방향, 0이면 숨김.
/// 가운데 숫자는 링과 따로 "이 화면에서 넣은 수"예요. `Ring`(장보기)은 장보기 탭에서.
public struct ProgressCounter: View {
    public enum Style: CaseIterable, Sendable { case filled, countOnly }

    /// Figma 트랙 74×40.
    public static let size = CGSize(width: 74, height: DSSize.s10)

    let done: Int
    let total: Int
    let style: Style
    /// 링이 채워지는 비율 0–1.
    let ringFraction: Double

    public init(done: Int, total: Int, style: Style = .filled) {
        self.done = done
        self.total = total
        self.style = style
        self.ringFraction = Self.fraction(done: done, total: total)
    }

    /// `Count Only` — 가운데엔 수 하나(`count`), 링은 `fraction`(0–1, 밖은 잘라요)만큼.
    /// 요리 고르기: `count` = 이 화면에서 넣은 수, `fraction` = 이번 주 다 만든 ÷ 적은 (메인 Filled 링과 같은 값).
    public init(count: Int, fraction: Double) {
        self.done = count
        self.total = 0
        self.style = .countOnly
        self.ringFraction = fraction.isFinite ? min(max(fraction, 0), 1) : 0
    }

    /// 스타일마다 차지하는 크기 — Filled 74×40, Count Only 40×40.
    public static func size(_ style: Style) -> CGSize {
        switch style {
        case .filled: size
        case .countOnly: CGSize(width: DSSize.s10, height: DSSize.s10)
        }
    }

    public var body: some View {
        switch style {
        case .filled: filledBody
        case .countOnly: countOnlyBody
        }
    }

    private var countOnlyBody: some View {
        ZStack {
            Circle()
                .fill(DSColor.Background.info)
                .frame(width: DSSize.s9, height: DSSize.s9)
            ProgressRing(fraction: ringFraction)
                .frame(width: Self.ringDiameter, height: Self.ringDiameter)
            number(done)
        }
        .frame(width: DSSize.s10, height: DSSize.s10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(done)개")
    }

    private var filledBody: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(DSColor.Background.infoStrong)
            Circle()
                .fill(DSColor.Background.info)
                .frame(width: DSSize.s9, height: DSSize.s9)
                .padding(DSSpacing.s0_5)
            ProgressRing(fraction: ringFraction)
                .frame(width: Self.ringDiameter, height: Self.ringDiameter)
            number(done).position(x: DSSize.s5, y: Self.size.height / 2)
            number(total).position(x: 54, y: Self.size.height / 2)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(total)개 중 \(done)개 완료")
    }

    /// 링 지름 40 · 두께 2 (Figma `Progress Ring`).
    public static let ringDiameter: CGFloat = DSSize.s10
    public static let ringWidth: CGFloat = DSBorderWidth.s2

    /// 링이 채워지는 비율 0–1 (전체가 0이면 0).
    public static func fraction(done: Int, total: Int) -> Double {
        guard total > 0 else { return 0 }
        return min(max(Double(done) / Double(total), 0), 1)
    }

    private func number(_ value: Int) -> some View {
        Text("\(value)")
            .dsFont(DSFont.monoLabel)
            .foregroundStyle(DSColor.Text.inverse)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: DSSize.s6, height: DSFont.monoLabel.lineHeight)
    }
}

/// `Progress Ring` — 원 둘레를 12시부터 시계 방향으로 `fraction`만큼 (두께 2, 끝 둥글게, `primitive/cyan/500`).
private struct ProgressRing: View {
    var fraction: Double

    var body: some View {
        Circle()
            .inset(by: ProgressCounter.ringWidth / 2)
            .trim(from: 0, to: fraction)
            .stroke(DSColor.Primitive.cyan500,
                    style: StrokeStyle(lineWidth: ProgressCounter.ringWidth, lineCap: .round))
            .rotationEffect(.degrees(-90))
            .opacity(fraction > 0 ? 1 : 0)
    }
}

#Preview("Progress Counter / Filled") {
    HStack(spacing: DSSpacing.s4) {
        ProgressCounter(done: 0, total: 20)
        ProgressCounter(done: 1, total: 13)
        ProgressCounter(done: 3, total: 7)
        ProgressCounter(done: 88, total: 99)
        ProgressCounter(done: 99, total: 99)
    }
    .padding()
}

#Preview("Progress Counter / Count Only") {
    HStack(spacing: DSSpacing.s4) {
        ProgressCounter(count: 0, fraction: 0)
        ProgressCounter(count: 3, fraction: 1.0 / 3.0)
        ProgressCounter(count: 12, fraction: 0.75)
        ProgressCounter(count: 88, fraction: 88.0 / 99.0)
        ProgressCounter(count: 99, fraction: 1)
    }
    .padding()
}
