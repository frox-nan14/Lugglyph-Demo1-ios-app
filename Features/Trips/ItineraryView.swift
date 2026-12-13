import SwiftUI
import SwiftData

struct ItineraryView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let trip: Trip

    @Environment(AppRouter.self) private var router
    @Environment(\.modelContext) private var context
    @Environment(\.lugglyphReduceMotion) private var reduceMotion
    @State private var expandedDays: Set<UUID> = []

    private var days: [TripDay] { trip.days.sorted { $0.index < $1.index } }
    private var today: TripDay? {
        guard trip.status() == .ongoing else { return nil }
        return days.first { Calendar.current.isDateInToday($0.date) }
    }
    private var activityCount: Int { days.reduce(0) { $0 + $1.activities.count } }
    private var allExpanded: Bool { !days.isEmpty && expandedDays.count == days.count }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                VStack(spacing: 0) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Lugglyph.Spacing.xs) {
                            ForEach(days) { day in
                                Button {
                                    withAnimation(reduceMotion ? .easeOut(duration: 0.18) : Lugglyph.Motion.standard) {
                                        expandedDays.insert(day.id)
                                        proxy.scrollTo(day.id, anchor: .top)
                                    }
                                } label: {
                                    VStack(spacing: 3) {
                                        Text("Day \(day.index + 1)")
                                            .font(Lugglyph.Typeface.supporting)
                                        Text(day.date.formatted(.dateTime.month(.abbreviated).day()))
                                            .font(Lugglyph.Typeface.label)
                                            .opacity(0.75)
                                    }
                                    .foregroundStyle(expandedDays.contains(day.id) ? Lugglyph.Palette.nightInk : Lugglyph.Palette.paperCream)
                                    .frame(minWidth: 64, minHeight: 44)
                                    .padding(.horizontal, Lugglyph.Spacing.xs)
                                    .background(expandedDays.contains(day.id) ? Lugglyph.Palette.paperCream : Lugglyph.Palette.surfaceRaised,
                                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(PressScale())
                                .accessibilityLabel("Day \(day.index + 1), \(day.date.formatted(date: .abbreviated, time: .omitted))")
                                .accessibilityAddTraits(expandedDays.contains(day.id) ? [.isSelected] : [])
                            }
                        }
                        .padding(.horizontal, Lugglyph.Spacing.md)
                    }
                    .padding(.vertical, Lugglyph.Spacing.sm)

                    ScrollView {
                        VStack(spacing: Lugglyph.Spacing.sm) {
                            let controls = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                            controls {
                                Text("\(TripRules.dayCountLabel(days.count)) · \(activityCount) \(activityCount == 1 ? "activity" : "activities")")
                                    .font(Lugglyph.Typeface.supporting)
                                    .foregroundStyle(Lugglyph.Palette.textSecondary)
                                if !typeSize.isAccessibilitySize { Spacer() }
                                Button {
                                    withAnimation(reduceMotion ? .easeOut(duration: 0.18) : Lugglyph.Motion.standard) {
                                        expandedDays = allExpanded ? [] : Set(days.map(\.id))
                                    }
                                } label: {
                                    Label(allExpanded ? "Collapse All" : "Expand All",
                                          systemImage: allExpanded ? "chevron.up" : "chevron.down")
                                        .font(Lugglyph.Typeface.supporting)
                                        .foregroundStyle(Lugglyph.Palette.butterYellow)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 2)

                            ForEach(days) { day in
                                TripDayAccordion(day: day,
                                                 activities: TripRepository(context: context).orderedActivities(of: day),
                                                 isExpanded: expandedDays.contains(day.id),
                                                 isToday: today?.id == day.id) {
                                    withAnimation(reduceMotion ? .easeOut(duration: 0.18) : Lugglyph.Motion.standard) {
                                        if expandedDays.contains(day.id) { expandedDays.remove(day.id) }
                                        else { expandedDays.insert(day.id) }
                                    }
                                }
                                .id(day.id)
                            }
                        }
                        .padding(.horizontal, Lugglyph.Spacing.md)
                        .padding(.top, Lugglyph.Spacing.xs)
                        .padding(.bottom, Lugglyph.Spacing.xl)
                    }
                }
            }
        }
        .lugglyphScreen()
        .navigationTitle("Itinerary")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let day = today ?? days.first {
                    Button {
                        router.sheet = .addActivity(dayID: day.id)
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add activity")
                }
            }
        }
        .onAppear {
            if expandedDays.isEmpty, let today { expandedDays.insert(today.id) }
        }
        .toolbar(.hidden, for: .tabBar)
    }
}

