import SwiftUI
import SwiftData

@main
struct LugglyphApp: App {
    @State private var pro = ProStore()

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if let concept = RegionConcept.launchSelection {
                RegionConcept(concept: concept.style, initialTab: concept.tab)
            } else {
                production
            }
            #else
            production
            #endif
        }
        .modelContainer(for: LugglyphSchema.models)
    }

    private var production: some View {
        RootView()
            .environment(pro)
            .task { await pro.start() }
    }
}
