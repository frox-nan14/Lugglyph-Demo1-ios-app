import SwiftUI
import SwiftData

struct ActivitySheet: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let day: TripDay
    var activity: TripActivity? = nil

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(ToastCenter.self) private var toasts

    @State private var title = ""
    @State private var place = ""
    @State private var time = Date.now
    @State private var selectedDayID: UUID?
    @State private var notes = ""
    @State private var appearance: ActivityAppearance
    @State private var errors: [TripRules.ActivityValidationError] = []
    @State private var confirmDelete = false
    @State private var showAppearance = false

    init(day: TripDay, activity: TripActivity? = nil) {
        self.day = day
        self.activity = activity
        _title = State(initialValue: activity?.title ?? "")
        _place = State(initialValue: activity?.placeName ?? "")
        _time = State(initialValue: activity?.startTime ?? .now)
        _selectedDayID = State(initialValue: activity?.day?.id ?? day.id)
        _notes = State(initialValue: activity?.note ?? "")
        _appearance = State(initialValue: activity?.appearance ?? .init())
    }

    private var days: [TripDay] { day.trip?.days.sorted { $0.index < $1.index } ?? [day] }
    private var suggestedIcon: ActivityIcon {
        let kind = activity.flatMap {
            $0.title == title && $0.placeName == place ? $0.kind : nil
        } ?? TripRules.activityKind(title: title, location: place)
        return .suggested(title: title, location: place, kind: kind)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Lugglyph.Spacing.xl) {
                    LugglyphField(label: "Activity name", prompt: "e.g. Visit The Met", text: $title,
                                error: message(for: .emptyTitle), limit: 60)
                    appearanceRow
                    VStack(spacing: Lugglyph.Spacing.sm) {
                        rowLayout {
                            Label("Day", systemImage: "calendar")
                                .font(Lugglyph.Typeface.supporting)
                                .fixedSize()
                            if !typeSize.isAccessibilitySize { Spacer(minLength: Lugglyph.Spacing.xs) }
                            daySelector
                        }
                        .padding(.horizontal, Lugglyph.Spacing.md)
                        .padding(.vertical, typeSize.isAccessibilitySize ? Lugglyph.Spacing.sm : 0)
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .raisedGroup(radius: Lugglyph.Radius.md)

                        rowLayout {
                            Label("Time", systemImage: "clock")
                                .font(Lugglyph.Typeface.supporting)
                                .fixedSize()
                            if !typeSize.isAccessibilitySize { Spacer(minLength: Lugglyph.Spacing.xs) }
                            DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                                .datePickerStyle(.compact)
                                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                                .font(Lugglyph.Typeface.supporting)
                                .tint(Lugglyph.Palette.butterYellow)
                                .accessibilityLabel("Time")
                        }
                        .padding(.horizontal, Lugglyph.Spacing.md)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .raisedGroup(radius: Lugglyph.Radius.md)
                    }
                    if let error = message(for: .missingTime) ?? message(for: .missingDay) {
                        Text(error).font(Lugglyph.Typeface.label).foregroundStyle(Color(hex: 0xFF8A80))
                    }
                    LugglyphField(label: "Location", prompt: "Where is it?", text: $place)
                    VStack(alignment: .leading, spacing: Lugglyph.Spacing.xs) {
                        Text("NOTES")
                            .font(Lugglyph.Typeface.label)
                            .tracking(1)
                            .foregroundStyle(Lugglyph.Palette.textSecondary)
                        Text("Optional — tickets, reminders, anything useful.")
                            .font(Lugglyph.Typeface.label)
                            .foregroundStyle(Lugglyph.Palette.textSecondary)
                        TextField("Add a note", text: $notes, axis: .vertical)
                            .lineLimit(3...6)
                            .font(Lugglyph.Typeface.body)
                            .padding(Lugglyph.Spacing.md)
                            .background(Lugglyph.Palette.surfaceRaised, in: RoundedRectangle(cornerRadius: Lugglyph.Radius.md))
                    }
                    if activity != nil {
                        Button("Delete Activity", systemImage: "trash", role: .destructive) {
                            confirmDelete = true
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
                .padding(Lugglyph.Spacing.xl)
            }
            .lugglyphScreen()
            .navigationTitle(activity == nil ? "New Activity" : "Edit Activity")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showAppearance) {
                ActivityAppearanceSheet(appearance: $appearance, suggestedIcon: suggestedIcon)
            }
        }
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        .confirmationDialog("Delete this activity?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete Activity", role: .destructive, action: delete)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("“\(activity?.title ?? "")” will be removed from your itinerary.")
        }
    }

    @ViewBuilder private var daySelector: some View {
        if typeSize.isAccessibilitySize {
            let selected = days.first { $0.id == selectedDayID } ?? day
            Menu {
                ForEach(days) { item in
                    Button(dayLabel(item)) { selectedDayID = item.id }
                }
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Label("Day \(selected.index + 1)", systemImage: "chevron.up.chevron.down")
                    Text(selected.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                }
                .font(Lugglyph.Typeface.supporting)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Lugglyph.Palette.butterYellow)
            .accessibilityLabel("Day and date")
            .accessibilityValue(dayLabel(selected))
        } else {
            Picker("Day and date", selection: $selectedDayID) {
                ForEach(days) { item in
                    Text(dayLabel(item)).tag(Optional(item.id))
                }
            }
            .pickerStyle(.menu)
            .font(Lugglyph.Typeface.supporting)
            .tint(Lugglyph.Palette.butterYellow)
        }
    }

    private func dayLabel(_ item: TripDay) -> String {
        "Day \(item.index + 1) · \(item.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))"
    }

    private var rowLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Lugglyph.Spacing.sm))
            : AnyLayout(HStackLayout(spacing: Lugglyph.Spacing.sm))
    }

    private var appearanceRow: some View {
        Button {
            showAppearance = true
        } label: {
            HStack(spacing: Lugglyph.Spacing.sm) {
                Image(systemName: (appearance.icon ?? suggestedIcon).systemImage)
                    .font(.system(size: 19))
                    .foregroundStyle(appearance.color?.swatch ?? Lugglyph.Palette.paperCream)
                    .frame(width: 28)
                Text("Icon & Color")
                    .font(Lugglyph.Typeface.supporting)
                Spacer()
                Image(systemName: "chevron.forward")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Lugglyph.Palette.textSecondary)
            }
            .padding(.horizontal, Lugglyph.Spacing.md)
            .frame(minHeight: 52)
            .raisedGroup(radius: Lugglyph.Radius.md)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Icon and Color")
        .accessibilityValue("\((appearance.icon ?? suggestedIcon).title), \(appearance.color?.title ?? "Automatic color")")
    }

    private func message(for error: TripRules.ActivityValidationError) -> String? {
        guard errors.contains(error) else { return nil }
        return switch error {
        case .emptyTitle: "Add an activity name."
        case .titleTooLong: "Keep it under 60 characters."
        case .missingTime: "Choose a time."
        case .missingDay: "Choose a day."
        }
    }

    private func save() {
        errors = TripRules.validateActivity(title: title, time: time, dayID: selectedDayID)
        guard errors.isEmpty, let targetDay = days.first(where: { $0.id == selectedDayID }) else { return }
        do {
            let repository = TripRepository(context: context)
            if let activity {
                try repository.updateActivity(activity, on: targetDay, title: title, placeName: place,
                                              startTime: time, note: notes, appearance: appearance)
                toasts.show("Activity updated")
            } else {
                try repository.addActivity(to: targetDay, title: title, placeName: place,
                                           kind: TripRules.activityKind(title: title, location: place),
                                           startTime: time, note: notes, appearance: appearance)
                toasts.show("Activity added")
            }
            dismiss()
        } catch {
            toasts.show("Couldn't save the activity", systemImage: "exclamationmark.triangle.fill")
        }
    }

    private func delete() {
        guard let activity else { return }
        do {
            try TripRepository(context: context).deleteActivity(activity)
            toasts.show("Activity deleted")
            dismiss()
        } catch {
            toasts.show("Couldn't delete the activity", systemImage: "exclamationmark.triangle.fill")
        }
    }
}