struct TripDayAccordion: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let day: TripDay
    let activities: [TripActivity]
    let isExpanded: Bool
    var isToday = false
    let onToggle: () -> Void

    @Environment(AppRouter.self) private var router
    @Environment(\.lugglyphReduceMotion) private var reduceMotion

    private var lead: TripActivity? { activities.first }
    private var subtitle: String {
        if !day.title.isEmpty { return day.title }
        return lead?.title ?? "No plans yet"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                headerButton
                DayPaperMenu(day: day)
            }

            if isExpanded {
                expandedContent
            }
        }
        .foregroundStyle(Lugglyph.Palette.inkOnCard)
        .background(day.paperColor.swatch)
        .paperGrain(0.7)
        .clipShape(RoundedRectangle(cornerRadius: Lugglyph.Radius.md, style: .continuous))
        .animation(reduceMotion ? .easeOut(duration: 0.18) : Lugglyph.Motion.standard, value: isExpanded)
    }

    private var headerButton: some View {
        Button(action: onToggle) {
            let header = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: Lugglyph.Spacing.sm))
            header {
                Text("Day \(day.index + 1)")
                    .font(Lugglyph.Typeface.bodyStrong)
                if !typeSize.isAccessibilitySize {
                    Rectangle().fill(Lugglyph.Palette.inkOnCard.opacity(0.25)).frame(width: 1, height: 20)
                }
                Text("\(day.date.formatted(.dateTime.month(.abbreviated).day())) · \(subtitle)")
                    .font(Lugglyph.Typeface.supporting)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isToday {
                    Text("TODAY")
                        .font(Lugglyph.Typeface.label)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Lugglyph.Palette.inkOnCard, in: Capsule())
                        .foregroundStyle(Lugglyph.Palette.paperCream)
                }
                Image(systemName: (lead?.displayIcon ?? .pin).systemImage)
                    .font(.system(size: 19))
                    .foregroundStyle(lead?.appearance.color?.paperInk ?? Lugglyph.Palette.inkOnCard)
                    .accessibilityHidden(true)
                Image(systemName: "chevron.down")
                    .font(.system(size: 13, weight: .semibold))
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }
            .foregroundStyle(Lugglyph.Palette.inkOnCard)
            .padding(.horizontal, Lugglyph.Spacing.md)
            .padding(.vertical, typeSize.isAccessibilitySize ? Lugglyph.Spacing.sm : 0)
            .frame(minHeight: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(isExpanded ? "Collapses the day" : "Expands the day")
    }

    private var expandedContent: some View {
        VStack(alignment: .leading, spacing: Lugglyph.Spacing.sm) {
            Text(day.date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                .font(Lugglyph.Typeface.label)
                .textCase(.uppercase)
                .foregroundStyle(Lugglyph.Palette.inkOnCard.opacity(0.6))
                .padding(.horizontal, 4)

            if activities.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("No plans yet for this day")
                        .font(Lugglyph.Typeface.bodyStrong)
                    Text("Keep it open for wandering, or add the first activity.")
                        .font(Lugglyph.Typeface.supporting)
                        .foregroundStyle(Lugglyph.Palette.inkOnCard.opacity(0.65))
                }
                .padding(.vertical, Lugglyph.Spacing.sm)
                .padding(.horizontal, 4)
            } else {
                ForEach(Array(activities.enumerated()), id: \.element.id) { index, activity in
                    activityRow(activity, isLast: index == activities.count - 1)
                }
            }

            let actions = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: Lugglyph.Spacing.xs))
            actions {
                Button {
                    router.sheet = .addActivity(dayID: day.id)
                } label: {
                    Label("Add Activity", systemImage: "plus")
                        .font(Lugglyph.Typeface.supporting)
                        .padding(.horizontal, Lugglyph.Spacing.md)
                        .frame(minHeight: 40)
                        .background(Lugglyph.Palette.inkOnCard, in: Capsule())
                        .foregroundStyle(Lugglyph.Palette.paperCream)
                }
                Button {
                    router.sheet = .dayTitle(day.id)
                } label: {
                    Label("Day Title", systemImage: "pencil")
                        .font(Lugglyph.Typeface.supporting)
                        .padding(.horizontal, Lugglyph.Spacing.md)
                        .frame(minHeight: 40)
                        .background(Lugglyph.Palette.inkOnCard.opacity(0.08), in: Capsule())
                        .foregroundStyle(Lugglyph.Palette.inkOnCard)
                }
            }
            .buttonStyle(PressScale())
        }
        .padding(Lugglyph.Spacing.sm)
        .background(Lugglyph.Palette.paperCream.opacity(0.35), in: RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal, Lugglyph.Spacing.xs)
        .padding(.bottom, Lugglyph.Spacing.xs)
        .transition(.opacity)
    }

    private func activityRow(_ activity: TripActivity, isLast: Bool) -> some View {
        Button {
            router.sheet = .editActivity(activity.id)
        } label: {
            HStack(alignment: .top, spacing: Lugglyph.Spacing.xs) {
                Circle()
                    .fill(Lugglyph.Palette.inkOnCard.opacity(0.7))
                    .frame(width: 8, height: 8)
                    .padding(.top, 7)
                VStack(alignment: .leading, spacing: 2) {
                    let activityLayout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                        : AnyLayout(HStackLayout(spacing: Lugglyph.Spacing.xs))
                    activityLayout {
                        Text(activity.startTime?.formatted(date: .omitted, time: .shortened) ?? "—")
                            .font(Lugglyph.Typeface.label)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Lugglyph.Palette.paperCream.opacity(0.9), in: Capsule())
                        Text(activity.title)
                            .font(Lugglyph.Typeface.bodyStrong)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: activity.displayIcon.systemImage)
                            .font(.system(size: 18))
                            .foregroundStyle(activity.appearance.color?.paperInk ?? Lugglyph.Palette.inkOnCard)
                            .accessibilityHidden(true)
                    }
                    if !activity.placeName.isEmpty {
                        Text(activity.placeName)
                            .font(Lugglyph.Typeface.label)
                            .foregroundStyle(Lugglyph.Palette.inkOnCard.opacity(0.7))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if !activity.note.isEmpty {
                        Text(activity.note)
                            .font(Lugglyph.Typeface.label)
                            .foregroundStyle(Lugglyph.Palette.inkOnCard.opacity(0.6))
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if !isLast {
                        Rectangle()
                            .fill(Lugglyph.Palette.inkOnCard.opacity(0.12))
                            .frame(height: 1)
                            .padding(.top, 5)
                    }
                }
            }
            .foregroundStyle(Lugglyph.Palette.inkOnCard)
            .padding(.horizontal, 3)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Edit activity, \(activity.title)")
    }
}

