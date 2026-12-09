import SwiftUI

@main
struct MoiParyIOSApp: App {
    @StateObject private var store = ScheduleStore()
    init() {
        BackgroundRefresh.register()
        BackgroundRefresh.schedule()
    }
    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(store)
                .onAppear { BackgroundRefresh.schedule() }
        }
    }
}
