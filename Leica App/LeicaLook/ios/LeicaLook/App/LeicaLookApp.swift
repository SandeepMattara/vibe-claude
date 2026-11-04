import SwiftUI

@main
struct LeicaLookApp: App {
    @StateObject private var store: FilterStore
    @StateObject private var model: AppModel
    @StateObject private var lang = Lang.shared

    init() {
        let s = FilterStore()
        _store = StateObject(wrappedValue: s)
        _model = StateObject(wrappedValue: AppModel(store: s))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(model)
                .environment(\.locale, lang.locale)
                .preferredColorScheme(.dark)
                .tint(.leicaRed)
                .task { await Ads.shared.start() }
                .task {
                    #if DEBUG
                    await model.debugHooks()
                    #endif
                }
        }
    }
}
