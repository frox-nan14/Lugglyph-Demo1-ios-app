import SwiftUI
import SwiftData
import PhotosUI

struct TripPhotosView: View {
    let trip: Trip

    @Environment(\.modelContext) private var context
    @Environment(ToastCenter.self) private var toasts
    @State private var pickedPhotos: [PhotosPickerItem] = []
    @State private var viewedPhoto: TripPhoto?
    @State private var photoAccessReason: PhotoAccessReason?

    private var photos: [TripPhoto] { trip.photos.sorted { $0.createdAt < $1.createdAt } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Lugglyph.Spacing.md) {
                if photos.isEmpty {
                    VStack(spacing: Lugglyph.Spacing.md) {
                        Image(systemName: "photo")
                            .font(.system(size: 56, weight: .light))
                            .foregroundStyle(Lugglyph.Palette.textSecondary)
                            .accessibilityHidden(true)
                        Text("No photos yet")
                            .font(Lugglyph.Typeface.section)
                            .foregroundStyle(Lugglyph.Palette.paperCream)
                        Text("Add photos from your library to keep this trip’s best moments together.")
                            .font(Lugglyph.Typeface.body)
                            .foregroundStyle(Lugglyph.Palette.textSecondary)
                            .multilineTextAlignment(.center)
                        addPhotosButton(title: "Add Photos", symbol: "photo.badge.plus")
                            .padding(.top, Lugglyph.Spacing.xs)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, Lugglyph.Spacing.xxl)
                } else {
                    Text("\(photos.count) \(photos.count == 1 ? "photo" : "photos") · Stored on this iPhone")
                        .font(Lugglyph.Typeface.supporting)
                        .foregroundStyle(Lugglyph.Palette.textSecondary)
                        .padding(.horizontal, 2)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                        addPhotosButton(title: "Add Photos", symbol: "photo.badge.plus")
                            .aspectRatio(1, contentMode: .fit)
                        ForEach(Array(photos.enumerated()), id: \.element.id) { index, photo in
                            Button { viewedPhoto = photo } label: {
                                StoredPhoto(fileName: photo.fileName)
                                    .aspectRatio(1, contentMode: .fill)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                            .buttonStyle(PressScale())
                            .accessibilityLabel("Open photo \(index + 1) of \(photos.count)")
                        }
                    }
                }
            }
            .padding(.horizontal, Lugglyph.Spacing.md)
            .padding(.top, Lugglyph.Spacing.md)
            .padding(.bottom, Lugglyph.Spacing.xxl)
        }
        .scrollIndicators(.hidden)
        .lugglyphScreen()
        .navigationTitle("Photos")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                PhotosPicker(selection: $pickedPhotos, matching: .images) {
                    Image(systemName: "photo.badge.plus")
                }
                .accessibilityLabel("Add photos")
            }
        }
        .onChange(of: pickedPhotos) { _, items in
            guard !items.isEmpty else { return }
            Task { await importPhotos(items) }
        }
        .fullScreenCover(item: $viewedPhoto) { photo in
            TripPhotoViewer(trip: trip, initialPhotoID: photo.id)
        }
        .sheet(item: $photoAccessReason) { reason in
            PhotoAccessSheet(reason: reason)
                .presentationDetents([.medium])
                .presentationCornerRadius(Lugglyph.Radius.card)
                .presentationBackground(Lugglyph.Palette.nightInk)
        }
        .toolbar(.hidden, for: .tabBar)
    }

    private func addPhotosButton(title: String, symbol: String) -> some View {
        PhotosPicker(selection: $pickedPhotos, matching: .images) {
            VStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 25, weight: .regular))
                Text(title).font(Lugglyph.Typeface.label)
            }
            .foregroundStyle(Lugglyph.Palette.textSecondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .background {
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(Lugglyph.Palette.paperCream.opacity(0.3), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @MainActor
    private func importPhotos(_ items: [PhotosPickerItem]) async {
        var added = 0
        var failed = 0
        for item in items {
            do {
                guard let fileName = try await PhotoStore.save(item) else {
                    failed += 1
                    continue
                }
                try TripRepository(context: context).addPhoto(fileName: fileName, to: trip)
                added += 1
            } catch {
                failed += 1
            }
        }
        pickedPhotos = []
        if added > 0 { toasts.show("\(added) photo\(added == 1 ? "" : "s") added") }
        if failed > 0 { photoAccessReason = .loadError }
    }
}

enum PhotoAccessReason: String, Identifiable {
    case denied, loadError
    var id: String { rawValue }
}

struct PhotoAccessSheet: View {
    let reason: PhotoAccessReason

    @Environment(\.dismiss) private var dismiss

    private var denied: Bool { reason == .denied }

    var body: some View {
        VStack(spacing: Lugglyph.Spacing.md) {
            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(Lugglyph.Palette.butterYellow)
                .frame(width: 64, height: 64)
                .background(Lugglyph.Palette.butterYellow.opacity(0.15), in: Circle())
            Text(denied ? "Lugglyph can’t access your photos" : "Some photos couldn’t be added")
                .font(Lugglyph.Typeface.section)
                .foregroundStyle(Lugglyph.Palette.paperCream)
                .multilineTextAlignment(.center)
            Text(denied
                 ? "To add travel photos, allow access in Settings › Lugglyph › Photos. You can choose Limited Access to share only selected photos."
                 : "A selected photo is stored in iCloud and couldn’t be downloaded. Check your connection and try again.")
                .font(Lugglyph.Typeface.body)
                .foregroundStyle(Lugglyph.Palette.textSecondary)
                .multilineTextAlignment(.center)
            Button(denied ? "Open Settings" : "OK") {
                if denied, let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
                dismiss()
            }
            .buttonStyle(LugglyphButtonStyle())
            if denied {
                Button("Not Now") { dismiss() }
                    .buttonStyle(LugglyphButtonStyle(kind: .quiet))
            }
        }
        .padding(Lugglyph.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Lugglyph.Palette.nightInk)
    }
}

struct TripPhotoViewer: View {
    let trip: Trip
    let initialPhotoID: UUID

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(ToastCenter.self) private var toasts
    @State private var index: Int
    @State private var confirmRemove = false

    private var photos: [TripPhoto] { trip.photos.sorted { $0.createdAt < $1.createdAt } }
    private var photo: TripPhoto? { photos.indices.contains(index) ? photos[index] : nil }

    init(trip: Trip, initialPhotoID: UUID) {
        self.trip = trip
        self.initialPhotoID = initialPhotoID
        let photos = trip.photos.sorted { $0.createdAt < $1.createdAt }
        _index = State(initialValue: max(photos.firstIndex(where: { $0.id == initialPhotoID }) ?? 0, 0))
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    CircleIconButton(systemImage: "xmark", label: "Close") { dismiss() }
                    Spacer()
                    Text(photos.isEmpty ? "" : "\(index + 1) of \(photos.count)")
                        .font(Lugglyph.Typeface.supporting)
                        .foregroundStyle(Lugglyph.Palette.paperCream)
                        .monospacedDigit()
                    Spacer()
                    CircleIconButton(systemImage: "trash", label: "Remove photo") { confirmRemove = true }
                        .disabled(photo == nil)
                }
                .padding(.horizontal, Lugglyph.Spacing.md)
                .padding(.top, Lugglyph.Spacing.md)

                ZStack {
                    if let photo {
                        StoredPhoto(fileName: photo.fileName)
                            .scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .id(photo.id)
                            .gesture(DragGesture(minimumDistance: 35).onEnded { value in
                                if value.translation.width < -60 { move(1) }
                                else if value.translation.width > 60 { move(-1) }
                            })
                    }
                    if photos.count > 1 {
                        HStack {
                            CircleIconButton(systemImage: "chevron.left", label: "Previous photo") { move(-1) }
                            Spacer()
                            CircleIconButton(systemImage: "chevron.right", label: "Next photo") { move(1) }
                        }
                        .padding(.horizontal, Lugglyph.Spacing.md)
                    }
                }
                .frame(maxHeight: .infinity)

                if let photo {
                    VStack(spacing: 4) {
                        Text(photo.caption.isEmpty ? "Untitled photo" : photo.caption)
                            .font(Lugglyph.Typeface.bodyStrong)
                            .foregroundStyle(Lugglyph.Palette.paperCream)
                        Text("Added \(photo.createdAt.formatted(.dateTime.month(.abbreviated).day().year().hour().minute()))")
                            .font(Lugglyph.Typeface.supporting)
                            .foregroundStyle(Lugglyph.Palette.textSecondary)
                    }
                    .padding(.bottom, Lugglyph.Spacing.xl)
                }
            }
        }
        .alert("Remove this photo?", isPresented: $confirmRemove) {
            Button("Remove Photo", role: .destructive, action: removePhoto)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It will be removed from this trip. The original in your photo library isn’t affected.")
        }
    }

    private func move(_ direction: Int) {
        guard !photos.isEmpty else { return }
        index = (index + direction + photos.count) % photos.count
    }

    private func removePhoto() {
        guard let photo else { return }
        do {
            try TripRepository(context: context).deletePhoto(photo)
            toasts.show("Photo removed")
            if photos.count <= 1 { dismiss() }
            else { index = min(index, photos.count - 2) }
        } catch {
            toasts.show("Couldn't remove the photo", systemImage: "exclamationmark.triangle.fill")
        }
    }
}
