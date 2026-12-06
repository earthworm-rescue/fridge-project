import SwiftUI
import SwiftData

@main
struct FridgeApp: App {
    let container: ModelContainer

    init() {
        let inMemory = Persistence.isRunningTests
            || ProcessInfo.processInfo.arguments.contains("-inMemoryStore")
        container = Persistence.makeContainer(inMemory: inMemory)
        KitchenSeeder.bootstrap(container.mainContext)
        #if DEBUG
        DebugLaunchOptions.apply(to: container.mainContext)
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                // (임시) 글자 크기는 설정을 따르되 xLarge까지만 커져요 (docs/decisions.md Dynamic Type)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .modelContainer(container)
    }
}
