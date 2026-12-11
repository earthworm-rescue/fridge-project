import Foundation
import SwiftData

/// SwiftData 저장소 만들기.
/// - 보통: CloudKit 개인 DB와 동기화 (`.automatic` — 앱 권한(entitlements)에 iCloud 컨테이너가 있으면 사용).
/// - iCloud 로그인 안 함: CloudKit은 조용히 기다리고, 기기 저장으로 그대로 동작해요.
/// - 서명 없음(`CODE_SIGNING_ALLOWED=NO`)이나 컨테이너를 못 만들면: 기기 저장만.
/// - 테스트: 메모리 저장.
enum Persistence {
    static let schema = Schema([KitchenSpace.self, KitchenCompartment.self, OwnedItem.self, ShoppingItem.self,
                                MealPlanEntry.self])

    static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        if inMemory { return memoryContainer() }
        do {
            let config = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
            return try ModelContainer(for: schema, configurations: config)
        } catch {
            print("[Persistence] CloudKit 저장소를 못 만들어서 기기 저장만 써요: \(error)")
        }
        do {
            let config = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
            return try ModelContainer(for: schema, configurations: config)
        } catch {
            print("[Persistence] 기기 저장소도 못 만들어서 메모리 저장을 써요: \(error)")
            return memoryContainer()
        }
    }

    static func memoryContainer() -> ModelContainer {
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        do { return try ModelContainer(for: schema, configurations: config) }
        catch { fatalError("메모리 저장소를 만들지 못했어요: \(error)") }
    }
}
