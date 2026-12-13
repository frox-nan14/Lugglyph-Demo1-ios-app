import SwiftUI
import SwiftData
import MapKit

extension TripDraft {
    init(trip: Trip) {
        let location = DestinationCatalog.shared.location(forID: trip.locationID)
        let city = trip.destinationName.components(separatedBy: ",").first?.trimmingCharacters(in: .whitespaces)
        self.init(title: trip.title == city ? "" : trip.title, destinationName: trip.destinationName,
                  countryOrRegion: trip.countryOrRegion ?? location?.region ?? "",
                  countryCode: trip.countryCode, locationID: trip.locationID,
                  latitude: trip.latitude, longitude: trip.longitude,
                  region: trip.region, artworkID: trip.artworkID, theme: trip.theme,
                  startDate: trip.startDate, endDate: trip.endDate)
    }
}

/// Create Trip and Edit Trip. The user picks an album base (continent or ocean)
/// and writes the destination; dates are kept for the itinerary but never shown on the card.
struct TripEditorSheet: View {
    /// Nil creates a new trip.
    var trip: Trip?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(ProStore.self) private var pro
    @Environment(AppRouter.self) private var router
    @Environment(ToastCenter.self) private var toasts

    @State private var draft = TripDraft()
    @State private var errors: [TripRules.ValidationError] = []
    @State private var removedDayError: String?
    @State private var confirmDiscard = false
    @State private var confirmDelete = false
    @State private var initial = TripDraft()
    @State private var showDestinationSuggestions = false
    @State private var destinationSearch = TripDestinationSearch()
    @State private var selectedDestinationName: String?
    @State private var destinationError: String?
    @State private var resolvingDestination = false

