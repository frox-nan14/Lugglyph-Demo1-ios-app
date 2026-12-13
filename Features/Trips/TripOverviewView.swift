import SwiftUI
import SwiftData

struct TripOverviewView: View {
    let tripID: UUID

    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Environment(ProStore.self) private var pro
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.openURL) private var openURL
    @Query private var trips: [Trip]
    @Query private var savedTags: [TravelTag]
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var expandedDay: UUID?
    @State private var confirmDelete = false
    @State private var showCompleteSheet = false
    @State private var createdTag: TravelTag?
    @State private var checkInTask: Task<Void, Never>?
    @State private var checkInNotice: CheckInNotice?
    @State private var checkInChoice: CheckInChoice?

    private struct CheckInChoice {
        let city: TagCity
        let latitude: Double
        let longitude: Double
    }

    private enum CheckInNotice: String, Identifiable {
        case noArtwork = "No travel tag here"
        case visitRecorded = "Tag already collected"
        case denied = "Location access is off"
        case locationFailed = "Couldn’t get your location"
        case saveFailed = "Couldn’t save your travel tag"

        var id: Self { self }
        var offersSettings: Bool { self == .denied || self == .locationFailed }
        var message: String {
            switch self {
            case .noArtwork: "There’s no official luggage tag near your current location."
            case .visitRecorded: "Visit recorded. Your visits to this city increased by one."
            case .denied: "Allow Lugglyph to use your location while using the app, then try again."
            case .locationFailed: "Check that Location Services is on and try again."
            case .saveFailed: "Your trip hasn’t changed. Please try checking in again."
            }
        }
    }

    init(tripID: UUID) {
        self.tripID = tripID
        _trips = Query(filter: #Predicate<Trip> { $0.id == tripID })
    }

    var body: some View {
        Group {
            if let trip = trips.first {
                content(trip)
            } else {
                EmptyStateView(artwork: "lugglyph_illustration_empty_trips", title: "Trip Details",
                               message: "This trip may have been deleted.")
            }
        }
        .lugglyphScreen()
        .navigationTitle("Trip Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private func content(_ trip: Trip) -> some View {
        let days = trip.days.sorted { $0.index < $1.index }
        let today = days.first { Calendar.current.isDateInToday($0.date) }
        return ScrollView {
            VStack(alignment: .leading, spacing: Lugglyph.Spacing.md) {
                TripCard(trip: trip, showsArrow: false)
                statusStrip(trip)
                overview(trip)
                rowLayout {
                    Text("Daily Itinerary").font(Lugglyph.Typeface.section)
                    if !typeSize.isAccessibilitySize { Spacer() }
                    Button("Full Itinerary") { router.push(.itinerary(trip.id)) }
                        .font(Lugglyph.Typeface.supporting)
                        .foregroundStyle(Lugglyph.Palette.butterYellow)
                }
                .padding(.horizontal, 2)
                ForEach(days) { day in
                    TripDayAccordion(day: day,
                                     activities: TripRepository(context: context).orderedActivities(of: day),
                                     isExpanded: expandedDay == day.id,
                                     isToday: today?.id == day.id) {
                        withAnimation(Lugglyph.Motion.standard) {
                            expandedDay = expandedDay == day.id ? nil : day.id
                        }
                    }
                }
                notesCard(trip)
                photosCard(trip)
                if trip.tag == nil && trip.visitedTagCity == nil {
                    Button { checkIn(trip) } label: {
                        if checkInTask != nil {
                            ProgressView().accessibilityLabel("Checking location")
                        } else {
                            Label("Check In for Travel Tag", systemImage: "location")
                        }
                    }
                    .buttonStyle(LugglyphButtonStyle(kind: .accent))
                    .disabled(checkInTask != nil)
                    Text("Check in when you arrive to collect an official tag, where available.")
                        .font(Lugglyph.Typeface.supporting)
                        .foregroundStyle(Lugglyph.Palette.textSecondary)
                }
                if let tag = collectedTag(for: trip) {
                    Button { router.push(.tagDetail(tag.id)) } label: {
                        Label("View Travel Tag", systemImage: "ticket")
                    }
                    .buttonStyle(LugglyphButtonStyle(kind: .accent))
                }
                if !trip.isCompleted {
                    Button { showCompleteSheet = true } label: {
                        if typeSize.isAccessibilitySize { Text("Complete Trip") }
                        else { Label("Mark as Completed", systemImage: "checkmark.circle") }
                    }
                    .buttonStyle(LugglyphButtonStyle(kind: .accent))
                }
            }
            .padding(.horizontal, Lugglyph.Spacing.md)
            .padding(.top, Lugglyph.Spacing.sm)
            .padding(.bottom, Lugglyph.Spacing.xxl)
        }
        .scrollIndicators(.hidden)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Edit Trip", systemImage: "pencil") { router.sheet = .editTrip(trip.id) }
                    if let tag = collectedTag(for: trip), tag.officialArtworkOptions.count > 1 {
                        Button("Choose Official Artwork", systemImage: "photo.on.rectangle") { router.sheet = .selectTagArtwork(tag.id) }
                    }
                    if trip.visitedTagCity != nil || (trip.latitude != nil && trip.longitude != nil) {
                        Button("Show on Travel Globe", systemImage: "globe.americas.fill") { router.showGlobe(tripID: trip.id) }
                    }
                    if let tag = collectedTag(for: trip) {
                        Button("View Travel Tag", systemImage: "ticket") { router.push(.tagDetail(tag.id)) }
                    }
                    if !trip.isCompleted {
                        Button("Mark as Completed", systemImage: "checkmark.circle") { showCompleteSheet = true }
                    }
                    Button("Delete Trip", systemImage: "trash", role: .destructive) { confirmDelete = true }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .accessibilityLabel("Trip options")
            }
        }
        .alert("Delete “\(trip.title)”?", isPresented: $confirmDelete) {
            Button("Delete Trip", role: .destructive) { delete(trip) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(deleteMessage(trip))
        }
        .sheet(isPresented: $showCompleteSheet) {
            CompleteTripSheet(trip: trip)
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(Lugglyph.Radius.card)
                .presentationBackground(Lugglyph.Palette.nightInk)
        }
        .alert(item: $checkInNotice) { notice in
            if notice.offersSettings {
                Alert(title: Text(notice.rawValue), message: Text(notice.message),
                      primaryButton: .default(Text("Open Settings")) {
                          if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                      }, secondaryButton: .cancel())
            } else {
                Alert(title: Text(notice.rawValue), message: Text(notice.message), dismissButton: .default(Text("OK")))
            }
        }
        .confirmationDialog("Choose Official Artwork", isPresented: Binding(
            get: { checkInChoice != nil },
            set: { if !$0 { checkInChoice = nil } }
        ), titleVisibility: .visible, presenting: checkInChoice) { choice in
            ForEach(choice.city.artworkOptions) { artwork in
                Button(artwork.isPro ? "\(artwork.themeTitle) · Pro" : artwork.themeTitle) {
                    saveCheckIn(trip, latitude: choice.latitude, longitude: choice.longitude, preferred: artwork)
                }
            }
        }
        .fullScreenCover(item: $createdTag) { TagCreatedView(tag: $0) }
        .onDisappear { checkInTask?.cancel() }
        .onAppear {
            if expandedDay == nil, trip.status() == .ongoing { expandedDay = today?.id }
        }
    }

    private func collectedTag(for trip: Trip) -> TravelTag? {
        guard let code = trip.visitedTagCity?.code else { return nil }
        return TravelTag.collected(in: savedTags).first { $0.availableArtwork?.city.code == code }
    }

    private func checkIn(_ trip: Trip) {
        guard trip.tag == nil, trip.visitedTagCity == nil, checkInTask == nil else { return }
        checkInTask = Task {
            defer { checkInTask = nil }
            do {
                let location = try await TravelTagLocation().locate()
                try Task.checkCancellation()
                guard trip.tag == nil, trip.visitedTagCity == nil else { return }
                if pro.isPro, let city = TagCity.nearest(latitude: location.latitude, longitude: location.longitude),
                   city.artworkOptions.count > 1, !savedTags.contains(where: { $0.availableArtwork?.city.code == city.code }) {
                    checkInChoice = CheckInChoice(city: city, latitude: location.latitude, longitude: location.longitude)
                } else {
                    saveCheckIn(trip, latitude: location.latitude, longitude: location.longitude)
                }
            } catch is CancellationError {
                return
            } catch TravelTagLocation.Failure.notAuthorized {
                checkInNotice = .denied
            } catch TravelTagLocation.Failure.unavailable {
                checkInNotice = .locationFailed
            } catch {
                checkInNotice = .saveFailed
            }
        }
    }

    private func saveCheckIn(_ trip: Trip, latitude: Double, longitude: Double, preferred: TagArtwork? = nil) {
        do {
            switch try TripRepository(context: context).checkIn(trip, latitude: latitude, longitude: longitude,
                                                                preferredArtwork: preferred, isProMember: pro.isPro) {
            case .collected(let tag): createdTag = tag
            case .visitRecorded: checkInNotice = .visitRecorded
            case nil: checkInNotice = .noArtwork
            }
        } catch {
            checkInNotice = .saveFailed
        }
    }

    private func statusStrip(_ trip: Trip) -> some View {
        let now = Calendar.current.startOfDay(for: .now)
        let start = Calendar.current.startOfDay(for: trip.startDate)
        let end = Calendar.current.startOfDay(for: trip.endDate)
        let daysUntil = Calendar.current.dateComponents([.day], from: now, to: start).day ?? 0
        let dayNumber = TripRules.dayCount(from: trip.startDate, to: min(.now, trip.endDate))
        let title: String
        let detail: String
        let icon: String
        if trip.isCompleted {
            title = "Completed"
            detail = trip.visitedTagCity != nil
                ? "Travel tag added to your Collection"
                : "Trip completed · Included in your travel statistics"
            icon = trip.visitedTagCity != nil ? "ticket" : "checkmark.circle"
        } else if start > now {
            title = daysUntil == 1 ? "Starts tomorrow" : "Starts in \(daysUntil) days"
            detail = trip.startDate.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
            icon = "airplane"
        } else if end < now {
            title = "Ended \(trip.endDate.formatted(.dateTime.month(.abbreviated).day()))"
            detail = "Ready to mark as completed"
            icon = "sparkles"
        } else {
            title = "Day \(max(1, dayNumber)) of \(trip.dayCount())"
            detail = "Trip in progress · Today’s plans are highlighted"
            icon = "sparkles"
        }
        return HStack(spacing: Lugglyph.Spacing.sm) {
            Image(systemName: icon)
                .foregroundStyle(Lugglyph.Palette.butterYellow)
                .frame(width: 36, height: 36)
                .background(Lugglyph.Palette.butterYellow.opacity(0.15), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Lugglyph.Typeface.bodyStrong)
                Text(detail).font(Lugglyph.Typeface.label).foregroundStyle(Lugglyph.Palette.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(Lugglyph.Spacing.md)
        .background(Lugglyph.Palette.surfaceRaised, in: RoundedRectangle(cornerRadius: 20))
    }

    private var rowLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Lugglyph.Spacing.sm))
            : AnyLayout(HStackLayout(spacing: Lugglyph.Spacing.sm))
    }

    private func overview(_ trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: Lugglyph.Spacing.md) {
            rowLayout {
                Text("Trip Overview").font(Lugglyph.Typeface.section)
                if !typeSize.isAccessibilitySize { Spacer() }
                Button("Edit", systemImage: "pencil") { router.sheet = .editTrip(trip.id) }
                    .font(Lugglyph.Typeface.supporting)
            }
            let columns = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Lugglyph.Spacing.sm))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
            columns {
                overviewStat("calendar", dateRange(trip), "Dates")
                Divider().overlay(Lugglyph.Palette.inkOnCard.opacity(0.12))
                overviewStat("mappin", trip.destinationName, "Destination")
                Divider().overlay(Lugglyph.Palette.inkOnCard.opacity(0.12))
                overviewStat("clock", TripRules.dayCountLabel(trip.dayCount()), "Duration")
            }
        }
        .paperCard()
    }

    private func overviewStat(_ icon: String, _ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Image(systemName: icon).font(.system(size: 17))
            Text(value).font(Lugglyph.Typeface.supporting).lineLimit(typeSize.isAccessibilitySize ? nil : 2)
            Text(label).font(Lugglyph.Typeface.label).opacity(0.65)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Lugglyph.Spacing.xs)
    }

    private func notesCard(_ trip: Trip) -> some View {
        let notes = trip.notes.sorted { $0.createdAt > $1.createdAt }
        return Button {
            router.push(.notes(trip.id))
        } label: {
            HStack(spacing: Lugglyph.Spacing.md) {
                Image(systemName: "book")
                    .font(.system(size: 25))
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text("Travel Notes").font(Lugglyph.Typeface.section)
                        if !notes.isEmpty { Text("\(notes.count)").font(Lugglyph.Typeface.label).padding(.horizontal, 7).background(Lugglyph.Palette.inkOnCard.opacity(0.08), in: Capsule()) }
                    }
                    Text(notes.first?.title ?? "Capture ideas, highlights and memories from your trip.")
                        .font(Lugglyph.Typeface.supporting)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
            }
            .foregroundStyle(Lugglyph.Palette.inkOnCard)
            .padding(Lugglyph.Spacing.md)
            .background(Lugglyph.Palette.paperCream, in: RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(PressScale())
    }

    private func photosCard(_ trip: Trip) -> some View {
        let photos = trip.photos.sorted { $0.createdAt < $1.createdAt }
        return Button {
            router.push(.photos(trip.id))
        } label: {
            VStack(alignment: .leading, spacing: Lugglyph.Spacing.sm) {
                HStack {
                    Image(systemName: "photo.on.rectangle")
                    Text("Photos").font(Lugglyph.Typeface.section)
                    Spacer()
                    Text("\(photos.count) \(photos.count == 1 ? "Photo" : "Photos")")
                        .font(Lugglyph.Typeface.supporting)
                    Image(systemName: "chevron.right")
                }
                if photos.isEmpty {
                    Label("No photos yet — add the moments you want to keep.", systemImage: "photo")
                        .font(Lugglyph.Typeface.supporting)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Lugglyph.Spacing.sm)
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Lugglyph.Palette.inkOnCard.opacity(0.2), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])))
                } else {
                    HStack(spacing: 4) {
                        ForEach(photos.prefix(5)) { photo in
                            StoredPhoto(fileName: photo.fileName)
                                .aspectRatio(1, contentMode: .fill)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }
            }
            .foregroundStyle(Lugglyph.Palette.inkOnCard)
            .padding(Lugglyph.Spacing.md)
            .background(Lugglyph.Palette.paperCream, in: RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(PressScale())
    }

    private func dateRange(_ trip: Trip) -> String {
        trip.startDate.formatted(.dateTime.month(.abbreviated).day())
            + " – "
            + trip.endDate.formatted(.dateTime.month(.abbreviated).day())
    }

    private func deleteMessage(_ trip: Trip) -> String {
        var parts = ["its itinerary", "notes"]
        if !trip.photos.isEmpty { parts.append("\(trip.photos.count) photo\(trip.photos.count == 1 ? "" : "s")") }
        let tagNotice = trip.visitedTagCity == nil ? "" : " The city’s tag is removed only if no checked-in trips remain there."
        return "This removes the trip, \(parts.joined(separator: ", ")) from this iPhone.\(tagNotice) This can’t be undone."
    }

    private func delete(_ trip: Trip) {
        do {
            try TripRepository(context: context).deleteTrip(trip)
            toasts.show("Trip deleted")
            router.pop()
        } catch {
            toasts.show("Couldn't delete the trip", systemImage: "exclamationmark.triangle.fill")
        }
    }
}

