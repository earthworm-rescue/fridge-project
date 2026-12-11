import SwiftUI

/// `Progress Counter` (Figma `814:1158`) — 완료 수 / 전체 수.
/// `Style=Filled` `814:1150` (식단표): 74×40 알약 트랙 `bg/info-strong`, 왼쪽 원(36, 안쪽 2) `bg/info`,
/// 왼쪽 원 가운데(x 20)에 완료 수 · 오른쪽(x 54)에 전체 수, 글자 `Mono/Label` `text/inverse`.
/// 3단계에 `Style=Count Only`(`1573:22726`, 원 하나 40)를 `Style`에 더해요. `Ring`(장보기)은 장보기 탭에서.
public struct ProgressCounter: View {
    public enum Style: CaseIterable, Sendable { case filled }

    /// Figma 트랙 74×40.
    public static let size = CGSize(width: 74, height: DSSize.s10)

    let done: Int
    let total: Int
    let style: Style

    public init(done: Int, total: Int, style: Style = .filled) {
        self.done = done
        self.total = total
        self.style = style
    }

    public var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(DSColor.Background.infoStrong)
            Circle()
                .fill(DSColor.Background.info)
                .frame(width: DSSize.s9, height: DSSize.s9)
                .padding(DSSpacing.s0_5)
            number(done).position(x: DSSize.s5, y: Self.size.height / 2)
            number(total).position(x: 54, y: Self.size.height / 2)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(total)개 중 \(done)개 완료")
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

#Preview("Progress Counter / Filled") {
    HStack(spacing: DSSpacing.s4) {
        ProgressCounter(done: 0, total: 20)
        ProgressCounter(done: 1, total: 13)
        ProgressCounter(done: 50, total: 50)
    }
    .padding()
}
