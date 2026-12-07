import SwiftUI
import DesignSystem

/// 재료 추가 뒤 "다른 공간에 넣었어요" 토스트 (결정 2026-12-07, kitchen-space.md 4-11).
/// 고른 재료는 제 공간(A안)에 들어가니, 지금 시트의 공간이 아닌 곳에 들어간 게 있으면 알려줘요.
enum AddedElsewhereNotice {
    /// - Parameters:
    ///   - addedKeys: 이번에 실제로 넣은 재료 키 (고른 순서).
    ///   - currentSpace: 공간 시트의 지금 탭.
    ///   - spaceName: 공간 표시 이름 (유저가 바꾼 이름 포함).
    /// - Returns: 다른 공간에 들어간 게 없으면 nil (토스트 없음).
    static func message(addedKeys: [String], currentSpace: SpaceKey,
                        catalog: IngredientCatalog = .bundled,
                        spaceName: (SpaceKey) -> String = { $0.defaultName }) -> String? {
        let elsewhere = addedKeys.compactMap { key -> (name: String, space: SpaceKey)? in
            guard let ingredient = catalog.ingredient(forKey: key),
                  let home = SpaceKey(rawValue: ingredient.space), home != currentSpace else { return nil }
            return (ingredient.name, home)
        }
        guard let first = elsewhere.first else { return nil }
        let spaces = Set(elsewhere.map(\.space))
        if spaces.count > 1 { return "\(elsewhere.count)개는 다른 공간에 넣었어요" }
        let place = spaceName(first.space)
        if elsewhere.count == 1 { return "\(first.name)\(topicParticle(after: first.name)) \(place)에 넣었어요" }
        return "\(elsewhere.count)개는 \(place)에 넣었어요"
    }

    /// 은/는: 마지막 글자에 받침이 있으면 "은", 없으면 "는". 한글이 아니면 "은(는)".
    static func topicParticle(after word: String) -> String {
        guard let scalar = word.trimmingCharacters(in: .whitespaces).unicodeScalars.last else { return "은(는)" }
        let value = scalar.value
        guard (0xAC00...0xD7A3).contains(value) else { return "은(는)" }
        return (value - 0xAC00) % 28 == 0 ? "는" : "은"
    }
}

/// 공간 시트 위에 띄우는 토스트 자리. 재료 추가 화면은 닫히기 전에 문구를 맡겨요.
@MainActor @Observable
final class AddedElsewhereToastCenter {
    private(set) var current: (id: UUID, message: String)?

    func show(_ message: String) {
        current = (UUID(), message)
        AccessibilityNotification.Announcement(message).post()
    }

    func clear() { current = nil }
}

private struct AddedElsewhereToastOverlay: ViewModifier {
    let center: AddedElsewhereToastCenter

    func body(content: Content) -> some View {
        content
            .environment(center)
            .overlay(alignment: .bottom) {
                if let current = center.current {
                    // 기존 토스트와 같은 모양 · 자리 (공간 시트 아래 가운데), 글자만 → 4초
                    Toast(message: current.message)
                        .padding(.horizontal, DSSpacing.s5)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .allowsHitTesting(false)
                        .task(id: current.id) {
                            try? await Task.sleep(for: .seconds(4))
                            if center.current?.id == current.id { center.clear() }
                        }
                }
            }
            .animation(.snappy(duration: 0.25), value: center.current?.id)
            .onDisappear { center.clear() } // 시트를 닫으면 토스트도 사라져요
    }
}

extension View {
    /// 공간 시트에 "다른 공간에 넣었어요" 토스트 자리를 달아요 (`RootView`).
    func addedElsewhereToast(_ center: AddedElsewhereToastCenter) -> some View {
        modifier(AddedElsewhereToastOverlay(center: center))
    }
}
