import SwiftUI
import SwiftData

enum InfoPage: String, Hashable {
    case privacy, terms, support, about
}

struct AppearanceView: View {
    @AppStorage("paperTexture") private var paperTexture = "standard"
    @AppStorage("motionPreference") private var motionPreference = "system"
    @AppStorage("tripsLayout") private var tripsLayout = "stack"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Lugglyph.Spacing.lg) {
                section("App appearance", "Lugglyph is designed for its dark editorial look. A light appearance may follow in a later version.") {
                    Label("Dark · Always on", systemImage: "moon")
                        .foregroundStyle(Lugglyph.Palette.butterYellow)
                        .padding(Lugglyph.Spacing.md)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .raisedGroup()
                }
                section("Paper texture", "Controls the grain on cards.") {
                    Picker("Paper texture", selection: $paperTexture) {
                        Text("Standard").tag("standard")
                        Text("Subtle").tag("subtle")
                        Text("Off").tag("off")
                    }.pickerStyle(.segmented)
                }
                section("Motion", "Reduce Motion replaces card flights, swings and globe camera moves with simple fades. Lugglyph also follows the system setting.") {
                    Picker("Motion", selection: $motionPreference) {
                        Text("Follow System").tag("system")
                        Text("Reduce Motion").tag("reduced")
                    }.pickerStyle(.segmented)
                }
                section("Trips layout") {
                    Picker("Trips layout", selection: $tripsLayout) {
                        Text("Card Stack").tag("stack")
                        Text("Grid").tag("grid")
                    }.pickerStyle(.segmented)
                }
            }
            .padding(Lugglyph.Spacing.md)
        }
        .lugglyphScreen()
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private func section<Content: View>(_ title: String, _ caption: String? = nil,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Lugglyph.Spacing.xs) {
            Text(title.uppercased()).font(Lugglyph.Typeface.label).tracking(1.4)
                .foregroundStyle(Lugglyph.Palette.textSecondary)
            content()
            if let caption {
                Text(caption).font(Lugglyph.Typeface.label).foregroundStyle(Lugglyph.Palette.textSecondary)
            }
        }
    }
}

struct InfoView: View {
    let page: InfoPage

    private var title: String {
        switch page {
        case .privacy: "Privacy Policy"
        case .terms: "Terms of Use"
        case .support: "Support"
        case .about: "About Lugglyph"
        }
    }

    private var sections: [(String, String)] {
        switch page {
        case .privacy:
            [
                ("Your data stays on your iPhone", "Trips, itineraries, notes, photos and travel tags are stored locally on your device. Lugglyph has no user accounts and does not upload your travel records to any Lugglyph server."),
                ("Photos", "Photos you choose with the system photo picker are copied into Lugglyph’s private storage on your device. Lugglyph never reads the rest of your library."),
                ("Purchases", "Subscriptions are processed by Apple through the App Store. Lugglyph receives only the entitlement status needed to unlock Pro features."),
                ("Backups", "Backup files are created only when you export them, and are saved wherever you choose.")
            ]
        case .terms:
            [
                ("Using Lugglyph", "Lugglyph is a personal travel journal and trip planner. Final terms will be published before release."),
                ("Subscriptions", "Lugglyph Pro is an auto-renewing subscription managed by Apple. You can cancel anytime in your App Store account settings. Records you created remain viewable and exportable if Pro ends.")
            ]
        case .support:
            [
                ("Contact", "Support contact details will be added before release."),
                ("Moving to a new iPhone", "Go to Settings › Data Backup › Export Backup, then import the file on your new iPhone."),
                ("Restoring Lugglyph Pro", "Go to Settings › Restore Purchases while signed in with the same Apple Account.")
            ]
        case .about:
            [
                ("Lugglyph", "A personal travel companion for planning, recording and collecting your journeys — beautifully, and privately."),
                ("Credits", "Typefaces: Poppins, Bebas Neue and Playpen Sans (SIL Open Font License). Globe artwork: illustrated for Lugglyph.")
            ]
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Lugglyph.Spacing.md) {
                if page == .about {
                    VStack(spacing: Lugglyph.Spacing.sm) {
                        Image("lugglyph_illustration_welcome_suitcase")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 160)
                            .accessibilityHidden(true)
                        WordmarkView(size: 48)
                        Text("Every trip leaves a tag.").font(Lugglyph.Typeface.supporting)
                        Text("Version 2.0 · Draft").font(Lugglyph.Typeface.label)
                    }
                    .foregroundStyle(Lugglyph.Palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Lugglyph.Spacing.lg)
                } else {
                    Text("Draft · Placeholder copy — final text to be provided.")
                        .font(Lugglyph.Typeface.supporting)
                        .foregroundStyle(Lugglyph.Palette.butterYellow)
                }
                ForEach(Array(sections.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: Lugglyph.Spacing.xs) {
                        Text(item.0).font(Lugglyph.Typeface.headline).foregroundStyle(Lugglyph.Palette.paperCream)
                        Text(item.1).font(Lugglyph.Typeface.body).foregroundStyle(Lugglyph.Palette.textSecondary)
                    }
                    .padding(Lugglyph.Spacing.md)
                    .background(Lugglyph.Palette.surfaceRaised, in: RoundedRectangle(cornerRadius: 20))
                }
            }
            .padding(Lugglyph.Spacing.md)
        }
        .lugglyphScreen()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }
}

