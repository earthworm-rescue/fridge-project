import Foundation
import SwiftData

// 식단표 데이터 (기능 명세 docs/features/meal-plan.md 5장).
// CloudKit 동기화 규칙은 부엌 모델과 같아요:
// - 모든 속성은 기본값이 있거나 옵셔널
// - `@Attribute(.unique)` 쓰지 않음 → 규칙은 코드(`MealPlanStore`)에서 지켜요
// - 관계 없음: "장(한 주)"은 따로 저장하지 않고 `weekKey`가 같은 줄의 묶음이에요.
//   두 기기가 같은 주의 장을 동시에 만들어 겹치는 일이 없어요.

/// 식단표 요리 한 줄.
@Model
final class MealPlanEntry {
    var id: UUID = UUID()
    /// 이 줄이 속한 장(주)의 키. ISO 주 "2026-W50" (`MealWeek.key`). 읽기는 이 키로 해요.
    var weekKey: String = ""
    /// 그 주 월요일 0시 (적은 기기의 시간대). 보기 · 정렬용이고 비교는 `weekKey`로 해요.
    var weekStart: Date = Date.distantPast
    /// 보이는 요리 이름. 앞뒤 공백을 자르고 30자까지 (`MealPlanStore.normalizedName`).
    var name: String = ""
    /// 요리 카탈로그 키 (`DishCatalog`). 직접 쓴 요리면 nil.
    var dishKey: String?
    /// 요일 1(월)–7(일). 안 골랐으면 nil.
    var weekday: Int?
    /// 연필로 그었는지 (다 만들었어요).
    var isDone: Bool = false
    /// 그은 시각. 완료 취소하면 nil.
    var doneAt: Date?
    /// 손그림 선 모양을 기기마다 같게 그리기 위한 값. 그을 때 정해요.
    var strokeSeed: Int?
    /// 줄 순서 (적은 순서). 작은 값이 위. 같은 값이면 `createdAt` 순.
    var order: Double = 0
    /// '지난주 요리 가져오기'로 옮긴 줄이면 지난주 원래 줄의 `id`. 두 번 가져오지 않게 써요.
    var importedFromID: UUID?
    var createdAt: Date = Date.now
    /// 바꿀 때마다 갱신 — 두 기기 충돌은 늦게 바꾼 쪽 (명세 10-21).
    var updatedAt: Date = Date.now

    init(weekKey: String, weekStart: Date, name: String, dishKey: String?, weekday: Int?,
         order: Double, importedFromID: UUID? = nil, createdAt: Date = .now) {
        self.id = UUID()
        self.weekKey = weekKey
        self.weekStart = weekStart
        self.name = name
        self.dishKey = dishKey
        self.weekday = weekday
        self.order = order
        self.importedFromID = importedFromID
        self.createdAt = createdAt
        self.updatedAt = createdAt
    }

    /// 어디서 온 요리인지.
    enum Source: Equatable, Sendable {
        case typed
        case catalog(dishKey: String)
    }

    var source: Source { dishKey.map { .catalog(dishKey: $0) } ?? .typed }
}
