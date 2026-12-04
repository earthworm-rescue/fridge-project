import SwiftUI

/// 재료 그림 한 칸의 크기 (24pt 칸 단위, 0.5 단위). 예: 우유 1×2, 무염버터 2×1.
public struct ShelfCellSize: Hashable, Sendable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }

    /// pt 크기 = 칸 수 × `DSSize.Shelf.unit1` (24pt).
    public var points: CGSize {
        CGSize(width: width * DSSize.Shelf.unit1, height: height * DSSize.Shelf.unit1)
    }
}

/// `ShelfLayout` 안 하위 뷰의 칸 크기.
public struct ShelfCell: LayoutValueKey {
    public static let defaultValue = ShelfCellSize(width: 1, height: 1)
}

public extension View {
    /// 선반 위 칸 크기를 정해요 (24pt 단위). `ShelfLayout`의 바로 아래 뷰에 붙여요.
    func shelfCell(_ width: Double, _ height: Double) -> some View {
        layoutValue(key: ShelfCell.self, value: ShelfCellSize(width: width, height: height))
    }
}

/// 선반 배치 (칸 화면 스펙 4-7).
/// - 왼쪽 위부터 가로로 채우고, 폭을 넘으면 다음 줄로 넘겨요.
/// - 한 줄 안에서는 아랫변을 맞춰요 (바닥 정렬).
/// - 셀 사이 · 줄 사이 간격 `DSSpacing.s2` (8pt).
/// - 높이가 정해져 있으면 앞에서부터(최근 순) **들어가는 만큼만** 놓고, 나머지는 빼요.
///   그림을 자르거나 줄이지 않아요 (결정 2026-12-04, QA B2-2). 빠진 뷰는 보이는 영역 밖에 둬요.
public struct ShelfLayout: Layout {
    public var spacing: CGFloat
    public var rowSpacing: CGFloat

    public init(spacing: CGFloat = DSSpacing.s2, rowSpacing: CGFloat = DSSpacing.s2) {
        self.spacing = spacing
        self.rowSpacing = rowSpacing
    }

    /// 계산 결과. 테스트에서 위치를 바로 확인할 수 있게 공개해요.
    public struct Arrangement: Equatable, Sendable {
        /// 하위 뷰마다 (선반 왼쪽 위 기준) 자리.
        public var frames: [CGRect]
        /// 높이 안에 들어오는지. 넘치는 줄은 false.
        public var isVisible: [Bool]
        /// 보이는 줄까지의 내용 크기.
        public var size: CGSize
    }

    /// 앞에서부터 몇 개가 칸 안에 다 들어가는지. 하위 뷰는 최근 순으로 줘요.
    public static func fittingCount(sizes: [CGSize], maxWidth: CGFloat, maxHeight: CGFloat,
                                    spacing: CGFloat = DSSpacing.s2,
                                    rowSpacing: CGFloat = DSSpacing.s2) -> Int {
        guard maxHeight.isFinite else { return sizes.count }
        var count = 0
        // 앞의 k개가 들어가지 않으면 k+1개도 들어가지 않아요 (줄 높이는 줄어들지 않음).
        while count < sizes.count {
            let next = rawArrange(sizes: Array(sizes.prefix(count + 1)), maxWidth: maxWidth, maxHeight: maxHeight,
                                  spacing: spacing, rowSpacing: rowSpacing)
            guard next.isVisible.allSatisfy({ $0 }) else { break }
            count += 1
        }
        return count
    }

    public static func arrange(sizes: [CGSize], maxWidth: CGFloat, maxHeight: CGFloat = .infinity,
                               spacing: CGFloat = DSSpacing.s2,
                               rowSpacing: CGFloat = DSSpacing.s2) -> Arrangement {
        let count = fittingCount(sizes: sizes, maxWidth: maxWidth, maxHeight: maxHeight,
                                 spacing: spacing, rowSpacing: rowSpacing)
        let fitted = rawArrange(sizes: Array(sizes.prefix(count)), maxWidth: maxWidth, maxHeight: maxHeight,
                                spacing: spacing, rowSpacing: rowSpacing)
        let hidden = sizes.dropFirst(count).map { CGRect(origin: .zero, size: $0) }
        return Arrangement(frames: fitted.frames + hidden,
                           isVisible: fitted.isVisible + Array(repeating: false, count: hidden.count),
                           size: fitted.size)
    }

