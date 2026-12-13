import Accessibility
import SwiftUI
import SwiftData

struct TripNotesView: View {
    let trip: Trip

    @Environment(AppRouter.self) private var router

    private var notes: [TripNote] { trip.notes.sorted { $0.createdAt > $1.createdAt } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Lugglyph.Spacing.md) {
                if notes.isEmpty {
                    EmptyStateView(artwork: "lugglyph_illustration_empty_trips",
                                   title: "No notes yet",
                                   message: "Write down the moments, tastes and conversations you want to remember.",
                                   actionTitle: "Write a Note",
                                   action: { openEditor(nil) })
                        .padding(.top, Lugglyph.Spacing.xxl)
                } else {
                    HStack(spacing: Lugglyph.Spacing.md) {
                        Image("lugglyph_illustration_empty_trips")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 72, height: 72)
                            .accessibilityHidden(true)
                        Text("Your private journal for this trip. Notes stay on this iPhone.")
                            .font(Lugglyph.Typeface.supporting)
                            .foregroundStyle(Lugglyph.Palette.textSecondary)
                    }
                    .padding(Lugglyph.Spacing.sm)
                    .background(Lugglyph.Palette.surfaceRaised, in: RoundedRectangle(cornerRadius: 22))

                    ForEach(notes) { note in
                        Button { openEditor(note.id) } label: {
                            VStack(alignment: .leading, spacing: Lugglyph.Spacing.xs) {
                                Text(note.createdAt.formatted(.dateTime.month(.abbreviated).day().year().hour().minute()))
                                    .font(Lugglyph.Typeface.label)
                                    .tracking(1)
                                    .foregroundStyle(Lugglyph.Palette.inkOnCard.opacity(0.65))
                                Text(note.title?.isEmpty == false ? note.title! : "Untitled note")
                                    .font(Lugglyph.Typeface.section)
                                    .foregroundStyle(Lugglyph.Palette.inkOnCard)
                                Text(note.text.isEmpty ? "Empty note" : note.text)
                                    .font(Lugglyph.Typeface.supporting)
                                    .foregroundStyle(Lugglyph.Palette.inkOnCard.opacity(0.75))
                                    .lineLimit(3)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(Lugglyph.Spacing.md)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Lugglyph.Palette.paperCream, in: RoundedRectangle(cornerRadius: 22))
                        }
                        .buttonStyle(PressScale())
                    }
                }
            }
            .padding(.horizontal, Lugglyph.Spacing.md)
            .padding(.top, Lugglyph.Spacing.md)
            .padding(.bottom, Lugglyph.Spacing.xxl)
        }
        .scrollIndicators(.hidden)
        .lugglyphScreen()
        .navigationTitle("Travel Notes")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { openEditor(nil) } label: { Image(systemName: "plus") }
                    .accessibilityLabel("New note")
            }
        }
        .toolbar(.hidden, for: .tabBar)
    }

    private func openEditor(_ noteID: UUID?) {
        router.push(.noteEditor(tripID: trip.id, noteID: noteID))
    }
}

struct NoteEditorView: View {
    let trip: Trip

    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Environment(ToastCenter.self) private var toasts
    @State private var note: TripNote?
    @State private var title: String
    @State private var bodyText: String
    @State private var saved = true
    @State private var confirmDelete = false
    @State private var autosaveTask: Task<Void, Never>?
    @State private var didFinish = false
    @FocusState private var bodyFocused: Bool

    private var wordCount: Int {
        let words = bodyText.split(whereSeparator: \.isWhitespace).count
        return words
    }

    private var dateLabel: String {
        (note?.createdAt ?? .now).formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
    }

