import SwiftUI
import SwiftData

/// Typed routes pushed on a tab's NavigationStack. Replaces the prototype's
/// screen-name switching; every destination is reachable by value, so deep
/// links and state restoration work without extra code.
enum Route: Hashable {
    case tripDetail(UUID)
    case dayItinerary(tripID: UUID, dayID: UUID)
    case itinerary(UUID)
    case notes(UUID)
    case noteEditor(tripID: UUID, noteID: UUID?)
    case photos(UUID)
    case tagDetail(UUID)
    case catalogTag(TagArtwork, UUID?)
    case backup
    case appearance
    case info(InfoPage)
}

/// Modal flows. One enum keeps "which sheet is up" a single source of truth.
enum SheetRoute: Identifiable, Hashable {
    case createTrip
    case editTrip(UUID)
    case addActivity(dayID: UUID)
    case editActivity(UUID)
    case selectTagArtwork(UUID)
    case dayTitle(UUID)
    case exportTag(UUID)
    case paywall
    case tripLimit

    var id: Self { self }
}

@Observable
final class AppRouter {
    var tab: LugglyphTab = .trips
    var tripsPath: [Route] = []
    var globePath: [Route] = []
    var globeTripID: UUID?
    var globeFocus = UUID()
    var collectionPath: [Route] = []
    var showsMyTags = false
    var settingsPath: [Route] = []
    var sheet: SheetRoute?

    /// Pushes onto the stack of the tab that is showing.
    func push(_ route: Route) {
        switch tab {
        case .trips: tripsPath.append(route)
        case .globe: globePath.append(route)
        case .collection: collectionPath.append(route)
        case .settings: settingsPath.append(route)
        }
    }

    func pop() {
        switch tab {
        case .trips: _ = tripsPath.popLast()
        case .globe: _ = globePath.popLast()
        case .collection: _ = collectionPath.popLast()
        case .settings: _ = settingsPath.popLast()
        }
    }

    func showGlobe(tripID: UUID) {
        globePath = []
        globeTripID = tripID
        globeFocus = UUID()
        tab = .globe
    }
}

struct RootView: View {
    @Namespace private var tripTransition
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @State private var router = AppRouter()
    @State private var toasts = ToastCenter()
    @AppStorage("motionPreference") private var motionPreference = "system"
    @AppStorage("hasSeenLugglyphOnboarding") private var hasSeenOnboarding = false

