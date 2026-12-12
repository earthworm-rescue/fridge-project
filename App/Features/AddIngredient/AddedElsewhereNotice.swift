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
        if spaces.count > 1 { return "\(CountText.count(elsewhere.count, "개는")) 다른 공간에 넣었어요" }
        let place = spaceName(first.space)
        if elsewhere.count == 1 { return "\(first.name)\(topicParticle(after: first.name)) \(place)에 넣었어요" }
        return "\(CountText.count(elsewhere.count, "개는")) \(place)에 넣었어요"
    }

    /// 은/는: 마지막 글자에 받침이 있으면 "은", 없으면 "는". 한글이 아니면 "은(는)".
    static func topicParticle(after word: String) -> String {
        guard let scalar = word.trimmingCharacters(in: .whitespaces).unicodeScalars.last else { return "은(는)" }
        let value = scalar.value
        guard (0xAC00...0xD7A3).contains(value) else { return "은(는)" }
        return (value - 0xAC00) % 28 == 0 ? "는" : "은"
    }
}

/// "다른 공간에 넣었어요" 문구를 공간 시트에 넘기는 우편함. 재료 추가 화면은 닫히기 전에 문구를 맡기고,
/// 공간 시트(`SpaceSheetView`)가 꺼내 자기 토스트 자리(정보 바 위, 한 번에 하나)에 띄워요 (QA 2026-12-09 버그 A).
/// 첫 방문 8번 카드가 떠 있는 동안은 붙잡아 두었다가 카드가 사라지면 꺼내요 (PM 임시 결정 2026-12-09).
@MainActor @Observable
final class AddedElsewhereToastCenter {
    /// 아직 시트가 띄우지 않은 문구.
    private(set) var pending: (id: UUID, message: String)?

    func show(_ message: String) {
        pending = (UUID(), message)
    }

    /// 시트가 띄울 문구를 꺼내요. `holding`(8번 카드가 떠 있음)이면 꺼내지 않고 그대로 둬요.
    func take(holding: Bool) -> String? {
        guard !holding, let pending else { return nil }
        self.pending = nil
        return pending.message
    }

    func clear() { pending = nil }
}