    /// 줄바꿈 · 바닥 정렬만 하는 계산. 높이를 넘는 줄은 `isVisible = false`.
    static func rawArrange(sizes: [CGSize], maxWidth: CGFloat, maxHeight: CGFloat,
                           spacing: CGFloat, rowSpacing: CGFloat) -> Arrangement {
        // 1) 줄 나누기
        var rows: [[Int]] = []
        var current: [Int] = []
        var x: CGFloat = 0
        for (index, size) in sizes.enumerated() {
            let needed = current.isEmpty ? size.width : x + spacing + size.width
            if !current.isEmpty && needed > maxWidth + 0.001 {
                rows.append(current)
                current = [index]
                x = size.width
            } else {
                current.append(index)
                x = needed
            }
        }
        if !current.isEmpty { rows.append(current) }

        // 2) 줄마다 바닥 정렬로 자리 잡기
        var frames = Array(repeating: CGRect.zero, count: sizes.count)
        var visible = Array(repeating: false, count: sizes.count)
        var top: CGFloat = 0
        var contentWidth: CGFloat = 0
        var contentHeight: CGFloat = 0
        for (rowIndex, row) in rows.enumerated() {
            if rowIndex > 0 { top += rowSpacing }
            let rowHeight = row.map { sizes[$0].height }.max() ?? 0
            let fits = top + rowHeight <= maxHeight + 0.001
            var cursor: CGFloat = 0
            for index in row {
                let size = sizes[index]
                frames[index] = CGRect(x: cursor, y: top + rowHeight - size.height,
                                       width: size.width, height: size.height)
                visible[index] = fits
                cursor += size.width + spacing
            }
            if fits {
                contentWidth = max(contentWidth, cursor - spacing)
                contentHeight = top + rowHeight
            }
            top += rowHeight
        }
        return Arrangement(frames: frames, isVisible: visible,
                           size: CGSize(width: contentWidth, height: contentHeight))
    }

    private func arrangement(_ proposal: ProposedViewSize, _ subviews: Subviews) -> Arrangement {
        let sizes = subviews.map { $0[ShelfCell.self].points }
        let width = proposal.width ?? .infinity
        let height = proposal.height ?? .infinity
        return Self.arrange(sizes: sizes, maxWidth: width, maxHeight: height,
                            spacing: spacing, rowSpacing: rowSpacing)
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = arrangement(proposal, subviews)
        return CGSize(width: proposal.width ?? result.size.width,
                      height: proposal.height ?? result.size.height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrangement(ProposedViewSize(width: bounds.width, height: bounds.height), subviews)
        for (index, subview) in subviews.enumerated() {
            let frame = result.frames[index]
            let origin = result.isVisible[index]
                ? CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY)
                : CGPoint(x: bounds.minX + frame.minX, y: bounds.maxY + 10_000) // 넘친 줄: 보이는 영역 밖
            subview.place(at: origin, anchor: .topLeading, proposal: ProposedViewSize(frame.size))
        }
    }
}

/// 재료 그림 기울기. 재료 키로 정해져서 같은 재료는 언제나 같은 각도예요.
/// (임시) ±8°, 위치 어긋남 없음 — `docs/decisions.md`.
public enum ShelfTilt {
    public static let maxDegrees: Double = 8

    public static func degrees(for key: String, max: Double = maxDegrees) -> Double {
        // FNV-1a: 실행할 때마다 바뀌는 `hashValue` 대신 고정된 해시를 써요.
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in key.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        let unit = Double(hash % 10_001) / 10_000 // 0...1
        return (unit * 2 - 1) * max
    }

    /// 기울인 그림이 셀 밖으로 나가지 않게 줄이는 비율 (기울인 뒤 바깥 상자가 셀 안에 들어가게).
    public static func fitScale(width: CGFloat, height: CGFloat, degrees: Double) -> CGFloat {
        guard width > 0, height > 0 else { return 1 }
        let radians = abs(degrees) * .pi / 180
        let c = CGFloat(cos(radians)), s = CGFloat(sin(radians))
        let rotatedWidth = width * c + height * s
        let rotatedHeight = width * s + height * c
        return min(1, width / rotatedWidth, height / rotatedHeight)
    }
}

#Preview("Shelf Layout") {
    let cells: [(String, Double, Double)] = [
        ("우유", 1, 2), ("무염버터", 2, 1), ("계란", 2, 1), ("치즈", 1.5, 1.5),
        ("대파", 3, 1.5), ("요거트", 1.5, 1), ("생수", 1.5, 3),
    ]
    return ShelfLayout {
        ForEach(cells, id: \.0) { cell in
            RoundedRectangle(cornerRadius: DSRadius.s1)
                .fill(DSColor.Background.muted)
                .overlay(Text(cell.0).font(.system(size: 10)).foregroundStyle(DSColor.Text.secondary))
                .shelfCell(cell.1, cell.2)
        }
    }
    .frame(width: 223, height: 141, alignment: .topLeading)
    .padding(DSSpacing.s2)
    .background(DSColor.Background.card)
}