struct TripLimitSheet: View {
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
    @Query private var trips: [Trip]

    var body: some View {
        ScrollView {
            VStack(spacing: Lugglyph.Spacing.md) {
                Image("lugglyph_illustration_pro_suitcase")
                    .resizable().scaledToFit().frame(maxWidth: 150)
                Text("You’ve reached the Free plan limit")
                    .font(Lugglyph.Typeface.section)
                    .foregroundStyle(Lugglyph.Palette.paperCream)
                    .multilineTextAlignment(.center)
                Text("The Free plan includes up to \(TripRules.freeTripLimit) trips. You have \(trips.count) — they’re all safe. Upgrade to Lugglyph Pro for unlimited trips.")
                    .font(Lugglyph.Typeface.body)
                    .foregroundStyle(Lugglyph.Palette.textSecondary)
                    .multilineTextAlignment(.center)
                Button("See Lugglyph Pro", systemImage: "crown.fill") { router.sheet = .paywall }
                    .buttonStyle(LugglyphButtonStyle(kind: .accent))
                Button("Not Now") { dismiss() }
                    .buttonStyle(LugglyphButtonStyle(kind: .quiet))
            }
            .padding(Lugglyph.Spacing.xl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Lugglyph.Palette.nightInk)
        .presentationDetents([.medium, .large])
    }
}

enum ProPurchaseResult: String, Identifiable {
    case success, failed, offline, restored, nothingToRestore
    var id: String { rawValue }

    var title: String {
        switch self {
        case .success: "Welcome to Lugglyph Pro"
        case .failed: "Purchase not completed"
        case .offline: "You’re offline"
        case .restored: "Purchases restored"
        case .nothingToRestore: "No purchases to restore"
        }
    }

    var message: String {
        switch self {
        case .success: "Your subscription is active. Enjoy unlimited trips and every Lugglyph Pro feature."
        case .failed: "Your purchase couldn’t be completed. Your Apple account has not been charged."
        case .offline: "Connect to the internet and try again. Your trips are safe on this device."
        case .restored: "Your Lugglyph Pro subscription is active on this Apple Account."
        case .nothingToRestore: "There are no Lugglyph Pro purchases to restore for this Apple Account."
        }
    }
}

struct ProPurchaseResultSheet: View {
    let result: ProPurchaseResult
    let onClose: () -> Void
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: Lugglyph.Spacing.md) {
            Image(systemName: result == .success || result == .restored ? "checkmark.seal.fill" : "wifi.exclamationmark")
                .font(.system(size: 44))
                .foregroundStyle(Lugglyph.Palette.butterYellow)
            Text(result.title).font(Lugglyph.Typeface.section).foregroundStyle(Lugglyph.Palette.paperCream)
            Text(result.message).font(Lugglyph.Typeface.body).foregroundStyle(Lugglyph.Palette.textSecondary)
                .multilineTextAlignment(.center)
            if result == .failed || result == .offline {
                Button("Try Again", action: onRetry).buttonStyle(LugglyphButtonStyle())
            }
            Button(result == .success || result == .restored ? "Start Exploring" : "Done", action: onClose)
                .buttonStyle(LugglyphButtonStyle(kind: .quiet))
        }
        .padding(Lugglyph.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Lugglyph.Palette.nightInk)
    }
}

enum BackupFeedback: Identifiable {
    case exported(String, Int)
    case imported(Int)
    case error(String)
    var id: String {
        switch self {
        case .exported(let name, _): "export-\(name)"
        case .imported(let count): "import-\(count)"
        case .error(let message): "error-\(message)"
        }
    }
}

struct BackupFeedbackSheet: View {
    let feedback: BackupFeedback
    let onClose: () -> Void
    let onRetry: () -> Void

    private var title: String {
        switch feedback {
        case .exported: "Backup exported"
        case .imported: "Import complete"
        case .error: "Import error"
        }
    }
    private var message: String {
        switch feedback {
        case .exported(let name, let count): "\(name) · \(count) trips are ready to keep or share."
        case .imported(let count): "\(count) trips have been added to your library."
        case .error(let text): text
        }
    }

    var body: some View {
        VStack(spacing: Lugglyph.Spacing.md) {
            Text(title).font(Lugglyph.Typeface.section).foregroundStyle(Lugglyph.Palette.paperCream)
            Text(message).font(Lugglyph.Typeface.body).foregroundStyle(Lugglyph.Palette.textSecondary)
                .multilineTextAlignment(.center)
            if case .error = feedback {
                Button("Choose Another Backup", action: onRetry).buttonStyle(LugglyphButtonStyle())
            }
            Button("Done", action: onClose).buttonStyle(LugglyphButtonStyle(kind: .quiet))
        }
        .padding(Lugglyph.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Lugglyph.Palette.nightInk)
        .presentationDetents([.medium])
    }
}
