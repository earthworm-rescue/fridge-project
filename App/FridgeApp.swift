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
                .appTextSizeLimit()
        }
        .modelContainer(container)
    }
}

extension View {
    /// (임시) 글자 크기는 설정을 따르되 xLarge까지만 커져요 (docs/decisions.md Dynamic Type).
    /// `.sheet` 안의 화면은 바깥 설정을 물려받지 않아서, 시트 내용에도 따로 붙여요.
    func appTextSizeLimit() -> some View {
        dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}
