import SwiftUI
import UIKit
import Testing
@testable import DesignSystem

/// `List Row/Meal` 요리 이름 줄바꿈 (결정 2026-12-22, Figma `1059:1888` · 시안 `1842:36356`).
@Suite("Meal row wrap")
@MainActor
struct MealRowWrapTests {
    static let names = [
        "소불고기 버섯 전골과 부드러운 계란찜 한 상 차림",
        "아주 긴 요리 이름을 서른 글자까지 쓰면 이렇게 줄바꿈 돼요",
        "치킨샌드위치",
        "매콤달콤한양념치킨과바삭한감자튀김그리고콜라한잔",
        "토마토 파스타 with 리코타 치즈 and 바질 페스토 소스",
        "김치찌개(돼지고기·두부 듬뿍) 그리고 계란말이, 시금치나물",
        "ABCDEFGHIJKLMNOPQRSTUVWXYZ abcdefghijklmnopqrstuvwxyz",
        "양배추 채소볶음 양배추 채소볶음 양배추 채소볶음 양배추 채소볶음 양배추",
    ]

    private func pixels<V: View>(_ view: V, _ size: DynamicTypeSize) -> [UInt8]? {
        let renderer = ImageRenderer(content: view.environment(\.dynamicTypeSize, size))
        renderer.scale = 3
        guard let image = renderer.cgImage else { return nil }
        let w = image.width, h = image.height
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let data = ctx.data else { return nil }
        return Array(UnsafeBufferPointer(start: data.assumingMemoryBound(to: UInt8.self), count: w * h * 4))
    }

    private func height<V: View>(_ view: V, width: CGFloat = 346, size: DynamicTypeSize = .large) -> CGFloat {
        UIHostingController(rootView: view.environment(\.dynamicTypeSize, size))
            .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
    }

    @Test("16/20 이름(요일 미정 종이): 줄 나누기 · 폭이 그 글꼴 기준이고, 줄 칸 높이는 28 그대로")
    func smallerNameStyle() {
        for name in Self.names {
            let lines = MealNameLines.lines(name, style: DSFont.body)
            #expect(lines.count <= MealNameLines.lines(name).count)
            for line in lines {
                let text = UIHostingController(rootView: Text(line).dsFont(DSFont.body).lineLimit(1).fixedSize())
                    .sizeThatFits(in: CGSize(width: 2000, height: 100)).width
                #expect(abs(MealNameLines.width(line, style: DSFont.body) - text) < 2, "\(line)")
            }
            #expect(height(MealRow(name, linePitch: 40, style: DSFont.body)) == CGFloat(lines.count - 1) * 40 + 28)
        }
    }

    @Test("이름 색을 바꾸면 긋기 선도 같은 색 (어두운 요일 종이의 흰 선)")
    func strikeFollowsInk() {
        func hasDark(_ ink: Color) -> Bool {
            let row = MealRow("김치치즈밥", strikeSeed: 0, ink: ink).frame(width: 346).background(DSColor.Primitive.blue600)
            guard let data = pixels(row, .large) else { return true }
            return stride(from: 0, to: data.count, by: 4).contains { data[$0] < 40 && data[$0 + 1] < 40 && data[$0 + 2] < 40 }
        }
        #expect(hasDark(DSColor.Text.primary))
        #expect(!hasDark(DSColor.Text.inverse))
    }