    private var isEditing: Bool { trip != nil }
    private var isDirty: Bool { draft != initial }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Lugglyph.Spacing.xl) {
                    VStack(alignment: .trailing, spacing: 4) {
                        LugglyphField(label: "Trip name (optional)",
                                    prompt: draft.destinationTitle.isEmpty ? "Uses the destination by default" : draft.destinationTitle,
                                    text: $draft.title, error: message(for: [.titleTooLong]), limit: TripRules.maxTitleLength)
                        Text("\(draft.title.count)/\(TripRules.maxTitleLength)")
                            .font(Lugglyph.Typeface.label)
                            .foregroundStyle(Lugglyph.Palette.textSecondary)
                    }
                    VStack(alignment: .leading, spacing: Lugglyph.Spacing.xs) {
                        LugglyphField(label: "Destination", prompt: "City, park or place", text: $draft.destinationName,
                                    error: destinationError ?? message(for: [.emptyDestination]), onFocus: {
                                        showDestinationSuggestions = true
                                        destinationSearch.update(draft.destinationName)
                                    }, onBlur: {
                                        showDestinationSuggestions = false
                                    })
                        destinationHint
                        destinationSuggestions
                    }
                    if !draft.countryOrRegion.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            sectionLabel("Country or region")
                            Text(draft.countryOrRegion).font(Lugglyph.Typeface.body)
                        }
                    }
                    if !showDestinationSuggestions {
                        TripCardPreview(draft: draft)
                            .frame(maxWidth: 240)
                            .frame(maxWidth: .infinity)
                    }

                    regionPicker
                    datePickers
                    if !errors.isEmpty {
                        Text("Please check the highlighted \(errors.count == 1 ? "field" : "fields").")
                            .font(Lugglyph.Typeface.label)
                            .foregroundStyle(Color(hex: 0xFF8A80))
                    }
                    if isEditing {
                        deleteAction
                    }
                }
                .padding(Lugglyph.Spacing.xl)
            }
            .scrollDismissesKeyboard(.interactively)
            .lugglyphScreen()
            .navigationTitle(isEditing ? "Edit Trip" : "New Trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { if isDirty { confirmDiscard = true } else { dismiss() } }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isEditing ? "Save" : "Create", action: submit)
                        .fontWeight(.semibold)
                        .disabled(resolvingDestination)
                }
            }
        }
        .interactiveDismissDisabled(isDirty)
        .onAppear {
            if let trip { draft = TripDraft(trip: trip) }
            initial = draft
            selectedDestinationName = trip?.destinationName
        }
        .onChange(of: draft.destinationName) { _, value in
            updateDestination(value)
        }
        .confirmationDialog("Discard changes?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Discard Changes", role: .destructive) { dismiss() }
            Button("Keep Editing", role: .cancel) {}
        }
        .alert("Delete “\(trip?.title ?? "Trip")”?", isPresented: $confirmDelete) {
            Button("Delete Trip", role: .destructive) { deleteTrip() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(deleteMessage)
        }
    }

    // MARK: Sections

    private var regionPicker: some View {
        VStack(alignment: .leading, spacing: Lugglyph.Spacing.sm) {
            sectionLabel("Album base")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Lugglyph.Spacing.sm) {
                    ForEach(TripRegion.allCases) { region in
                        let isOn = draft.region == region
                        Button {
                            withAnimation(Lugglyph.Motion.snappy) { draft.region = region }
                        } label: {
                            VStack(spacing: 6) {
                                Image(region.albumBaseAssetName)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 84)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .inset(by: 1)
                                            .stroke(Lugglyph.Palette.butterYellow, lineWidth: isOn ? 3 : 0)
                                    }
                                Text(region.title)
                                    .font(Lugglyph.Typeface.label)
                                    .foregroundStyle(isOn ? Lugglyph.Palette.paperCream : Lugglyph.Palette.textSecondary)
                            }
                        }
                        .buttonStyle(PressScale())
                        .accessibilityLabel(region.title)
                        .accessibilityAddTraits(isOn ? [.isSelected] : [])
                    }
                }
                .padding(.horizontal, Lugglyph.Spacing.xl)
            }
            .padding(.horizontal, -Lugglyph.Spacing.xl)
        }
    }

    private var datePickers: some View {
        VStack(alignment: .leading, spacing: Lugglyph.Spacing.sm) {
            sectionLabel("Dates")
            VStack(spacing: 0) {
                DatePicker("Start date", selection: $draft.startDate, displayedComponents: .date)
                    .padding(.horizontal, Lugglyph.Spacing.md)
                    .frame(minHeight: 52)
                Divider().overlay(Lugglyph.Palette.paperCream.opacity(0.08))
                DatePicker("End date", selection: $draft.endDate, in: draft.startDate..., displayedComponents: .date)
                    .padding(.horizontal, Lugglyph.Spacing.md)
                    .frame(minHeight: 52)
            }
            .font(Lugglyph.Typeface.body)
            .foregroundStyle(Lugglyph.Palette.paperCream)
            .raisedGroup(radius: Lugglyph.Radius.md)
            .onChange(of: draft.startDate) { _, start in
                if draft.endDate < start { draft.endDate = start }
                removedDayError = nil
            }
            .onChange(of: draft.endDate) { _, _ in removedDayError = nil }
            if let text = removedDayError ?? message(for: [.endBeforeStart, .tripTooLong]) {
                Text(text).font(Lugglyph.Typeface.label).foregroundStyle(Color(hex: 0xFF8A80))
            }
            if removedDayError == nil {
                let duration = TripRules.dayCount(from: draft.startDate, to: draft.endDate)
                Text("\(duration) day\(duration == 1 ? "" : "s") · days are created automatically (max \(TripRules.maxTripDays))")
                    .font(Lugglyph.Typeface.label)
                    .foregroundStyle(Lugglyph.Palette.textSecondary)
            }
        }
    }

    private var destinationHint: some View {
        Group {
            if let latitude = draft.latitude, let longitude = draft.longitude {
                Text("On your Travel Globe · \(String(format: "%.2f° %@, %.2f° %@", abs(latitude), latitude >= 0 ? "N" : "S", abs(longitude), longitude >= 0 ? "E" : "W"))")
                    .foregroundStyle(Color.green)
            } else if !draft.trimmedDestination.isEmpty {
                Text("No map pin yet. Choose a destination suggestion to add one. This trip still counts toward your travel statistics.")
                    .foregroundStyle(Lugglyph.Palette.textSecondary)
            } else {
                Text("Search for a city or region and select a suggestion. Saved suggestions also work offline.")
                    .foregroundStyle(Lugglyph.Palette.textSecondary)
            }
        }
        .font(Lugglyph.Typeface.label)
        .padding(.horizontal, 2)
    }

    private var destinationSuggestions: some View {
        let suggestions = DestinationCatalog.shared.search(draft.destinationName)
            .filter { $0.id != draft.locationID }
        return Group {
            if showDestinationSuggestions && (!suggestions.isEmpty || !destinationSearch.results.isEmpty) {
                VStack(spacing: 0) {
                    ForEach(suggestions) { location in
                        Button {
                            selectDestination(location)
                        } label: {
                            HStack(spacing: Lugglyph.Spacing.sm) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(location.name)
                                        .foregroundStyle(Lugglyph.Palette.paperCream)
                                    Text(location.region)
                                        .font(Lugglyph.Typeface.label)
                                        .foregroundStyle(Lugglyph.Palette.textSecondary)
                                }
                                Spacer()
                                if let iataCode = location.iataCode {
                                    Text(iataCode)
                                        .font(Lugglyph.Typeface.label)
                                        .foregroundStyle(Lugglyph.Palette.textSecondary)
                                }
                            }
                            .padding(.horizontal, Lugglyph.Spacing.md)
                            .frame(minHeight: 56)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if location.id != suggestions.last?.id {
                            Divider().overlay(Lugglyph.Palette.paperCream.opacity(0.08))
                        }
                    }
                    ForEach(Array(destinationSearch.results.enumerated()), id: \.offset) { _, result in
                        Button { resolveDestination(result) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(result.title).foregroundStyle(Lugglyph.Palette.paperCream)
                                Text(result.subtitle).font(Lugglyph.Typeface.label)
                                    .foregroundStyle(Lugglyph.Palette.textSecondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                            .padding(.horizontal, Lugglyph.Spacing.md)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(resolvingDestination)
                    }
                }
                .background(Lugglyph.Palette.surfaceRaised, in: RoundedRectangle(cornerRadius: Lugglyph.Radius.md))
            }
        }
    }

    private var deleteAction: some View {
        VStack(spacing: Lugglyph.Spacing.xs) {
            Divider().overlay(Lugglyph.Palette.paperCream.opacity(0.08))
            Button(role: .destructive) { confirmDelete = true } label: {
                Label("Delete Trip", systemImage: "trash")
                    .frame(maxWidth: .infinity, minHeight: Lugglyph.Size.minTouch)
            }
            .buttonStyle(.bordered)
            .tint(Color(hex: 0xFF8A80))
            Text("Removes this trip and its associated data.")
                .font(Lugglyph.Typeface.label)
                .foregroundStyle(Lugglyph.Palette.textSecondary)
                .multilineTextAlignment(.center)
        }
    }

    private var deleteMessage: String {
        guard let trip else { return "" }
        var parts = ["its itinerary", "notes"]
        if !trip.photos.isEmpty {
            parts.append("\(trip.photos.count) photo\(trip.photos.count == 1 ? "" : "s")")
        }
        let tagNotice = trip.visitedTagCity == nil ? "" : " The city’s tag is removed only if no checked-in trips remain there."
        return "This removes the trip, \(parts.joined(separator: ", ")) from this iPhone.\(tagNotice) This can’t be undone."
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(Lugglyph.Typeface.label)
            .tracking(1)
            .foregroundStyle(Lugglyph.Palette.textSecondary)
    }

    // MARK: Actions

    private func message(for cases: [TripRules.ValidationError]) -> String? {
        guard let error = errors.first(where: cases.contains) else { return nil }
        switch error {
        case .titleTooLong: return "Keep the name under \(TripRules.maxTitleLength) characters."
        case .emptyDestination: return "Add a destination."
        case .emptyRegion: return "Add a country or region."
        case .endBeforeStart: return "End date must be on or after the start date."
        case .tripTooLong: return "Trips can be up to \(TripRules.maxTripDays) days long."
        }
    }

    private func updateDestination(_ value: String) {
        guard value != selectedDestinationName else { return }
        selectedDestinationName = nil
        draft.locationID = nil
        draft.countryOrRegion = ""
        draft.countryCode = nil
        draft.latitude = nil
        draft.longitude = nil
        destinationError = nil
        destinationSearch.update(value)
        showDestinationSuggestions = true
    }

    private func selectDestination(_ location: DestinationLocation, region: TripRegion? = nil) {
        selectedDestinationName = location.name
        draft.destinationName = location.name
        draft.countryOrRegion = location.region
        draft.locationID = location.id
        draft.countryCode = location.countryCode.isEmpty ? nil : location.countryCode
        draft.latitude = location.latitude
        draft.longitude = location.longitude
        if let region = region ?? DestinationRegion.match(countryCode: location.countryCode) { draft.region = region }
        destinationError = nil
        destinationSearch.cancel()
        showDestinationSuggestions = false
    }

    private func resolveDestination(_ result: MKLocalSearchCompletion) {
        let query = draft.destinationName
        resolvingDestination = true
        Task {
            defer { resolvingDestination = false }
            if let (location, region) = try? await destinationSearch.resolve(result) {
                guard draft.destinationName == query else { return }
                selectDestination(location, region: region)
            } else if draft.destinationName == query {
                destinationError = "Choose a city or region rather than a street address. Try a saved suggestion if search is unavailable."
            }
        }
    }

    private func submit() {
        guard draft.destinationName == selectedDestinationName else {
            destinationError = "Select a destination from the search suggestions."
            showDestinationSuggestions = true
            return
        }
        errors = draft.validate(preservingTitle: trip?.title)
        if let trip {
            let lostDays = TripRepository(context: context).daysLost(in: trip, by: draft)
            if errors.isEmpty, let first = lostDays.first {
                let remaining = lostDays.count - 1
                let suffix = remaining == 0 ? "" : " and \(remaining) more"
                removedDayError = "Day \(first.index + 1)\(suffix) still has activities. Move or remove them before shortening the trip."
            } else {
                removedDayError = nil
            }
        }
        guard errors.isEmpty, removedDayError == nil else { return }
        save()
    }

    private func deleteTrip() {
        guard let trip else { return }
        do {
            try TripRepository(context: context).deleteTrip(trip)
            toasts.show("Trip deleted")
            dismiss()
        } catch {
            toasts.show("Couldn't delete the trip", systemImage: "exclamationmark.triangle.fill")
        }
    }

    private func save() {
        let repository = TripRepository(context: context)
        do {
            if let trip {
                try repository.updateTrip(trip, with: draft)
                toasts.show("Trip updated")
            } else {
                try repository.createTrip(draft, isPro: pro.isPro)
                toasts.show("Trip created")
            }
            dismiss()
        } catch TripError.freeLimitReached {
            dismiss()
            router.sheet = .paywall
        } catch TripError.invalid(let found) {
            errors = found
        } catch {
            toasts.show("Couldn't save the trip", systemImage: "exclamationmark.triangle.fill")
        }
    }
}