struct CompleteTripSheet: View {
    let trip: Trip
    @Environment(\.dynamicTypeSize) private var typeSize

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(ToastCenter.self) private var toasts
    private var isEarly: Bool { Calendar.current.startOfDay(for: .now) < Calendar.current.startOfDay(for: trip.endDate) }

    var body: some View {
        ScrollView {
            confirmationContent
                .padding(Lugglyph.Spacing.xl)
                .frame(maxWidth: .infinity)
        }
        .background(Lugglyph.Palette.nightInk)
    }

    private var confirmationContent: some View {
        VStack(spacing: Lugglyph.Spacing.md) {
            Text("Mark “\(trip.title)” as completed?")
                .font(Lugglyph.Typeface.section)
                .foregroundStyle(Lugglyph.Palette.paperCream)
                .multilineTextAlignment(.center)
            Text("This trip counts toward your travel statistics. Travel tags are earned by checking in when you arrive, where official artwork is available. You can still edit notes and photos.")
                .font(Lugglyph.Typeface.supporting)
                .foregroundStyle(Lugglyph.Palette.textSecondary)
                .multilineTextAlignment(.center)
            if isEarly {
                Text("This trip is scheduled until \(trip.endDate.formatted(.dateTime.month(.wide).day().year())). You can still complete it now.")
                    .font(Lugglyph.Typeface.label)
                    .foregroundStyle(Lugglyph.Palette.butterYellow)
                    .padding(Lugglyph.Spacing.sm)
                    .background(Lugglyph.Palette.butterYellow.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
            }
            Button(action: complete) {
                if typeSize.isAccessibilitySize { Text("Complete Trip") }
                else { Label("Mark as Completed", systemImage: "checkmark.circle") }
            }
            .buttonStyle(LugglyphButtonStyle(kind: .accent))
            Button("Not Yet") { dismiss() }
                .buttonStyle(LugglyphButtonStyle(kind: .quiet))
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func complete() {
        do {
            try TripRepository(context: context).completeTrip(trip)
            dismiss()
            toasts.show("Trip completed", systemImage: "checkmark.circle.fill")
        } catch {
            toasts.show("This trip can't be completed yet", systemImage: "exclamationmark.triangle.fill")
        }
    }
}
