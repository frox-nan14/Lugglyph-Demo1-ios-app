import SwiftUI
import SwiftData
import StoreKit
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(AppRouter.self) private var router
    @Environment(ProStore.self) private var pro
    @Environment(ToastCenter.self) private var toasts
    @State private var showingSubscriptions = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Lugglyph.Spacing.lg) {
                RootHeader(title: "Settings", subtitle: "Private, offline and yours to keep.") { EmptyView() }

                Button { router.sheet = .paywall } label: {
                    HStack(spacing: Lugglyph.Spacing.md) {
                        Image(systemName: "crown.fill").font(.system(size: 22))
                            .foregroundStyle(Lugglyph.Palette.inkOnCard)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pro.isPro ? "Lugglyph Pro is active" : "Lugglyph Pro").font(Lugglyph.Typeface.bodyStrong)
                            Text(pro.isPro ? "Unlimited trips unlocked." : "Unlimited trips. Free plan includes \(TripRules.freeTripLimit).")
                                .font(Lugglyph.Typeface.supporting).opacity(0.7)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(Lugglyph.Palette.inkOnCard)
                    .padding(Lugglyph.Spacing.lg)
                    .background(Lugglyph.Palette.butterYellow)
                    .paperGrain()
                    .clipShape(RoundedRectangle(cornerRadius: Lugglyph.Radius.xl, style: .continuous))
                }
                .buttonStyle(PressScale())

                group {
                    row("moon", "Appearance") { router.push(.appearance) }
                }
                group {
                    row("externaldrive", "Data & Backup") { router.push(.backup) }
                }
                group {
                    row("arrow.clockwise", "Restore Purchases") { restorePurchases() }
                    divider
                    row("creditcard", "Manage Subscription") { showingSubscriptions = true }
                }
                group {
                    linkRow("hand.raised", "Privacy Policy", .privacy)
                    divider
                    linkRow("doc.text", "Terms of Use", .terms)
                    divider
                    linkRow("envelope", "Support", .support)
                    divider
                    linkRow("info.circle", "About Lugglyph", .about)
                }
                Text("Lugglyph \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.0")")
                    .font(Lugglyph.Typeface.label)
                    .foregroundStyle(Lugglyph.Palette.textSecondary)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, Lugglyph.Spacing.xl)
            .padding(.top, Lugglyph.Spacing.md)
            .padding(.bottom, 120)
        }
        .lugglyphScreen()
        .toolbar(.hidden, for: .navigationBar)
        .manageSubscriptionsSheet(isPresented: $showingSubscriptions)
    }

    private var divider: some View {
        Divider().overlay(Lugglyph.Palette.paperCream.opacity(0.08)).padding(.leading, 52)
    }

    private func group<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0, content: content).raisedGroup()
    }

    private func rowLabel(_ icon: String, _ title: String, trailing: String) -> some View {
        let color: Color = switch icon {
        case "moon": Lugglyph.Palette.butterYellow
        case "externaldrive", "info.circle": Lugglyph.Palette.skyBlue
        case "arrow.clockwise", "hand.raised": Lugglyph.Palette.travelGreen
        case "creditcard", "envelope": Lugglyph.Palette.softPink
        default: Lugglyph.Palette.paperCream
        }
        return HStack(spacing: Lugglyph.Spacing.md) {
            Image(systemName: icon)
                .foregroundStyle(color)
                .frame(width: 24)
            Text(title).font(Lugglyph.Typeface.body)
            Spacer()
            Image(systemName: trailing).font(.system(size: 13, weight: .semibold)).foregroundStyle(Lugglyph.Palette.textSecondary)
        }
        .foregroundStyle(Lugglyph.Palette.paperCream)
        .padding(.horizontal, Lugglyph.Spacing.md)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }

    private func row(_ icon: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { rowLabel(icon, title, trailing: "chevron.right") }.buttonStyle(.plain)
    }

    private func linkRow(_ icon: String, _ title: String, _ page: InfoPage) -> some View {
        Button { router.push(.info(page)) } label: {
            rowLabel(icon, title, trailing: "chevron.right")
        }
        .buttonStyle(.plain)
    }

    private func restorePurchases() {
        Task {
            do {
                try await pro.restore()
                toasts.show(pro.isPro ? "Purchases restored" : "No purchases to restore")
            } catch {
                toasts.show("Couldn't restore purchases", systemImage: "exclamationmark.triangle.fill")
            }
        }
    }
}

// MARK: Lugglyph Pro

/// Paywall. Names, prices and trial terms come from the App Store products, never from code.
struct ProView: View {
    @Environment(ProStore.self) private var pro
    @Environment(\.dismiss) private var dismiss
    @Environment(ToastCenter.self) private var toasts
    @State private var selectedID: String?
    @State private var isWorking = false
    @State private var purchaseResult: ProPurchaseResult?
    @State private var showingSubscriptions = false