    @Test("줄 나누기는 SwiftUI Text가 280 폭에서 줄을 바꾸는 자리와 같아요 (그림이 픽셀까지 같음)",
          arguments: [DynamicTypeSize.large, .xLarge])
    func linesMatchSwiftUIWrapping(size: DynamicTypeSize) throws {
        let width = MealRow<EmptyView>.nameMaxWidth
        for name in Self.names {
            let wrapped = Text(name).dsFont(DSFont.bodyLarge).foregroundStyle(.black)
                .frame(width: width, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                .background(.white)
            let lines = MealNameLines.lines(name, dynamicTypeSize: size)
            let split = VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(lines.enumerated()), id: \.offset) {
                    Text($0.element).dsFont(DSFont.bodyLarge).foregroundStyle(.black).lineLimit(1).fixedSize()
                }
            }
            .frame(width: width, alignment: .leading).background(.white)
            let a = try #require(pixels(wrapped, size)), b = try #require(pixels(split, size))
            #expect(a == b, "\(name) @\(size): \(lines)")
        }
    }

    @Test("Figma 시안 줄 자리: 249 폭이면 '…계란찜 한' / '상 차림' (1842:36356)")
    func figmaMockBreak() {
        #expect(MealNameLines.lines("소불고기 버섯 전골과 부드러운 계란찜 한 상 차림", width: 249)
                == ["소불고기 버섯 전골과 부드러운 계란찜 한", "상 차림"])
    }

    @Test("줄 끝 띄어쓰기는 빼고, 빈 이름은 빈 줄 하나")
    func trimming() {
        #expect(MealNameLines.lines("") == [""])
        #expect(MealNameLines.lines("치킨샌드위치") == ["치킨샌드위치"])
        #expect(MealNameLines.lines("아주 긴 요리 이름을 서른 글자까지 쓰면 이렇게 줄바꿈 돼요").allSatisfy { $0.last != " " })
    }

    @Test("행 높이: 한 줄 28 · 두 줄 56 (태그가 있어도 같아요) · 빈 이름 28")
    func rowHeight() {
        #expect(height(MealRow("치킨샌드위치") { Tag("월요일") }) == 28)
        #expect(height(MealRow("치킨샌드위치")) == 28)
        #expect(height(MealRow("")) == 28)
        #expect(height(MealRow("") { Tag("월요일") }) == 28)
        #expect(height(MealRow("소불고기 버섯 전골과 부드러운 계란찜 한 상 차림") { Tag("토요일") }) == 56)
        #expect(height(MealRow("소불고기 버섯 전골과 부드러운 계란찜 한 상 차림", strikeSeed: 3)) == 56)
    }

    @Test("태그 자리: 마지막 줄 글자 끝 + 8, 그 줄 위에서 2 (태그 24, 줄 28)")
    func tagPlacement() {
        let one = MealRowLayout.place(width: 346, nameSize: CGSize(width: 81.33, height: 28), lastLineWidth: 81.33,
                                      tagSize: CGSize(width: 58, height: 24), lineHeight: 28, gap: 8)
        #expect(one.tag == CGPoint(x: 89.33, y: 2))
        #expect(one.size == CGSize(width: 346, height: 28))
        let two = MealRowLayout.place(width: 346, nameSize: CGSize(width: 270, height: 56), lastLineWidth: 48.33,
                                      tagSize: CGSize(width: 49, height: 24), lineHeight: 28, gap: 8)
        #expect(two.tag == CGPoint(x: 56.33, y: 30))
        #expect(two.size == CGSize(width: 346, height: 56))
    }

    @Test("태그가 마지막 줄 뒤에 안 들어가면 다음 줄 맨 앞 (행이 한 줄 늘어요)")
    func tagWrapsWhenNoRoom() {
        let placed = MealRowLayout.place(width: 319, nameSize: CGSize(width: 278, height: 28), lastLineWidth: 278,
                                         tagSize: CGSize(width: 58, height: 24), lineHeight: 28, gap: 8)
        #expect(placed.tag == CGPoint(x: 0, y: 30))
        #expect(placed.size.height == 56)
    }

    @Test("공책 줄 간격 44: 둘째 줄은 다음 공책 줄 — 행 높이 (줄 수 − 1) × 44 + 28, 한 줄은 28 그대로")
    func notebookPitchHeight() {
        let pitch = NotebookPaper.Notebook.lineSpacing
        #expect(height(MealRow("치킨샌드위치", linePitch: pitch) { Tag("월요일") }) == 28)
        #expect(height(MealRow("", linePitch: pitch)) == 28)
        #expect(height(MealRow("소불고기 버섯 전골과 부드러운 계란찜 한 상 차림", linePitch: pitch) { Tag("토요일") }) == 72)
        #expect(height(MealRow("소불고기 버섯 전골과 부드러운 계란찜 한 상 차림", strikeSeed: 1, linePitch: pitch)) == 72)
    }

    @Test("공책 줄 간격 44: 태그는 둘째 줄 위에서 2 (Figma 시안 1842:36356 태그 y 46), 안 들어가면 다음 공책 줄 (행 +44)")
    func notebookPitchTag() {
        let two = MealRowLayout.place(width: 346, nameSize: CGSize(width: 270, height: 72), lastLineWidth: 48.33,
                                      tagSize: CGSize(width: 49, height: 24), lineHeight: 28, pitch: 44, gap: 8)
        #expect(two.tag == CGPoint(x: 56.33, y: 46))
        #expect(two.size.height == 72)
        let dropped = MealRowLayout.place(width: 319, nameSize: CGSize(width: 278, height: 72), lastLineWidth: 278,
                                          tagSize: CGSize(width: 58, height: 24), lineHeight: 28, pitch: 44, gap: 8)
        #expect(dropped.tag == CGPoint(x: 0, y: 90))
        #expect(dropped.size.height == 116)
    }

    @Test("큰 글자에서도 줄 칸 28 · 공책 간격 44 그대로 — 행 12개가 공책 줄에서 밀리지 않아요 (QA 2026-12-22)",
          arguments: [DynamicTypeSize.large, .xLarge])
    func notebookPitchKeepsAtLargeText(size: DynamicTypeSize) {
        let pitch = NotebookPaper.Notebook.lineSpacing
        #expect(height(MealRow("치킨샌드위치", linePitch: pitch) { Tag("월요일") }, size: size) == 28)
        #expect(height(MealRow("고사리나물", linePitch: pitch), size: size) == 28)
        #expect(height(MealRow("소불고기 버섯 전골과 부드러운 계란찜 한 상 차림", linePitch: pitch) { Tag("토요일") },
                       size: size) == 72)
        // 목록처럼 줄 사이 16으로 12줄: 마지막 줄 위 끝 = 11 × 44 → 전체 11 × 44 + 28.
        let list = VStack(alignment: .leading, spacing: DSSpacing.s4) {
            ForEach(0..<12, id: \.self) { MealRow("요리 \($0)", linePitch: pitch) { Tag("월요일") } }
        }
        #expect(height(list, size: size) == 11 * pitch + 28)
    }

    @Test("이름 폭은 280을 넘지 않아요")
    func maxWidth() throws {
        let font = try #require(MealNameLines.font(for: .large))
        for name in Self.names {
            for line in MealNameLines.lines(name) {
                let width = (line as NSString).size(withAttributes: [.font: font]).width
                #expect(width <= 280, "\(line) \(width)")
            }
        }
    }
}