extension CardTheme {
    var title: String {
        switch self {
        case .skyBlue: "Sky Blue"
        case .softPink: "Soft Pink"
        case .travelGreen: "Travel Green"
        case .warmCoffee: "Warm Coffee"
        case .butterYellow: "Butter Yellow"
        }
    }
}

/// Live preview of the card while the form is edited.
private struct TripCardPreview: View {
    let draft: TripDraft

    var body: some View {
        GeometryReader { proxy in
            let unit = proxy.size.width / 345
            ZStack(alignment: .topLeading) {
                Image(draft.region.albumBaseAssetName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width * 1200 / 1152, height: proxy.size.height * 1200 / 1152)
                    .frame(width: proxy.size.width, height: proxy.size.height)
                Text(draft.displayTitle.isEmpty ? "Trip name" : draft.displayTitle)
                    .font(.custom("Poppins-SemiBold", size: 30 * unit))
                    .foregroundStyle(Lugglyph.Palette.inkOnCard.opacity(draft.displayTitle.isEmpty ? 0.4 : 1))
                    .lineLimit(2)
                    .padding(.horizontal, 23 * unit)
                    .padding(.top, 64 * unit)
            }
            .clipShape(RoundedRectangle(cornerRadius: 27 * unit, style: .continuous))
        }
        .aspectRatio(TripCard.plateAspect, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