    var body: some View {
        ScrollView {
            VStack(spacing: Lugglyph.Spacing.lg) {
                Image("lugglyph_illustration_pro_suitcase")
                    .resizable().scaledToFit().frame(maxHeight: 200)
                    .accessibilityHidden(true)
                Text("Lugglyph Pro")
                    .font(Lugglyph.Typeface.script(46, relativeTo: .largeTitle))
                    .foregroundStyle(Lugglyph.Palette.paperCream)
                VStack(alignment: .leading, spacing: Lugglyph.Spacing.sm) {
                    benefit("Unlimited trips")
                    benefit("Collect exclusive luggage tag artwork")
                    benefit("High-resolution exports and the Story template")
                    benefit("Supports an independent, private app")
                }
                .paperCard()

                if pro.products.isEmpty {
                    Text(pro.isLoadingProducts ? "Loading plans…" : (pro.loadError ?? "No subscription plans are available right now."))
                        .font(Lugglyph.Typeface.supporting)
                        .foregroundStyle(Lugglyph.Palette.textSecondary)
                    Button("Try Again") { Task { await pro.loadProducts() } }
                        .buttonStyle(LugglyphButtonStyle(kind: .quiet))
                        .disabled(pro.isLoadingProducts)
                } else {
                    ForEach(pro.products, id: \.id) { product in
                        let isOn = (selectedID ?? pro.products.first?.id) == product.id
                        Button { selectedID = product.id } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(product.displayName).font(Lugglyph.Typeface.bodyStrong)
                                    Text(product.description).font(Lugglyph.Typeface.label).opacity(0.7)
                                }
                                Spacer()
                                Text(product.displayPrice).font(Lugglyph.Typeface.bodyStrong)
                            }
                            .foregroundStyle(Lugglyph.Palette.paperCream)
                            .padding(Lugglyph.Spacing.md)
                            .raisedGroup()
                            .overlay {
                                RoundedRectangle(cornerRadius: Lugglyph.Radius.lg, style: .continuous)
                                    .stroke(Lugglyph.Palette.butterYellow, lineWidth: isOn ? 2 : 0)
                            }
                        }
                        .buttonStyle(PressScale())
                        .accessibilityAddTraits(isOn ? [.isSelected] : [])
                    }
                    Button(pro.isPro ? "You're on Lugglyph Pro" : "Continue", action: purchase)
                        .buttonStyle(LugglyphButtonStyle(kind: .accent))
                        .disabled(isWorking || pro.isPro)
                    if pro.isPro {
                        Button("Manage Subscription") { showingSubscriptions = true }
                            .buttonStyle(LugglyphButtonStyle(kind: .quiet))
                    }
                }
                Button("Restore Purchases", action: restore)
                    .font(Lugglyph.Typeface.supporting)
                    .foregroundStyle(Lugglyph.Palette.textSecondary)
                    .frame(minHeight: Lugglyph.Size.minTouch)
                Text("Subscriptions renew automatically until cancelled in your App Store account settings.")
                    .font(Lugglyph.Typeface.label)
                    .foregroundStyle(Lugglyph.Palette.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(Lugglyph.Spacing.xl)
        }
        .safeAreaInset(edge: .top, alignment: .trailing, spacing: 0) {
            CircleIconButton(systemImage: "xmark", label: "Close") { dismiss() }
                .padding(.horizontal, Lugglyph.Spacing.md)
                .padding(.top, Lugglyph.Spacing.sm)
        }
        .background(Lugglyph.Palette.nightInk.ignoresSafeArea())
        .manageSubscriptionsSheet(isPresented: $showingSubscriptions)
        .sheet(item: $purchaseResult) { result in
            ProPurchaseResultSheet(result: result, onClose: {
                purchaseResult = nil
                if result == .success || result == .restored { dismiss() }
            }, onRetry: {
                purchaseResult = nil
                purchase()
            })
            .presentationDetents([.medium])
            .presentationBackground(Lugglyph.Palette.nightInk)
        }
    }

    private func benefit(_ text: String) -> some View {
        Label(text, systemImage: "checkmark.circle.fill").font(Lugglyph.Typeface.body)
    }

    private func purchase() {
        guard let product = pro.products.first(where: { $0.id == (selectedID ?? pro.products.first?.id) }) else { return }
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                switch try await pro.purchase(product) {
                case .success: purchaseResult = .success
                case .pending: toasts.show("Purchase is waiting for approval", systemImage: "clock.fill")
                case .cancelled: break
                }
            } catch {
                purchaseResult = (error as? URLError)?.code == .notConnectedToInternet ? .offline : .failed
            }
        }
    }

    private func restore() {
        Task {
            do {
                try await pro.restore()
                purchaseResult = pro.isPro ? .restored : .nothingToRestore
            } catch {
                purchaseResult = (error as? URLError)?.code == .notConnectedToInternet ? .offline : .failed
            }
        }
    }
}

