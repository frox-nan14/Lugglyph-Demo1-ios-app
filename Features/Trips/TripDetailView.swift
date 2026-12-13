import SwiftUI
import SwiftData
import PhotosUI

/// Trip Details: album header, overview, daily itinerary, notes and photos.
/// Dates live here (and in the itinerary), not on the home card.
struct TripDetailView: View {
    let tripID: UUID

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppRouter.self) private var router
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.lugglyphReduceMotion) private var reduceMotion
    @Query private var trips: [Trip]

    @State private var expandedDay: UUID?
    @State private var confirmDelete = false
    @State private var confirmComplete = false
    @State private var newNote = ""
    @State private var pickedPhotos: [PhotosPickerItem] = []
    @State private var viewedPhoto: TripPhoto?

    init(tripID: UUID) {
        self.tripID = tripID
        _trips = Query(filter: #Predicate<Trip> { $0.id == tripID })
    }

    private var repository: TripRepository { TripRepository(context: context) }

    var body: some View {
        Group {
            if let trip = trips.first {
                content(trip)
            } else {
                EmptyStateView(artwork: "lugglyph_illustration_empty_trips", title: "Trip not found",
                               message: "This trip may have been deleted.")
            }
        }
        .lugglyphScreen()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private func content(_ trip: Trip) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Lugglyph.Spacing.lg) {
                header(trip)
                overview(trip)
                itinerary(trip)
                notes(trip)
                photos(trip)
                if TripRules.canComplete(endDate: trip.endDate, isCompleted: trip.isCompleted) {
                    Button("Complete Trip") { confirmComplete = true }
                        .buttonStyle(LugglyphButtonStyle(kind: .accent))
                }
                if let tag = trip.availableTag {
                    Button { router.push(.tagDetail(tag.id)) } label: {
                        Label("View Travel Tag", systemImage: "tag")
                    }
                    .buttonStyle(LugglyphButtonStyle(kind: .quiet))
                }
            }
            .padding(.horizontal, Lugglyph.Spacing.md)
            .padding(.bottom, Lugglyph.Spacing.xxl)
        }
        .navigationTitle(trip.title)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Edit Trip", systemImage: "pencil") { router.sheet = .editTrip(trip.id) }
                    Button("Delete Trip", systemImage: "trash", role: .destructive) { confirmDelete = true }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .accessibilityLabel("Trip actions")
            }
        }
        .alert("Delete this trip?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) { delete(trip) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This trip and its associated data will be removed from this device.")
        }
        .alert("Complete this trip?", isPresented: $confirmComplete) {
            Button("Complete") { complete(trip) }
            Button("Not Yet", role: .cancel) {}
        } message: {
            Text("This trip counts toward your travel statistics. Travel tags are earned separately by checking in when you arrive.")
        }
        .fullScreenCover(item: $viewedPhoto) { photo in
            PhotoViewer(photo: photo) { remove(photo) }
        }
        .onChange(of: pickedPhotos) { _, items in
            guard !items.isEmpty else { return }
            Task { await importPhotos(items, into: trip) }
        }
    }

    // MARK: Sections

    private func header(_ trip: Trip) -> some View {
        ZStack(alignment: .topLeading) {
            if let artwork = trip.albumBaseAssetName {
                Image(artwork)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 230, alignment: .bottom)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 6) {
                StatusBadge(status: trip.status())
                Text(trip.title)
                    .font(Lugglyph.Typeface.pageTitle)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                Label(trip.destinationName, systemImage: "mappin.and.ellipse")
                    .font(Lugglyph.Typeface.supporting)
            }
            .foregroundStyle(Lugglyph.Palette.inkOnCard)
            .padding(Lugglyph.Spacing.lg)
        }
        .frame(maxWidth: .infinity, minHeight: 230, alignment: .topLeading)
        .background(trip.region.paperColor)
        .clipShape(RoundedRectangle(cornerRadius: Lugglyph.Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func overview(_ trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: Lugglyph.Spacing.sm) {
            Text("Trip Overview").font(Lugglyph.Typeface.section)
            overviewRow("calendar", "Dates", dateRange(trip))
            overviewRow("clock", "Duration", "\(trip.dayCount()) day\(trip.dayCount() == 1 ? "" : "s")")
            overviewRow("globe.asia.australia", "Region", trip.region.title)
        }
        .paperCard()
    }

    private func overviewRow(_ icon: String, _ label: String, _ value: String) -> some View {
        HStack(spacing: Lugglyph.Spacing.sm) {
            Image(systemName: icon).frame(width: 22).accessibilityHidden(true)
            Text(label).font(Lugglyph.Typeface.supporting).opacity(0.65)
            Spacer()
            Text(value).font(Lugglyph.Typeface.supporting)
        }
        .accessibilityElement(children: .combine)
    }

    private func itinerary(_ trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: Lugglyph.Spacing.xs) {
            Text("Daily Itinerary")
                .font(Lugglyph.Typeface.section)
                .foregroundStyle(Lugglyph.Palette.paperCream)
                .padding(.top, Lugglyph.Spacing.xs)
            ForEach(trip.days.sorted { $0.index < $1.index }) { day in
                dayRow(day)
            }
        }
    }

    private func dayRow(_ day: TripDay) -> some View {
        let isOpen = expandedDay == day.id
        let activities = repository.orderedActivities(of: day)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(reduceMotion ? .easeOut(duration: 0.18) : Lugglyph.Motion.standard) {
                    expandedDay = isOpen ? nil : day.id
                }
            } label: {
                HStack {
                    Text("Day \(day.index + 1)").font(Lugglyph.Typeface.bodyStrong)
                    Text(day.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                        .font(Lugglyph.Typeface.supporting).opacity(0.7)
                    Spacer()
                    Text("\(activities.count)").font(Lugglyph.Typeface.supporting).monospacedDigit()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .padding(.horizontal, Lugglyph.Spacing.md)
                .frame(minHeight: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(isOpen ? "Collapses the day" : "Expands the day")

            if isOpen {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(activities) { activity in
                        activityRow(activity)
                    }
                    Button {
                        router.sheet = .addActivity(dayID: day.id)
                    } label: {
                        Label("Add activity", systemImage: "plus")
                            .font(Lugglyph.Typeface.supporting)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Lugglyph.Palette.inkOnCard.opacity(0.1), in: Capsule())
                    }
                    .buttonStyle(PressScale())
                    .padding(Lugglyph.Spacing.sm)
                }
                .transition(.opacity)
            }
        }
        .foregroundStyle(Lugglyph.Palette.inkOnCard)
        .background(day.paperColor.swatch)
        .paperGrain(0.7)
        .clipShape(RoundedRectangle(cornerRadius: Lugglyph.Radius.md, style: .continuous))
    }

    private func activityRow(_ activity: TripActivity) -> some View {
        HStack(alignment: .top, spacing: Lugglyph.Spacing.sm) {
            Button {
                activity.isDone.toggle()
                try? context.save()
            } label: {
                Image(systemName: activity.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .frame(width: Lugglyph.Size.minTouch, height: Lugglyph.Size.minTouch)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(activity.isDone ? "Mark as not done" : "Mark as done")
            VStack(alignment: .leading, spacing: 2) {
                Text(activity.title)
                    .font(Lugglyph.Typeface.bodyStrong)
                    .strikethrough(activity.isDone)
                HStack(spacing: 6) {
                    Image(systemName: activity.displayIcon.systemImage)
                        .foregroundStyle(activity.appearance.color?.paperInk ?? Lugglyph.Palette.inkOnCard)
                        .accessibilityHidden(true)
                    if let time = activity.startTime { Text(time.formatted(date: .omitted, time: .shortened)) }
                    if !activity.placeName.isEmpty { Text(activity.placeName).lineLimit(1) }
                }
                .font(Lugglyph.Typeface.label)
                .opacity(0.7)
            }
            .padding(.vertical, 8)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .contextMenu {
            Button("Delete Activity", systemImage: "trash", role: .destructive) {
                try? repository.deleteActivity(activity)
            }
        }
    }

    private func notes(_ trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: Lugglyph.Spacing.sm) {
            Text("Notes").font(Lugglyph.Typeface.section)
            ForEach(trip.notes.sorted { $0.createdAt > $1.createdAt }) { note in
                Text(note.text)
                    .font(Lugglyph.Typeface.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contextMenu {
                        Button("Delete Note", systemImage: "trash", role: .destructive) {
                            context.delete(note)
                            try? context.save()
                        }
                    }
                Divider()
            }
            HStack {
                TextField("Write a note", text: $newNote, axis: .vertical)
                    .font(Lugglyph.Typeface.body)
                    .lineLimit(1...4)
                Button("Add") {
                    let text = newNote.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !text.isEmpty else { return }
                    do {
                        _ = try repository.addNote(text, to: trip)
                        newNote = ""
                    } catch {
                        toasts.show("Couldn't save the note", systemImage: "exclamationmark.triangle.fill")
                    }
                }
                .font(Lugglyph.Typeface.supporting)
                .disabled(newNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .tint(Lugglyph.Palette.inkOnCard)
        }
        .paperCard()
    }

    private func photos(_ trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: Lugglyph.Spacing.sm) {
            HStack {
                Text("Photos").font(Lugglyph.Typeface.section)
                Spacer()
                PhotosPicker(selection: $pickedPhotos, maxSelectionCount: 10, matching: .images) {
                    Label("Add", systemImage: "plus")
                        .font(Lugglyph.Typeface.supporting)
                        .padding(.horizontal, Lugglyph.Spacing.sm)
                        .frame(minHeight: 36)
                        .background(Lugglyph.Palette.inkOnCard.opacity(0.08), in: Capsule())
                }
                .tint(Lugglyph.Palette.inkOnCard)
            }
            if trip.photos.isEmpty {
                Text("Photos you add stay on this device.")
                    .font(Lugglyph.Typeface.supporting)
                    .opacity(0.65)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ForEach(trip.photos.sorted { $0.createdAt < $1.createdAt }) { photo in
                        Button { viewedPhoto = photo } label: {
                            StoredPhoto(fileName: photo.fileName)
                                .aspectRatio(1, contentMode: .fill)
                                .clipShape(RoundedRectangle(cornerRadius: Lugglyph.Radius.sm, style: .continuous))
                        }
                        .buttonStyle(PressScale())
                        .accessibilityLabel(photo.caption.isEmpty ? "Photo" : photo.caption)
                    }
                }
            }
        }
        .paperCard()
    }

    // MARK: Actions

    private func dateRange(_ trip: Trip) -> String {
        let start = min(trip.startDate, trip.endDate), end = max(trip.startDate, trip.endDate)
        return (start..<end).formatted(.interval.month(.abbreviated).day().year().locale(Locale(identifier: "en_US")))
    }

    private func delete(_ trip: Trip) {
        do {
            try repository.deleteTrip(trip)
            toasts.show("Trip deleted", systemImage: "trash.fill")
            dismiss()
        } catch {
            toasts.show("Couldn't delete the trip", systemImage: "exclamationmark.triangle.fill")
        }
    }

    private func complete(_ trip: Trip) {
        do {
            try repository.completeTrip(trip)
            toasts.show("Trip completed", systemImage: "checkmark.circle.fill")
        }
        catch { toasts.show("This trip can't be completed yet", systemImage: "exclamationmark.triangle.fill") }
    }

    private func importPhotos(_ items: [PhotosPickerItem], into trip: Trip) async {
        var added = 0
        for item in items {
            if let name = try? await PhotoStore.save(item), (try? repository.addPhoto(fileName: name, to: trip)) != nil {
                added += 1
            }
        }
        pickedPhotos = []
        if added > 0 { toasts.show("\(added) photo\(added == 1 ? "" : "s") added") }
    }

    private func remove(_ photo: TripPhoto) {
        try? repository.deletePhoto(photo)
        viewedPhoto = nil
    }
}

/// Loads a stored photo from Application Support off the main thread.
struct StoredPhoto: View {
    let fileName: String
    @State private var image: UIImage?

    var body: some View {
        Color(hex: 0xE4DED2)
            .overlay {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            }
            .clipped()
            .task(id: fileName) {
                guard let url = try? PhotoStore.url(for: fileName) else { return }
                image = await Task.detached { UIImage(contentsOfFile: url.path) }.value
            }
    }
}

struct PhotoViewer: View {
    let photo: TripPhoto
    var onDelete: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()
            StoredPhoto(fileName: photo.fileName)
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack {
                CircleIconButton(systemImage: "xmark", label: "Close") { dismiss() }
                Spacer()
                CircleIconButton(systemImage: "trash", label: "Delete photo") { confirmDelete = true }
            }
            .padding(Lugglyph.Spacing.md)
        }
        .alert("Delete this photo?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive, action: onDelete)
            Button("Cancel", role: .cancel) {}
        }
    }
}