    var body: some View {
        @Bindable var router = router
        VStack(spacing: 0) {
            TabView(selection: $router.tab) {
                NavigationStack(path: $router.tripsPath) {
                    TripsHomeView(transitionNamespace: tripTransition)
                        .navigationDestination(for: Route.self, destination: destination)
                        .toolbar(.hidden, for: .tabBar)
                }
                .tabItem { Label("Trips", systemImage: "rectangle.stack") }
                .tag(LugglyphTab.trips)

                NavigationStack(path: $router.globePath) {
                    GlobeView(selectTripID: router.globeTripID)
                        .id(router.globeFocus)
                        .navigationDestination(for: Route.self, destination: destination)
                }
                .tabItem { Label("Globe", systemImage: "globe.americas.fill") }
                .tag(LugglyphTab.globe)

                NavigationStack(path: $router.collectionPath) {
                    CollectionView()
                        .navigationDestination(for: Route.self, destination: destination)
                        .toolbar(.hidden, for: .tabBar)
                }
                .tabItem { Label("Collection", systemImage: "tag") }
                .tag(LugglyphTab.collection)

                NavigationStack(path: $router.settingsPath) {
                    SettingsView()
                        .navigationDestination(for: Route.self, destination: destination)
                        .toolbar(.hidden, for: .tabBar)
                }
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(LugglyphTab.settings)
            }
            if showsTabBar {
                LugglyphTabBar(selection: $router.tab) { tab in
                    switch tab {
                    case .trips: router.tripsPath = []
                    case .globe: router.globePath = []
                    case .collection: router.collectionPath = []
                    case .settings: router.settingsPath = []
                    }
                }
                    .padding(.bottom, Lugglyph.Spacing.xxs)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .background(Lugglyph.Palette.nightInk.ignoresSafeArea())
        .animation(Lugglyph.Motion.standard, value: showsTabBar)
        .sheet(item: $router.sheet) { sheet in
            sheetContent(sheet)
                .presentationCornerRadius(Lugglyph.Radius.card)
                .presentationBackground(Lugglyph.Palette.nightInk)
                .environment(router)
                .environment(toasts)
        }
        .toastHost()
        .fullScreenCover(isPresented: Binding(get: { !hasSeenOnboarding }, set: { _ in })) {
            LugglyphOnboarding { hasSeenOnboarding = true }
                .interactiveDismissDisabled()
        }
        .environment(router)
        .environment(toasts)
        .environment(\.lugglyphRequestsReducedMotion, motionPreference == "reduced")
        .preferredColorScheme(.dark)
        .tint(Lugglyph.Palette.butterYellow)
    }

    private var showsTabBar: Bool {
        let path: [Route]
        switch router.tab {
        case .trips: path = router.tripsPath
        case .globe: path = router.globePath
        case .collection: path = router.collectionPath
        case .settings: path = router.settingsPath
        }
        return path.isEmpty
    }

    @ViewBuilder
    private func destination(_ route: Route) -> some View {
        switch route {
        case .tripDetail(let id):
            if #available(iOS 18, *), router.tab == .trips,
               motionPreference != "reduced", !accessibilityReduceMotion {
                TripOverviewView(tripID: id).navigationTransition(.zoom(sourceID: id, in: tripTransition))
            } else {
                TripOverviewView(tripID: id)
            }
        case .dayItinerary(let tripID, _), .itinerary(let tripID):
            TripLookup(id: tripID) { ItineraryView(trip: $0) }
        case .notes(let id): TripLookup(id: id) { TripNotesView(trip: $0) }
        case .noteEditor(let tripID, let noteID): NoteEditorLookup(tripID: tripID, noteID: noteID)
        case .photos(let id): TripLookup(id: id) { TripPhotosView(trip: $0) }
        case .tagDetail(let id):   TagDetailView(tagID: id)
        case .catalogTag(let artwork, let tagID): TagDetailView(tagID: tagID, preview: artwork)
        case .backup:              DataBackupView()
        case .appearance:          AppearanceView()
        case .info(let page):      InfoView(page: page)
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: SheetRoute) -> some View {
        switch sheet {
        case .createTrip:            TripEditorSheet()
        case .editTrip(let id):      TripLookup(id: id) { TripEditorSheet(trip: $0) }
        case .addActivity(let dayID): DayLookup(id: dayID) { ActivitySheet(day: $0) }
        case .editActivity(let id): ActivityLookup(id: id)
        case .selectTagArtwork(let id): TagArtworkSheet(tagID: id)
        case .dayTitle(let id): DayLookup(id: id) { DayTitleSheet(day: $0) }
        case .exportTag(let id): TagExportSheet(tagID: id)
        case .paywall:               ProView()
        case .tripLimit:             TripLimitSheet()
        }
    }
}

private struct ActivityLookup: View {
    @Query private var activities: [TripActivity]
    init(id: UUID) { _activities = Query(filter: #Predicate<TripActivity> { $0.id == id }) }
    var body: some View {
        if let activity = activities.first, let day = activity.day {
            ActivitySheet(day: day, activity: activity)
        }
    }
}

private struct NoteEditorLookup: View {
    let tripID: UUID
    let noteID: UUID?
    @Query private var trips: [Trip]
    @Query private var notes: [TripNote]
    init(tripID: UUID, noteID: UUID?) {
        self.tripID = tripID
        self.noteID = noteID
        _trips = Query(filter: #Predicate<Trip> { $0.id == tripID })
    }
    var body: some View {
        if let trip = trips.first {
            NoteEditorView(trip: trip, note: notes.first { $0.id == noteID })
        }
    }
}

/// Resolves a trip by id for sheets that receive only an identifier.
private struct TripLookup<Content: View>: View {
    @Query private var trips: [Trip]
    let content: (Trip) -> Content

    init(id: UUID, @ViewBuilder content: @escaping (Trip) -> Content) {
        _trips = Query(filter: #Predicate<Trip> { $0.id == id })
        self.content = content
    }

    var body: some View { if let trip = trips.first { content(trip) } }
}

private struct DayLookup<Content: View>: View {
    @Query private var days: [TripDay]
    let content: (TripDay) -> Content

    init(id: UUID, @ViewBuilder content: @escaping (TripDay) -> Content) {
        _days = Query(filter: #Predicate<TripDay> { $0.id == id })
        self.content = content
    }

    var body: some View { if let day = days.first { content(day) } }
}

/// Stand-in for screens not built yet. Replace one at a time; routes stay the same.
struct PlaceholderScreen: View {
    let title: String

    var body: some View {
        ZStack {
            Lugglyph.Palette.nightInk.ignoresSafeArea()
            Text(title)
                .font(Lugglyph.Typeface.pageTitle)
                .foregroundStyle(Lugglyph.Palette.paperCream)
        }
    }
}
