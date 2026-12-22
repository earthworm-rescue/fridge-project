import SwiftUI
import DesignSystem

/// 정리 얼럿 카드 아래 쪽 점 (결정 2026-12-20, 시안 `장보기 indicator` `1791:36614`).
/// DS 컴포넌트가 아니에요 — 시안 단계라 이 화면 안에만 그려요 (컴포넌트화는 사용자가 나중에 정함).
///
/// 규칙:
/// - 5장 이하: 모두 큰 점(6).
/// - 6장 이상: 큰 점 3개 묶음(`windowStart`…+2). 현재 점이 묶음 끝을 넘으면 한 칸 밀리고, 앞으로 가다 묶음 처음을 넘으면 거꾸로 한 칸.
///   묶음 바깥에 쪽이 남은 쪽에만 작은 점 4 · 2를 붙여요(남은 쪽 1장이면 4 하나, 2장 이상이면 4 · 2).
/// - 간격 4, 현재 점 `semantic/bg/inverse-strong`, 나머지 `semantic/bg/muted`. 애니메이션 없음(시안에 없음).
enum TidyPageDots {
    /// 큰 점 지름 6 — Figma 타원 6×6은 변수에 묶이지 않은 값이라(Size 토큰에 6이 없음) 여기 한 곳에 둬요.
    static let large: CGFloat = 6
    /// 작은 점 4 · 2 — Figma `Size/1` · `Size/0_5`.
    static let medium: CGFloat = DSSize.s1
    static let small: CGFloat = DSSize.s0_5
    /// 점 사이 — Figma `Spacing/1`.
    static let gap: CGFloat = DSSpacing.s1
    /// 다 보이는 최대 장 수.
    static let maxPlain = 5
    /// 큰 점 묶음 크기.
    static let window = 3

    struct Dot: Equatable {
        let size: CGFloat
        let isCurrent: Bool
    }

    /// 다음 묶음 처음 자리: 현재가 묶음 끝을 넘으면 끝에 맞춰 밀고, 처음보다 앞이면 처음에 맞춰 당겨요.
    static func windowStart(previous: Int, current: Int, count: Int) -> Int {
        guard count > maxPlain else { return 0 }
        var start = previous
        if current > start + window - 1 { start = current - (window - 1) }
        if current < start { start = current }
        return min(max(start, 0), count - window)
    }

    /// 점 크기들 (왼쪽부터). 1장이면 빈 배열(점 없음).
    static func dots(count: Int, current: Int, windowStart: Int) -> [Dot] {
        guard count > 1 else { return [] }
        guard count > maxPlain else {
            return (0..<count).map { Dot(size: large, isCurrent: $0 == current) }
        }
        let start = min(max(windowStart, 0), count - window)
        let end = start + window - 1
        var dots: [Dot] = []
        let before = start           // 묶음 앞에 남은 장 수
        let after = count - 1 - end  // 묶음 뒤에 남은 장 수
        if before >= 2 { dots.append(Dot(size: small, isCurrent: false)) }
        if before >= 1 { dots.append(Dot(size: medium, isCurrent: false)) }
        for page in start...end { dots.append(Dot(size: large, isCurrent: page == current)) }
        if after >= 1 { dots.append(Dot(size: medium, isCurrent: false)) }
        if after >= 2 { dots.append(Dot(size: small, isCurrent: false)) }
        return dots
    }
}

/// 점 줄 — 높이는 큰 점(6), 작은 점은 세로 가운데.
struct TidyPageDotsView: View {
    let dots: [TidyPageDots.Dot]

    var body: some View {
        HStack(spacing: TidyPageDots.gap) {
            ForEach(Array(dots.enumerated()), id: \.offset) { _, dot in
                Circle()
                    .fill(dot.isCurrent ? DSColor.Background.inverseStrong : DSColor.Background.muted)
                    .frame(width: dot.size, height: dot.size)
            }
        }
        .frame(height: TidyPageDots.large)
        .accessibilityHidden(true) // 쪽 번호는 제목 끝 "(5/20)"이 읽혀요
    }
}

#Preview("쪽 점") {
    VStack(spacing: 12) {
        TidyPageDotsView(dots: TidyPageDots.dots(count: 5, current: 0, windowStart: 0))
        TidyPageDotsView(dots: TidyPageDots.dots(count: 20, current: 0, windowStart: 0))
        TidyPageDotsView(dots: TidyPageDots.dots(count: 20, current: 3, windowStart: 1))
        TidyPageDotsView(dots: TidyPageDots.dots(count: 20, current: 4, windowStart: 2))
        TidyPageDotsView(dots: TidyPageDots.dots(count: 20, current: 19, windowStart: 17))
    }
    .padding()
}