struct DayPaperMenu: View {
    let day: TripDay

    @Environment(\.modelContext) private var context
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        Menu {
            choice(nil, title: "Automatic")
            ForEach(DayPaperColor.allCases) { color in
                choice(color, title: color.title)
            }
        } label: {
            Image(systemName: "paintpalette")
                .font(.system(size: 18))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .foregroundStyle(Lugglyph.Palette.inkOnCard)
        .accessibilityLabel("Day \(day.index + 1) background color")
        .accessibilityValue(day.paperColorRaw == nil ? "Automatic, \(day.paperColor.title)" : day.paperColor.title)
    }

    private func choice(_ color: DayPaperColor?, title: String) -> some View {
        let selected = day.paperColorRaw == color?.rawValue
        return Button {
            do {
                try TripRepository(context: context).setDayPaperColor(color, for: day)
            } catch {
                toasts.show("Couldn't save the day color", systemImage: "exclamationmark.triangle.fill")
            }
        } label: {
            if selected { Label(title, systemImage: "checkmark") }
            else { Text(title) }
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension DayPaperColor {
    var swatch: Color {
        switch self {
        case .softPink: Lugglyph.Palette.softPink
        case .skyBlue: Lugglyph.Palette.skyBlue
        case .travelGreen: Lugglyph.Palette.travelGreen
        case .butterYellow: Lugglyph.Palette.butterYellow
        }
    }
}

struct DayTitleSheet: View {
    let day: TripDay

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(ToastCenter.self) private var toasts
    @State private var title: String

    init(day: TripDay) {
        self.day = day
        _title = State(initialValue: day.title)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Lugglyph.Spacing.sm) {
                Text("DAY TITLE")
                    .font(Lugglyph.Typeface.label)
                    .tracking(1)
                    .foregroundStyle(Lugglyph.Palette.textSecondary)
                TextField("Name this day", text: $title)
                    .font(Lugglyph.Typeface.body)
                    .padding(Lugglyph.Spacing.md)
                    .background(Lugglyph.Palette.surfaceRaised, in: RoundedRectangle(cornerRadius: Lugglyph.Radius.md))
                    .onChange(of: title) { _, value in
                        if value.count > 40 { title = String(value.prefix(40)) }
                    }
                Text("Shown on the day row, e.g. “Museums & Central Park”. Leave empty to use the first activity.")
                    .font(Lugglyph.Typeface.supporting)
                    .foregroundStyle(Lugglyph.Palette.textSecondary)
                Spacer()
            }
            .padding(Lugglyph.Spacing.xl)
            .lugglyphScreen()
            .navigationTitle("Day \(day.index + 1) · \(day.date.formatted(.dateTime.month(.abbreviated).day()))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try TripRepository(context: context).setDayTitle(title, for: day)
                            toasts.show("Day title saved")
                        } catch {
                            toasts.show("Couldn't save the day title", systemImage: "exclamationmark.triangle.fill")
                        }
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