    init(trip: Trip, note: TripNote? = nil) {
        self.trip = trip
        _note = State(initialValue: note)
        _title = State(initialValue: note?.title ?? "")
        _bodyText = State(initialValue: note?.text ?? "")
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: Lugglyph.Spacing.xs) {
                Text(dateLabel.uppercased())
                    .font(Lugglyph.Typeface.label)
                    .tracking(1)
                    .foregroundStyle(Lugglyph.Palette.inkOnCard.opacity(0.65))
                TextField("Title", text: $title)
                    .font(Lugglyph.Typeface.pageTitle)
                    .foregroundStyle(Lugglyph.Palette.inkOnCard)
                    .tint(Lugglyph.Palette.inkOnCard)
                    .onChange(of: title) { _, _ in scheduleSave() }
                ZStack(alignment: .topLeading) {
                    if bodyText.isEmpty {
                        Text("What made today memorable?")
                            .foregroundStyle(Lugglyph.Palette.inkOnCard.opacity(0.35))
                            .padding(.top, 8)
                            .padding(.leading, 5)
                    }
                    TextEditor(text: $bodyText)
                        .font(Lugglyph.Typeface.body)
                        .foregroundStyle(Lugglyph.Palette.inkOnCard)
                        .tint(Lugglyph.Palette.inkOnCard)
                        .scrollContentBackground(.hidden)
                        .focused($bodyFocused)
                        .onChange(of: bodyText) { _, _ in scheduleSave() }
                }
                .frame(maxHeight: .infinity)
                HStack {
                    Text("\(wordCount) \(wordCount == 1 ? "word" : "words")")
                        .monospacedDigit()
                    Spacer()
                    Text(saved ? "Saved on this iPhone" : "Saving…")
                }
                .font(Lugglyph.Typeface.label)
                .foregroundStyle(Lugglyph.Palette.inkOnCard.opacity(0.65))
                .padding(.top, Lugglyph.Spacing.sm)
                .overlay(alignment: .top) {
                    Rectangle().fill(Lugglyph.Palette.inkOnCard.opacity(0.12)).frame(height: 1)
                }
            }
            .padding(.horizontal, Lugglyph.Spacing.lg)
            .padding(.top, Lugglyph.Spacing.lg)
            .padding(.bottom, Lugglyph.Spacing.md)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Lugglyph.Palette.paperCream, in: RoundedRectangle(cornerRadius: 26))
            .padding(.horizontal, Lugglyph.Spacing.md)
            .padding(.vertical, Lugglyph.Spacing.sm)
        }
        .lugglyphScreen()
        .navigationTitle(note == nil ? "New Note" : "Travel Note")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Back", systemImage: "chevron.left", action: finish)
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                if note != nil {
                    Button("Delete note", systemImage: "trash") { confirmDelete = true }
                }
                Button("Done", systemImage: "checkmark", action: finish)
            }
        }
        .confirmationDialog("Delete this note?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete Note", role: .destructive, action: deleteNote)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The note will be removed from this trip. This can’t be undone.")
        }
        .onAppear { if note == nil { bodyFocused = true } }
        .onChange(of: saved) { _, isSaved in
            if isSaved {
                var announcement = AttributedString("Saved on this iPhone")
                announcement.accessibilitySpeechAnnouncementPriority = .low
                AccessibilityNotification.Announcement(announcement).post()
            }
        }
        .onDisappear {
            autosaveTask?.cancel()
            if !didFinish { persist() }
        }
        .toolbar(.hidden, for: .tabBar)
    }

    private func scheduleSave() {
        saved = false
        autosaveTask?.cancel()
        autosaveTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            persist()
        }
    }

    private func persist() {
        do {
            if let updated = try TripRepository(context: context).saveNote(title: title, text: bodyText,
                                                                           to: trip, existing: note) {
                note = updated
            }
            saved = true
        } catch {
            saved = false
            toasts.show("Couldn't save the note", systemImage: "exclamationmark.triangle.fill")
        }
    }

    private func finish() {
        autosaveTask?.cancel()
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if let note { try? TripRepository(context: context).deleteNote(note) }
        } else {
            persist()
        }
        didFinish = true
        router.pop()
    }

    private func deleteNote() {
        autosaveTask?.cancel()
        guard let note else { return }
        do {
            try TripRepository(context: context).deleteNote(note)
            toasts.show("Note deleted")
            didFinish = true
            router.pop()
        } catch {
            toasts.show("Couldn't delete the note", systemImage: "exclamationmark.triangle.fill")
        }
    }
}
