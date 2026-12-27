import SwiftUI
import Testing
import UIKit
@testable import DesignSystem

@Suite("목록 바텀시트 높이 — 화면의 70%, 넘치면 마지막 줄 반쯤")
@MainActor
struct SheetListHeightTests {
    /// 식단표 옮기기 시트의 손잡이 · 제목 · 여백 · 버튼 (목록 뺀 높이).
    private let chrome: CGFloat = 182
    private let one: CGFloat = 40, two: CGFloat = 68

    private func sheet(_ rows: [CGFloat], screen: CGFloat) -> CGFloat {
        chrome + SheetListHeight.list(rows: rows, available: SheetListHeight.maxHeight(screen: screen) - chrome)
    }

    @Test("한 줄 이름만 넘칠 때: 화면마다 마지막 줄이 딱 반", arguments: [(667.0, 442.0), (812, 562), (874, 602), (956, 642)])
    func singleLines(screen: Double, expected: Double) {
        #expect(Double(sheet(Array(repeating: one, count: 30), screen: screen)) == expected)
        #expect(expected <= screen * 0.7)
    }

    @Test("두 줄 이름만 · 섞인 이름: 70%를 안 넘고, 끝이 어느 줄의 한가운데", arguments: [667.0, 812, 874, 956])
    func twoLinesAndMixed(screen: Double) {
        for rows in [Array(repeating: two, count: 30), (0..<30).map { $0 % 3 == 1 ? two : one }, (0..<30).map { $0 % 2 == 0 ? two : one }] {
            let height = sheet(rows, screen: screen), list = height - chrome
            #expect(height <= screen * 0.7)
            var top: CGFloat = 0
            let middles = rows.map { row -> CGFloat in defer { top += row }; return top + row / 2 }
            #expect(middles.contains(list))
            #expect(middles.first { $0 > list }! > screen * 0.7 - chrome) // 더 보여 줄 수 있으면 더 보여 줘요
        }
    }

    @Test("70% 안이면 내용만큼, 딱 맞아도 그대로, 조금만 넘어도 반 줄이 보여요")
    func edges() {
        #expect(SheetListHeight.list(rows: [40, 40, 40], available: 400) == 120)
        #expect(SheetListHeight.list(rows: [40, 40, 40], available: 120) == 120)
        #expect(SheetListHeight.list(rows: [40, 40, 40], available: 119) == 100)
        #expect(SheetListHeight.list(rows: [40, 40, 68], available: 147) == 114)
        #expect(SheetListHeight.list(rows: [40, 40, 68], available: 113) == 60)
        #expect(SheetListHeight.list(rows: [40, 40], available: 10) == 10) // 아주 좁은 자리
        #expect(SheetListHeight.list(rows: [40], available: -5) == 0)
        #expect(SheetListHeight.list(rows: [], available: 100) == 0)
    }

    @Test("정한 높이로 다시 계산해도 같은 높이 (배치가 되풀이돼도 안 튀어요)")
    func stable() {
        for available in stride(from: CGFloat(30), to: 500, by: 7) {
            let rows = (0..<20).map { $0 % 3 == 0 ? two : one }
            let height = SheetListHeight.list(rows: rows, available: available)
            #expect(SheetListHeight.list(rows: rows, available: height) == height)
        }
    }

    // MARK: 실제 배치

    @Observable final class Model { var rows: [CGFloat]; var picked = false; init(_ rows: [CGFloat]) { self.rows = rows } }
    private struct Sheet: View {
        let model: Model
        var body: some View {
            VStack(spacing: 0) {
                Color.clear.frame(height: 100)
                SheetList { ForEach(model.rows.indices, id: \.self) { Color.clear.frame(height: model.rows[$0]) } }
                Text(model.picked ? "1개 옮기기" : "옮기기").frame(height: 82)
            }
            .sheetListHeightLimit()
        }
    }

    @Test("시트에 넣으면 잰 줄 높이로 정해지고, 스크롤 · 고르기에는 그대로, 줄이 바뀌면 다시 맞춰요", arguments: [667.0, 812, 874, 956])
    func placedInSheet(screen: Double) async throws {
        let model = Model((0..<30).map { $0 % 3 == 1 ? 68 : 40 })
        var height: CGFloat = 0
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 375, height: screen))
        window.rootViewController = UIHostingController(rootView: FloatingSheetOverlay(visible: true, onDismiss: {}) {
            Sheet(model: model).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        })
        window.isHidden = false
        defer { window.isHidden = true }
        func settle() async throws { try await Task.sleep(for: .milliseconds(200)) }
        func scroll(_ view: UIView) -> UIScrollView? { view as? UIScrollView ?? view.subviews.lazy.compactMap { scroll($0) }.first }
        try await settle()
        let opened = sheet(model.rows, screen: screen)
        #expect(abs(height - opened) < 0.5, "\(height) ≠ \(opened)")
        let list = try #require(scroll(window))
        #expect(!list.showsVerticalScrollIndicator && list.contentSize.height > list.bounds.height)
        list.setContentOffset(CGPoint(x: 0, y: 150), animated: false)
        model.picked = true
        try await settle()
        #expect(abs(height - opened) < 0.5)
        model.rows = [40, 68, 40] // 줄면 내용만큼
        try await settle()
        #expect(abs(height - (chrome + 148)) < 0.5)
        model.rows = Array(repeating: 68, count: 12)
        try await settle()
        #expect(abs(height - sheet(model.rows, screen: screen)) < 0.5)
    }
}
