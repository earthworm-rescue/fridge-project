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
        }
        .modelContainer(container)
    }
}