// MARK: Data & Backup

struct DataBackupView: View {
    @Environment(\.modelContext) private var context
    @Environment(ToastCenter.self) private var toasts
    @Query private var trips: [Trip]

    @State private var exportDocument: LugglyphBackupDocument?
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var pending: LugglyphBackupDocument?
    @State private var feedback: BackupFeedback?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Lugglyph.Spacing.lg) {
                Image("lugglyph_illustration_backup")
                    .resizable().scaledToFit().frame(maxHeight: 180).frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                Text("Your trips are stored only on this iPhone. Export a backup file to keep a copy or move to a new device.")
                    .font(Lugglyph.Typeface.body)
                    .foregroundStyle(Lugglyph.Palette.textSecondary)
                Button { export() } label: { Label("Export Backup", systemImage: "square.and.arrow.up") }
                    .buttonStyle(LugglyphButtonStyle())
                    .disabled(trips.isEmpty)
                Button { isImporting = true } label: { Label("Import Backup", systemImage: "square.and.arrow.down") }
                    .buttonStyle(LugglyphButtonStyle(kind: .quiet))
            }
            .padding(Lugglyph.Spacing.xl)
        }
        .lugglyphScreen()
        .navigationTitle("Data & Backup")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .fileExporter(isPresented: $isExporting, document: exportDocument, contentType: .lugglyphBackup,
                      defaultFilename: "Lugglyph Backup \(Date.now.formatted(.iso8601.year().month().day()))") { result in
            switch result {
            case .success(let url): feedback = .exported(url.lastPathComponent, trips.count)
            case .failure(let error): feedback = .error(error.localizedDescription)
            }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.lugglyphBackup]) { result in
            guard case .success(let url) = result else {
                if case .failure(let error) = result { feedback = .error(error.localizedDescription) }
                return
            }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                let document = try LugglyphBackupDocument(fileWrapper: FileWrapper(url: url, options: .immediate))
                let plan = try BackupPlan.plan(version: document.backup.version,
                                               existing: trips.map(\.id),
                                               incoming: document.backup.trips.map(\.id),
                                               strategy: .keepBoth)
                if plan.conflicts.isEmpty {
                    restore(document, strategy: .keepBoth)
                } else {
                    pending = document
                }
            } catch BackupPlan.RestoreError.newerVersion {
                feedback = .error("This backup was created by a newer version of Lugglyph.")
            } catch {
                feedback = .error("This file isn’t a Lugglyph backup. Choose another file.")
            }
        }
        .alert(conflictTitle, isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })) {
            Button("Replace Existing") { if let pending { restore(pending, strategy: .replaceExisting) } }
            Button("Keep Both") { if let pending { restore(pending, strategy: .keepBoth) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(conflictMessage)
        }
        .sheet(item: $feedback) { item in
            BackupFeedbackSheet(feedback: item, onClose: { feedback = nil }, onRetry: {
                feedback = nil
                isImporting = true
            })
        }
    }

    private func export() {
        do {
            exportDocument = LugglyphBackupDocument(backup: try BackupService.makeBackup(from: context))
            isExporting = true
        } catch {
            toasts.show("Couldn't prepare the backup", systemImage: "exclamationmark.triangle.fill")
        }
    }

    private func restore(_ document: LugglyphBackupDocument, strategy: BackupPlan.Strategy) {
        do {
            let summary = try BackupService.restore(document.backup, into: context, strategy: strategy,
                                                    photoData: document.photoData(named:))
            feedback = .imported(summary.inserted)
        } catch BackupPlan.RestoreError.newerVersion {
            feedback = .error("This backup was created by a newer version of Lugglyph.")
        } catch {
            feedback = .error("Couldn’t import the backup. The file may be damaged.")
        }
        pending = nil
    }

    private var conflictCount: Int {
        guard let pending else { return 0 }
        let existingIDs = Set(trips.map(\.id))
        return Set(pending.backup.trips.map(\.id)).intersection(existingIDs).count
    }

    private var conflictTitle: String {
        "\(conflictCount) \(conflictCount == 1 ? "trip is" : "trips are") already on this iPhone"
    }

    private var conflictMessage: String {
        let incomingCount = pending?.backup.trips.count ?? 0
        let tripWord = incomingCount == 1 ? "trip" : "trips"
        return "This backup contains \(incomingCount) \(tripWord). Replace the versions on this iPhone with the backup, or keep both copies?"
    }
}
