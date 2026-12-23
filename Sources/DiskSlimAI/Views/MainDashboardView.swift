import AppKit
import SwiftUI

struct MainDashboardView: View {
    @ObservedObject var vm: DiskSlimViewModel
    var isPopoverMode: Bool = true
    @State private var licenseInput: String = ""
    @State private var licenseFeedback: String? = nil

    var body: some View {
        VStack(spacing: 0) {
            topToolbarHeader
            tabPillBar
                .padding(.horizontal, 14)
                .padding(.bottom, 9)

            Divider().opacity(0.55)

            if let banner = vm.statusBanner {
                HStack(spacing: 8) {
                    Image(systemName: banner.hasPrefix("⚠️") ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        .foregroundStyle(banner.hasPrefix("⚠️") ? .orange : .green)
                    Text(banner)
                        .font(.system(size: 11.5, weight: .semibold))
                        .lineLimit(2)
                    Spacer()
                    Button("✕") { vm.statusBanner = nil }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background((banner.hasPrefix("⚠️") ? Color.orange : Color.green).opacity(0.12))
                Divider().opacity(0.4)
            }

            Group {
                switch vm.selectedSection {
                case .overview:
                    overviewDetailView
                case .cleaner:
                    cleanerItemsDetailView
                case .smartSearch:
                    smartSearchDetailView
                case .externalDrives:
                    externalDrivesDetailView
                case .recovery:
                    fileRecoveryDetailView
                case .proLicense:
                    licenseAndSuiteView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider().opacity(0.55)
            bottomActionFooter
        }
        .background(
            LinearGradient(
                colors: [Color.teal.opacity(0.05), Color(nsColor: .windowBackgroundColor)],
                startPoint: .top,
                endPoint: .center
            )
        )
        .sheet(isPresented: $vm.showTrashConfirmation) {
            trashConfirmationSheet
        }
        .sheet(isPresented: $vm.showProPaywallSheet) {
            proPaywallSheet
        }
        .sheet(isPresented: $vm.showRecoveryAddonPaywallSheet) {
            recoveryAddonPaywallSheet
        }
    }

    // MARK: - Top Header & 6-Tab Pill Bar

    private var topToolbarHeader: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(Color.teal.opacity(0.16))
                    .frame(width: 34, height: 34)
                Circle()
                    .strokeBorder(Color.teal.opacity(0.35), lineWidth: 1)
                    .frame(width: 34, height: 34)
                Image(systemName: "externaldrive.fill.badge.checkmark")
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundStyle(.teal)
            }

            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 5) {
                    Text("DiskSlim AI")
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))

                    Button {
                        vm.selectedSection = .proLicense
                    } label: {
                        Text(headerPlanBadge)
                            .font(.system(size: 9, weight: .heavy, design: .rounded))
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2)
                            .background((vm.licenseState.isPaidPro ? Color.mint : Color.purple).opacity(0.18), in: Capsule())
                            .foregroundStyle(vm.licenseState.isPaidPro ? .teal : .purple)
                    }
                    .buttonStyle(.plain)

                    Button {
                        vm.handleMacGuardianAction()
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: vm.macGuardianStatus.isInstalled ? "checkmark.shield.fill" : "arrow.down.circle.fill")
                                .font(.system(size: 9.5, weight: .bold))
                            Text(vm.macGuardianStatus.isInstalled ? "MacGuardian Co-Pilot ✓" : "MacGuardian fehlt")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                        }
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2)
                        .background((vm.macGuardianStatus.isInstalled ? Color.green : Color.orange).opacity(0.16), in: Capsule())
                        .foregroundStyle(vm.macGuardianStatus.isInstalled ? .green : .orange)
                    }
                    .buttonStyle(.plain)
                    .help(
                        vm.macGuardianStatus.isInstalled
                            ? "MacGuardian AI erkannt & gekoppelt — Klicken zum Öffnen"
                            : "MacGuardian AI für Echtzeit-Gefahrenschutz herunterladen"
                    )

                    Button {
                        vm.openFullDiskAccessSettings()
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: vm.hasFullDiskAccess ? "externaldrive.fill.badge.checkmark" : "lock.open.trianglebadge.exclamationmark")
                                .font(.system(size: 9, weight: .bold))
                            Text(vm.hasFullDiskAccess ? (vm.lang == .de ? "Vollzugriff ✓" : "Full Disk ✓") : (vm.lang == .de ? "Vollzugriff geben" : "Grant Access"))
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background((vm.hasFullDiskAccess ? Color.teal : Color.orange).opacity(0.16), in: Capsule())
                        .foregroundStyle(vm.hasFullDiskAccess ? .teal : .orange)
                    }
                    .buttonStyle(.plain)
                    .help(
                        vm.hasFullDiskAccess
                            ? "macOS Festplattenvollzugriff ist aktiv (Safari, Cookies & Papierkorb lesbar)"
                            : "Klicken, um DiskSlim AI in den macOS-Systemeinstellungen Festplattenvollzugriff zu geben"
                    )
                }

                Text("\(vm.volumeOverview.formattedAvailable) \(vm.lang == .de ? "frei auf" : "free on") \(vm.volumeOverview.volumeName)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Menu {
                ForEach(AppLanguagePreference.allCases) { pref in
                    Button {
                        vm.languagePreference = pref
                    } label: {
                        HStack {
                            Text(pref.pickerTitle(currentResolved: vm.lang))
                            if vm.languagePreference == pref {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 3.5) {
                    Image(systemName: "globe")
                        .font(.system(size: 10.5, weight: .semibold))
                    Text(vm.lang.shortBadge)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 4.5)
                .background(Color.primary.opacity(0.06), in: Capsule())
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Button {
                Task { await vm.runDeepScan() }
            } label: {
                HStack(spacing: 4) {
                    if vm.isScanning {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .bold))
                    }
                    Text(vm.isScanning ? L10n.tr("scanning", lang: vm.lang) : L10n.tr("scan_now", lang: vm.lang))
                        .font(.system(size: 11, weight: .semibold))
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(vm.isScanning)

            if isPopoverMode {
                Button {
                    vm.onOpenDetachedWindow?()
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 11, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(vm.lang == .de ? "Als großes Desktop-Fenster öffnen" : "Open full desktop window")
            }

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Image(systemName: "power")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help(vm.lang == .de ? "DiskSlim AI beenden" : "Quit DiskSlim AI")
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 9)
    }

    private var headerPlanBadge: String {
        if vm.licenseState.isRecoveryUnlocked {
            return "PRO + RECOVERY ✓"
        } else if vm.licenseState.isPaidPro {
            return "PRO CLEANER ✓"
        } else if vm.licenseState.isTrialExpired {
            return "TRIAL ENDED"
        } else {
            return "\(vm.licenseState.trialDaysRemaining)D FREE TRIAL"
        }
    }

    private var tabPillBar: some View {
        HStack(spacing: 4) {
            ForEach(SidebarSection.allCases) { sec in
                let isSelected = (vm.selectedSection == sec)
                Button {
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.86)) {
                        vm.selectedSection = sec
                        if sec == .recovery && vm.recoverableItems.isEmpty {
                            Task { await vm.runRecoveryPreviewScan() }
                        } else if sec == .externalDrives {
                            vm.refreshExternalVolumes()
                        } else if sec == .smartSearch && vm.smartSearchResults.isEmpty {
                            Task { await vm.performSmartSearch() }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: sec.symbolName)
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(shortTabLabel(sec))
                            .font(.system(size: 10.8, weight: isSelected ? .bold : .medium))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5.5)
                    .background(
                        isSelected ? Color.teal.opacity(0.20) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(isSelected ? Color.teal.opacity(0.45) : Color.clear, lineWidth: 0.8)
                    )
                    .foregroundStyle(isSelected ? .primary : .secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3.5)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func shortTabLabel(_ sec: SidebarSection) -> String {
        if vm.lang == .de {
            switch sec {
            case .overview: return "Übersicht"
            case .cleaner: return "Bereinigen"
            case .smartSearch: return "Suche"
            case .externalDrives: return "Externe"
            case .recovery: return "Rettung+"
            case .proLicense: return "Lizenz"
            }
        }
        switch sec {
        case .overview: return "Overview"
        case .cleaner: return "Cleaner"
        case .smartSearch: return "Search"
        case .externalDrives: return "Drives"
        case .recovery: return "Recovery+"
        case .proLicense: return "License"
        }
    }

    // MARK: - 1. Overview Dashboard (with MacGuardian Co-Pilot Live Strip & 5 Categories)

    private var overviewDetailView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 11) {
                macGuardianCoopBanner

                HStack(spacing: 10) {
                    metricHeroTile(
                        title: L10n.tr("reclaimable", lang: vm.lang),
                        value: vm.formattedBytes(vm.totalReclaimableBytes),
                        sub: "\(vm.items.count) \(vm.lang == .de ? "Einträge gefunden" : "items detected")",
                        tint: .teal
                    )
                    metricHeroTile(
                        title: L10n.tr("ssd_free", lang: vm.lang),
                        value: vm.volumeOverview.formattedAvailable,
                        sub: "\(vm.volumeOverview.formattedUsed) / \(vm.volumeOverview.formattedTotal)",
                        tint: .blue
                    )
                    metricHeroTile(
                        title: vm.licenseState.isPaidPro
                            ? L10n.tr("lifetime_saved", lang: vm.lang)
                            : L10n.tr("free_allowance", lang: vm.lang),
                        value: vm.licenseState.isPaidPro
                            ? vm.formattedBytes(vm.history.totalBytesReclaimedLifetime)
                            : vm.licenseState.formattedFreeRemaining,
                        sub: vm.licenseState.isRecoveryUnlocked
                            ? (vm.lang == .de ? "Pro + Recovery aktiv ✓" : "Pro + Recovery active ✓")
                            : (vm.licenseState.isPaidPro
                                ? (vm.lang == .de ? "Pro Cleaner aktiv ✓" : "Pro Cleaner active ✓")
                                : (vm.licenseState.isTrialExpired
                                    ? (vm.lang == .de ? "5-Tage-Trial beendet (Nur Vorschau)" : "5-day trial ended (Read-Only)")
                                    : (vm.lang == .de ? "\(vm.licenseState.trialDaysRemaining)T Trial (Basis-Caches ≤ 2 GB)" : "\(vm.licenseState.trialDaysRemaining)d Trial (Basic Caches ≤ 2 GB)"))),
                        tint: vm.licenseState.isPaidPro ? .mint : .purple
                    )
                }

                storageBreakdownCard

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 9), GridItem(.flexible(), spacing: 9)], spacing: 9) {
                    categoryOverviewCard(.everydayMac, tint: .blue)
                    categoryOverviewCard(.cookiesAndBrowser, tint: .cyan)
                    categoryOverviewCard(.aiModels, tint: .purple)
                    categoryOverviewCard(.devCaches, tint: .orange)
                    categoryOverviewCard(.duplicates, tint: .pink)
                    quickRecoveryFeatureCard
                }

                HStack(spacing: 6) {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundStyle(.teal)
                        .font(.system(size: 12))
                    Text(L10n.tr("safety_badge", lang: vm.lang))
                        .font(.system(size: 10.8))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
        }
    }

    private var macGuardianCoopBanner: some View {
        let installed = vm.macGuardianStatus.isInstalled
        let tint: Color = installed ? .green : .orange

        return HStack(spacing: 10) {
            Image(systemName: installed ? "shield.checkered" : "exclamationmark.shield.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(tint)

            VStack(alignment: .leading, spacing: 2) {
                if installed {
                    let ver = vm.macGuardianStatus.installedVersion.map { "v\($0)" } ?? "Live"
                    let runTxt = vm.macGuardianStatus.isRunning
                        ? (vm.lang == .de ? "Aktiv im RAM" : "Running live")
                        : (vm.lang == .de ? "Installiert & gekoppelt" : "Installed & linked")
                    Text(
                        vm.lang == .de
                            ? "MacGuardian AI Kooperation aktiv (\(ver) • \(runTxt))"
                            : "MacGuardian AI Co-Pilot Connected (\(ver) • \(runTxt))"
                    )
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    Text(
                        vm.lang == .de
                            ? "Externe Festplatten werden vor der Bereinigung automatisch mit MacGuardian auf Trojaner, ClickFix & KI-Angriffe geprüft."
                            : "External drives are automatically pre-screened with MacGuardian AI for malware, ClickFix & prompt injections before cleanup."
                    )
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                } else {
                    Text(
                        vm.lang == .de
                            ? "MacGuardian AI nicht auf diesem Mac gefunden — Download empfohlen"
                            : "MacGuardian AI Not Installed — Recommended Security Co-Pilot"
                    )
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    Text(
                        vm.lang == .de
                            ? "Lade MacGuardian AI herunter, damit beide Apps kooperieren und Gefahren auf externen Laufwerken vorab automatisch gebannt werden."
                            : "Install MacGuardian AI so both apps cooperate to detect & quarantine threats on external drives before cleaning."
                    )
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button(
                installed
                    ? (vm.lang == .de ? (vm.macGuardianStatus.isRunning ? "Fokus" : "Starten") : (vm.macGuardianStatus.isRunning ? "Focus" : "Launch"))
                    : (vm.lang == .de ? "Jetzt laden ↗" : "Download ↗")
            ) {
                vm.handleMacGuardianAction()
            }
            .buttonStyle(.borderedProminent)
            .tint(tint)
            .controlSize(.small)
        }
        .padding(11)
        .background(tint.opacity(0.09), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(tint.opacity(0.32), lineWidth: 1)
        )
    }

    private func metricHeroTile(title: String, value: String, sub: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10.8, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 19, weight: .heavy, design: .rounded))
                .foregroundStyle(tint)
                .lineLimit(1)
            Text(sub)
                .font(.system(size: 10.2))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.75), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(tint.opacity(0.28), lineWidth: 1)
        )
    }

    private var storageBreakdownCard: some View {
        let total = max(Int64(1), vm.totalReclaimableBytes)
        let bEveryday = vm.bytes(for: .everydayMac)
        let bCookies = vm.bytes(for: .cookiesAndBrowser)
        let bAI = vm.bytes(for: .aiModels)
        let bDev = vm.bytes(for: .devCaches)
        let bDup = vm.bytes(for: .duplicates)

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(vm.lang == .de ? "Gefundener Speicher-Ballast nach Bereich" : "Detected Reclaimable Space Breakdown")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                Spacer()
                Text("\(vm.volumeOverview.volumeName) • \(Int(vm.volumeOverview.usedFraction * 100))% \(vm.lang == .de ? "belegt" : "used")")
                    .font(.system(size: 10.2, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            GeometryReader { geo in
                let w = max(10, geo.size.width)
                HStack(spacing: 2) {
                    if vm.totalReclaimableBytes == 0 {
                        RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.18))
                    } else {
                        if bEveryday > 0 {
                            RoundedRectangle(cornerRadius: 4).fill(Color.blue)
                                .frame(width: max(5, w * CGFloat(bEveryday) / CGFloat(total)))
                        }
                        if bCookies > 0 {
                            RoundedRectangle(cornerRadius: 4).fill(Color.cyan)
                                .frame(width: max(5, w * CGFloat(bCookies) / CGFloat(total)))
                        }
                        if bAI > 0 {
                            RoundedRectangle(cornerRadius: 4).fill(Color.purple)
                                .frame(width: max(5, w * CGFloat(bAI) / CGFloat(total)))
                        }
                        if bDev > 0 {
                            RoundedRectangle(cornerRadius: 4).fill(Color.orange)
                                .frame(width: max(5, w * CGFloat(bDev) / CGFloat(total)))
                        }
                        if bDup > 0 {
                            RoundedRectangle(cornerRadius: 4).fill(Color.pink)
                                .frame(width: max(5, w * CGFloat(bDup) / CGFloat(total)))
                        }
                    }
                }
            }
            .frame(height: 11)
            .clipShape(Capsule())

            HStack(spacing: 10) {
                legendDot(color: .blue, label: vm.lang == .de ? "Alltag" : "App", bytes: bEveryday)
                legendDot(color: .cyan, label: "Cookies/Web", bytes: bCookies)
                legendDot(color: .purple, label: "KI/LLM", bytes: bAI)
                legendDot(color: .orange, label: "Dev", bytes: bDev)
                legendDot(color: .pink, label: vm.lang == .de ? "Duplikate" : "Dups", bytes: bDup)
            }
        }
        .padding(11)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.75), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
        )
    }

    private func legendDot(color: Color, label: String, bytes: Int64) -> some View {
        HStack(spacing: 3.5) {
            Circle().fill(color).frame(width: 6.5, height: 6.5)
            Text("\(label): \(vm.formattedBytes(bytes))")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private func categoryOverviewCard(_ cat: CleanupCategory, tint: Color) -> some View {
        let catItems = vm.items.filter { $0.category == cat }
        let catBytes = catItems.reduce(Int64(0)) { $0 + $1.sizeBytes }
        let lockedInTrial = !vm.licenseState.canCleanCategory(cat)

        return Button {
            vm.openCategoryInCleaner(cat)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: cat.symbolName)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(tint)
                    Text(cat.localizedTitle(lang: vm.lang))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .lineLimit(1)
                    if lockedInTrial {
                        Text("🔒 PRO")
                            .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Color.orange.opacity(0.18), in: Capsule())
                            .foregroundStyle(.orange)
                    }
                    Spacer()
                    Text(vm.formattedBytes(catBytes))
                        .font(.system(size: 12.5, weight: .heavy, design: .monospaced))
                        .foregroundStyle(catBytes > 0 ? tint : .secondary)
                }

                Text(cat.localizedSubtitle(lang: vm.lang))
                    .font(.system(size: 10.4))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text("\(catItems.count) \(vm.lang == .de ? "Elemente prüfen →" : "items to review →")")
                    .font(.system(size: 10.2, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .controlBackgroundColor).opacity(0.75), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(tint.opacity(0.25), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var quickRecoveryFeatureCard: some View {
        Button {
            vm.selectedSection = .recovery
            if vm.recoverableItems.isEmpty {
                Task { await vm.runRecoveryPreviewScan() }
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "lifepreserver.fill")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(.indigo)
                    Text(vm.lang == .de ? "Daten-Rettung & Rekonstruktion" : "File Recovery & Reconstruction")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .lineLimit(1)
                    Spacer()
                    Text(vm.licenseState.isRecoveryUnlocked ? "AKTIV ✓" : "+15 €")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Color.indigo.opacity(0.16), in: Capsule())
                        .foregroundStyle(.indigo)
                }

                Text(
                    vm.lang == .de
                        ? "Gelöschte Dateien, AutoSaves & beschädigte JPEG/PNG/PDF per Magic-Bytes rekonstruieren (Vorschau gratis)"
                        : "Rescue deleted files, AutoSaves & reconstruct JPEG/PNG/PDF via Magic-Bytes (free preview scan)"
                )
                .font(.system(size: 10.4))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

                Text(vm.lang == .de ? "Kostenlosen Rettungs-Scan öffnen →" : "Open free recovery preview scan →")
                    .font(.system(size: 10.2, weight: .semibold))
                    .foregroundStyle(.indigo)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .controlBackgroundColor).opacity(0.75), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Color.indigo.opacity(0.28), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 2. Cleaner Checklist View (All 5 Categories incl. Cookies & Browser Caches)

    private var cleanerItemsDetailView: some View {
        let listItems = vm.filteredCleanerItems

        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 5) {
                    categoryFilterChip(title: vm.lang == .de ? "Alle (\(vm.items.count))" : "All (\(vm.items.count))", cat: nil)
                    ForEach(CleanupCategory.allCases) { cat in
                        categoryFilterChip(title: shortCategoryChipTitle(cat), cat: cat)
                    }
                    Spacer()
                }

                HStack {
                    if vm.selectedCleanerCategoryFilter == .cookiesAndBrowser {
                        Label(
                            vm.lang == .de
                                ? "Browser-/ServiceWorker-Caches sind sicher vorausgewählt. Aktive Login-Cookies bleiben geschützt (Manuell prüfen)."
                                : "Browser/ServiceWorker caches are safely pre-selected. Active login cookies stay unchecked to protect sessions.",
                            systemImage: "lock.shield.fill"
                        )
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.teal)
                    } else {
                        Text(
                            vm.selectedCleanerCategoryFilter?.localizedSubtitle(lang: vm.lang)
                                ?? (vm.lang == .de ? "Alle erkannten Speicherfresser sortiert nach Größe" : "All detected storage hogs sorted by size")
                        )
                        .font(.system(size: 10.8))
                        .foregroundStyle(.secondary)
                    }

                    Spacer()
                    Button(L10n.tr("select_safe", lang: vm.lang)) {
                        vm.selectRecommended(in: vm.selectedCleanerCategoryFilter)
                    }
                    .controlSize(.small)

                    Button(L10n.tr("deselect_all", lang: vm.lang)) {
                        vm.clearSelection(in: vm.selectedCleanerCategoryFilter)
                    }
                    .controlSize(.small)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)

            Divider().opacity(0.45)

            if listItems.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(.teal)
                    Text(vm.lang == .de ? "Alles sauber in dieser Kategorie!" : "Everything clean in this category!")
                        .font(.system(size: 13, weight: .semibold))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(listItems) { item in
                        HStack(spacing: 10) {
                            Toggle("", isOn: Binding(
                                get: { item.isSelected },
                                set: { _ in vm.toggleItem(item.id) }
                            ))
                            .labelsHidden()

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(item.title)
                                        .font(.system(size: 12, weight: .semibold))
                                        .lineLimit(1)
                                    safetyPill(item.safety)
                                }
                                Text(item.subtitle)
                                    .font(.system(size: 10.4))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer()

                            Text(item.formattedSize)
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundStyle(item.isSelected ? .primary : .secondary)

                            Button {
                                vm.revealInFinder(item.path)
                            } label: {
                                Image(systemName: "folder")
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(.borderless)
                            .help(L10n.tr("reveal_finder", lang: vm.lang))
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
    }

    private func shortCategoryChipTitle(_ cat: CleanupCategory) -> String {
        switch cat {
        case .everydayMac: return vm.lang == .de ? "Alltag" : "Everyday"
        case .cookiesAndBrowser: return "Cookies & Web"
        case .aiModels: return vm.lang == .de ? "KI-Modelle" : "AI Models"
        case .devCaches: return "Dev & Build"
        case .duplicates: return vm.lang == .de ? "Duplikate" : "Duplicates"
        }
    }

    private func categoryFilterChip(title: String, cat: CleanupCategory?) -> some View {
        let active = (vm.selectedCleanerCategoryFilter == cat)
        return Button {
            vm.selectedCleanerCategoryFilter = cat
        } label: {
            Text(title)
                .font(.system(size: 10.5, weight: active ? .bold : .medium))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(active ? Color.teal.opacity(0.20) : Color.primary.opacity(0.05), in: Capsule())
                .foregroundStyle(active ? .teal : .secondary)
        }
        .buttonStyle(.plain)
    }

    private func safetyPill(_ safety: SafetyConfidence) -> some View {
        let (label, col): (String, Color) = {
            switch safety {
            case .safeCache: return (vm.lang == .de ? "Sicherer Cache" : "Safe Cache", .green)
            case .reviewUnused: return (vm.lang == .de ? "Inaktiv" : "Unused", .blue)
            case .manualOptIn: return (vm.lang == .de ? "Manuell prüfen" : "Manual Opt-In", .orange)
            }
        }()
        return Text(label)
            .font(.system(size: 9, weight: .bold, design: .rounded))
            .padding(.horizontal, 5.5)
            .padding(.vertical, 1.5)
            .background(col.opacity(0.15), in: Capsule())
            .foregroundStyle(col)
    }

    // MARK: - 3. Intelligent Search View (`SmartSearchEngine`)

    private var smartSearchDetailView: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.teal)
                    TextField(
                        vm.lang == .de
                            ? "Intelligente Suche: z. B. 'videos > 500mb', 'dmg älter als 30 tage', 'cookies', 'ollama'…"
                            : "Intelligent Search: e.g. 'videos > 500mb', 'dmg older than 30 days', 'cookies', 'ollama'…",
                        text: $vm.smartSearchQuery
                    )
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12))
                    .onSubmit {
                        Task { await vm.performSmartSearch() }
                    }

                    Button(vm.lang == .de ? "Suchen" : "Search") {
                        Task { await vm.performSmartSearch() }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.teal)
                    .controlSize(.small)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        quickChip("> 500 MB", query: "> 500mb")
                        quickChip(vm.lang == .de ? "Videos > 100 MB" : "Videos > 100 MB", query: "videos > 100mb")
                        quickChip(vm.lang == .de ? "Installer > 14 Tage" : "Installers > 14d", query: "dmg > 14d")
                        quickChip("Cookies & Tracker", query: "cookies")
                        quickChip("KI / Ollama", query: "ki")
                        quickChip("PDF / ZIP > 20 MB", query: "archiv > 20mb")
                        quickChip(vm.lang == .de ? "Duplikate" : "Duplicates", query: "duplikate")
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider().opacity(0.45)

            if vm.isSearching {
                VStack(spacing: 8) {
                    ProgressView()
                    Text(vm.lang == .de ? "Durchsuche Mac & externe Laufwerke intelligent…" : "Running intelligent search across Mac & external drives…")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if vm.smartSearchResults.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "sparkle.magnifyingglass")
                        .font(.system(size: 28))
                        .foregroundStyle(.teal)
                    Text(
                        vm.lang == .de
                            ? "Keine Treffer für diese Filter-Abfrage gefunden."
                            : "No matching files found for this smart query."
                    )
                    .font(.system(size: 12.5, weight: .semibold))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(vm.smartSearchResults) { hit in
                        HStack(spacing: 10) {
                            Text(hit.kindBadge)
                                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.teal.opacity(0.15), in: Capsule())
                                .foregroundStyle(.teal)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(hit.title)
                                    .font(.system(size: 12, weight: .semibold))
                                    .lineLimit(1)
                                Text(hit.locationLabel)
                                    .font(.system(size: 10.4))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer()

                            Text(hit.formattedSize)
                                .font(.system(size: 12, weight: .bold, design: .monospaced))

                            Button {
                                vm.revealInFinder(hit.path)
                            } label: {
                                Image(systemName: "folder")
                            }
                            .buttonStyle(.borderless)
                            .help(L10n.tr("reveal_finder", lang: vm.lang))

                            Button {
                                Task { await vm.moveSearchResultToTrash(hit) }
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(.red)
                            }
                            .buttonStyle(.borderless)
                            .help(vm.lang == .de ? "Sicher in den Papierkorb verschieben" : "Move safely to macOS Trash")
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
    }

    private func quickChip(_ label: String, query: String) -> some View {
        Button {
            vm.applyQuickSearchChip(query)
        } label: {
            Text(label)
                .font(.system(size: 10.5, weight: .semibold))
                .padding(.horizontal, 8.5)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.06), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 4. External Drives View (Mandatory MacGuardian Threat Pre-Check + Space Cleanup)

    private var externalDrivesDetailView: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                if vm.externalVolumes.isEmpty {
                    Label(
                        vm.lang == .de
                            ? "Kein USB-/Thunderbolt-Laufwerk unter /Volumes erkannt"
                            : "No external USB/Thunderbolt drive currently mounted",
                        systemImage: "externaldrive.badge.questionmark"
                    )
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                } else {
                    Picker(vm.lang == .de ? "Laufwerk:" : "Drive:", selection: Binding(
                        get: { vm.selectedExternalVolumePath ?? vm.externalVolumes.first?.path ?? "" },
                        set: { vm.selectedExternalVolumePath = $0 }
                    )) {
                        ForEach(vm.externalVolumes) { vol in
                            Text("💽 \(vol.name) (\(vol.formattedAvailable) frei)").tag(vol.path)
                        }
                    }
                    .frame(maxWidth: 280)
                }

                Spacer()

                Button(vm.lang == .de ? "Ordner/Drive wählen…" : "Choose Folder/Drive…") {
                    vm.chooseCustomExternalFolderForAudit()
                }
                .controlSize(.small)

                Button {
                    Task { await vm.scanSelectedExternalDrive() }
                } label: {
                    HStack(spacing: 4) {
                        if vm.isScanningExternal {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                        }
                        Text(vm.lang == .de ? "Sicherheits- & Speicher-Check" : "Security & Space Audit")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(.teal)
                .controlSize(.small)
                .disabled(vm.externalVolumes.isEmpty || vm.isScanningExternal)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider().opacity(0.45)

            if let rep = vm.externalReport {
                VStack(alignment: .leading, spacing: 8) {
                    // Phase 1 Security Pre-Check Card
                    HStack(spacing: 10) {
                        Image(systemName: rep.cooperatedWithMacGuardian ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                            .font(.system(size: 19))
                            .foregroundStyle(rep.cooperatedWithMacGuardian ? .green : .orange)

                        VStack(alignment: .leading, spacing: 2) {
                            if rep.cooperatedWithMacGuardian {
                                Text(
                                    rep.threats.isEmpty
                                        ? (vm.lang == .de
                                            ? "1. MacGuardian AI Gefahren-Vorprüfung bestanden: 0 Bedrohungen auf '\(rep.volume.name)'"
                                            : "1. MacGuardian AI Pre-Check Passed: 0 threats on '\(rep.volume.name)'")
                                        : (vm.lang == .de
                                            ? "1. MacGuardian AI hat \(rep.threatsNeutralizedCount)/\(rep.threats.count) Gefahren erkannt & vorab in Quarantäne gebannt!"
                                            : "1. MacGuardian AI caught & quarantined \(rep.threatsNeutralizedCount)/\(rep.threats.count) threats before cleanup!")
                                )
                                .font(.system(size: 11.8, weight: .bold))
                                Text(
                                    vm.lang == .de
                                        ? "Geprüft auf Tarn-Doppelendungen (.pdf.command), ClickFix-Dropper & unsichtbare KI-Prompt-Injections."
                                        : "Screened for double-extension trojans, ClickFix droppers & invisible AI prompt injections."
                                )
                                .font(.system(size: 10.3))
                                .foregroundStyle(.secondary)
                            } else {
                                Text(
                                    vm.lang == .de
                                        ? "MacGuardian AI fehlt auf diesem Mac (\(rep.threats.count) Verdachtsfälle) — Installation dringend empfohlen!"
                                        : "MacGuardian AI Not Installed (\(rep.threats.count) threats flagged) — Download Recommended!"
                                )
                                .font(.system(size: 11.8, weight: .bold))
                                .foregroundStyle(.orange)
                                Text(
                                    vm.lang == .de
                                        ? "Ohne MacGuardian AI werden Gefahren nur gemeldet, aber nicht automatisch isoliert. Jetzt kostenlos herunterladen!"
                                        : "Install MacGuardian AI to automatically quarantine external drive malware before cleaning."
                                )
                                .font(.system(size: 10.3))
                                .foregroundStyle(.secondary)
                            }
                        }

                        Spacer()

                        if rep.recommendMacGuardianDownload {
                            Button(vm.lang == .de ? "MacGuardian laden ↗" : "Get MacGuardian ↗") {
                                vm.openMacGuardianCompanion()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.orange)
                            .controlSize(.small)
                        }
                    }
                    .padding(10)
                    .background((rep.cooperatedWithMacGuardian ? Color.green : Color.orange).opacity(0.11), in: RoundedRectangle(cornerRadius: 10))
                    .padding(.horizontal, 14)
                    .padding(.top, 8)

                    if !rep.threats.isEmpty {
                        ForEach(rep.threats.prefix(4)) { t in
                            HStack(spacing: 8) {
                                Image(systemName: t.isNeutralized ? "lock.shield.fill" : "exclamationmark.octagon.fill")
                                    .foregroundStyle(t.isNeutralized ? .green : .red)
                                Text("\(t.fileName) — \(t.threatType)")
                                    .font(.system(size: 11, weight: .bold))
                                Spacer()
                                Text(t.isNeutralized ? (vm.lang == .de ? "GEBANNT (Quarantäne)" : "QUARANTINED") : (vm.lang == .de ? "UNGESCHÜTZT" : "UNQUARANTINED"))
                                    .font(.system(size: 9.5, weight: .heavy))
                                    .foregroundStyle(t.isNeutralized ? .green : .red)
                            }
                            .padding(.horizontal, 16)
                        }
                    }

                    // Phase 2 External Space Bloat List
                    HStack {
                        Text(
                            vm.lang == .de
                                ? "2. Gefundener Speicher-Ballast auf '\(rep.volume.name)' (\(vm.formattedBytes(rep.totalReclaimableBytes)))"
                                : "2. Reclaimable Space on '\(rep.volume.name)' (\(vm.formattedBytes(rep.totalReclaimableBytes)))"
                        )
                        .font(.system(size: 11.8, weight: .bold))
                        Spacer()
                        Button(vm.lang == .de ? "Laufwerk jetzt bereinigen" : "Clean Selected Drive Items") {
                            Task { await vm.cleanSelectedExternalDriveItems() }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.teal)
                        .controlSize(.small)
                        .disabled(rep.reclaimableItems.filter(\.isSelected).isEmpty)
                    }
                    .padding(.horizontal, 14)

                    if rep.reclaimableItems.isEmpty {
                        Text(vm.lang == .de ? "✓ Keine versteckten .Trashes, ._* Geisterdateien oder Duplikate gefunden." : "✓ No hidden .Trashes, ._* ghost files, or duplicates found.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 14)
                            .padding(.top, 8)
                        Spacer()
                    } else {
                        List {
                            ForEach(rep.reclaimableItems) { item in
                                HStack(spacing: 10) {
                                    Toggle("", isOn: Binding(
                                        get: { item.isSelected },
                                        set: { _ in vm.toggleExternalItem(item.id) }
                                    ))
                                    .labelsHidden()

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.title).font(.system(size: 11.8, weight: .semibold)).lineLimit(1)
                                        Text(item.subtitle).font(.system(size: 10.3)).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    Spacer()
                                    Text(item.formattedSize)
                                        .font(.system(size: 11.8, weight: .bold, design: .monospaced))
                                }
                            }
                        }
                    }
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "externaldrive.badge.shield.checkmark")
                        .font(.system(size: 32))
                        .foregroundStyle(.teal)
                    Text(
                        vm.lang == .de
                            ? "Externe Festplatten, USB-Sticks & SD-Karten sicher prüfen"
                            : "Safe External Hard Drive, USB & SD Card Check"
                    )
                    .font(.system(size: 13.5, weight: .bold))
                    Text(
                        vm.lang == .de
                            ? "Schritt 1: MacGuardian AI scannt & bannt Gefahren (Tarn-Trojaner, ClickFix, Prompt-Injections).\nSchritt 2: Versteckte .Trashes, AppleDouble (._*)-Reste & Duplikate freigeben."
                            : "Step 1: MacGuardian AI pre-screens & quarantines external threats.\nStep 2: Reclaim hidden .Trashes, AppleDouble (._*) clutter & duplicates."
                    )
                    .font(.system(size: 11.2))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 480)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    // MARK: - 5. Paid-Surcharge File Recovery & Binary Reconstruction (`+15 €` `DSREC-…`)

    private var fileRecoveryDetailView: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(vm.lang == .de ? "Daten-Rettung & Binär-Rekonstruktion" : "Data Rescue & Binary File Reconstruction")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                        Text(vm.licenseState.isRecoveryUnlocked ? "FREIGESCHALTET ✓" : "AUFPREIS +15 €")
                            .font(.system(size: 9, weight: .heavy, design: .rounded))
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2)
                            .background((vm.licenseState.isRecoveryUnlocked ? Color.green : Color.indigo).opacity(0.16), in: Capsule())
                            .foregroundStyle(vm.licenseState.isRecoveryUnlocked ? .green : .indigo)
                    }
                    Text(
                        vm.lang == .de
                            ? "Vorschau-Scan kostenlos • Rettet gelöschte Dateien & rekonstruiert JPEG/PNG/PDF aus beschädigten Fragmenten"
                            : "Free preview scan • Rescues deleted files & carves intact JPEG/PNG/PDF streams from corrupted blobs"
                    )
                    .font(.system(size: 10.4))
                    .foregroundStyle(.secondary)
                }

                Spacer()

                Button(vm.lang == .de ? "Beschädigte Datei rekonstruieren…" : "Carve Corrupted File…") {
                    vm.pickCorruptedFileForBinaryReconstruction()
                }
                .controlSize(.small)

                Button {
                    Task { await vm.runRecoveryPreviewScan() }
                } label: {
                    HStack(spacing: 4) {
                        if vm.isScanningRecovery {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                        }
                        Text(vm.lang == .de ? "Scan" : "Scan")
                    }
                }
                .controlSize(.small)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)

            Divider().opacity(0.45)

            if let savedDir = vm.lastRecoveredFolderPath {
                HStack(spacing: 8) {
                    Image(systemName: "folder.fill.badge.plus")
                        .foregroundStyle(.green)
                    Text(vm.lang == .de ? "Gerettet nach: \(savedDir)" : "Recovered to: \(savedDir)")
                        .font(.system(size: 11, weight: .semibold))
                        .lineLimit(1)
                    Spacer()
                    Button(vm.lang == .de ? "Im Finder öffnen" : "Open Folder") {
                        vm.revealInFinder(savedDir)
                    }
                    .controlSize(.mini)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color.green.opacity(0.10))
                Divider().opacity(0.35)
            }

            if vm.recoverableItems.isEmpty {
                VStack(spacing: 9) {
                    Image(systemName: "lifepreserver.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(.indigo)
                    Text(
                        vm.lang == .de
                            ? "Keine gelöschten Fragmente im Schnell-Puffer — oder wähle oben eine beschädigte Datei zur Magic-Byte-Rekonstruktion."
                            : "No deleted fragments in Trash/AutoSave — or pick a corrupted container above for Magic-Byte carving."
                    )
                    .font(.system(size: 11.8))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 460)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(vm.recoverableItems) { rec in
                        HStack(spacing: 10) {
                            if rec.originSource != .apfsSnapshotInfo {
                                Toggle("", isOn: Binding(
                                    get: { rec.isSelected },
                                    set: { _ in vm.toggleRecoverableItem(rec.id) }
                                ))
                                .labelsHidden()
                            } else {
                                Image(systemName: "clock.arrow.circlepath")
                                    .foregroundStyle(.blue)
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(rec.fileName)
                                        .font(.system(size: 11.8, weight: .semibold))
                                        .lineLimit(1)
                                    Text("\(rec.integrityPercent)% Integrität")
                                        .font(.system(size: 9, weight: .bold))
                                        .padding(.horizontal, 5.5)
                                        .padding(.vertical, 1.5)
                                        .background(Color.green.opacity(0.15), in: Capsule())
                                        .foregroundStyle(.green)
                                }
                                Text(rec.originSource.localizedLabel(lang: vm.lang))
                                    .font(.system(size: 10.3))
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if rec.sizeBytes > 0 {
                                Text(rec.formattedSize)
                                    .font(.system(size: 11.8, weight: .bold, design: .monospaced))
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }

            Divider().opacity(0.45)

            HStack {
                Text(
                    vm.lang == .de
                        ? "Zur Rettung gewählt: \(vm.selectedRecoverableCount) Datei(en) (\(vm.formattedBytes(vm.selectedRecoverableBytes)))"
                        : "Selected for recovery: \(vm.selectedRecoverableCount) file(s) (\(vm.formattedBytes(vm.selectedRecoverableBytes)))"
                )
                .font(.system(size: 11.2, weight: .semibold))

                Spacer()

                Button {
                    Task { await vm.executeFileRecoveryAndReconstruction() }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: vm.licenseState.isRecoveryUnlocked ? "lifepreserver.fill" : "lock.fill")
                        Text(
                            vm.licenseState.isRecoveryUnlocked
                                ? (vm.lang == .de ? "Jetzt retten & rekonstruieren" : "Recover & Reconstruct Now")
                                : (vm.lang == .de ? "Retten & Rekonstruieren freischalten (+15 €)" : "Unlock Recovery & Reconstruction (+€15)")
                        )
                    }
                    .font(.system(size: 11.5, weight: .bold))
                }
                .buttonStyle(.borderedProminent)
                .tint(.indigo)
                .disabled(vm.licenseState.isRecoveryUnlocked && (vm.selectedRecoverableCount == 0 || vm.isRecoveringFiles))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.indigo.opacity(0.05))
        }
    }

    // MARK: - 6. Pro License, Recovery Add-On (+€15) & MacGuardian Suite View

    private var licenseAndSuiteView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("DiskSlim AI — Offline Ed25519 Lizenz (Kein Abo)", systemImage: "checkmark.seal.fill")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.teal)
                        Spacer()
                        Text(vm.licenseState.plan.rawValue)
                            .font(.system(size: 10.5, weight: .bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2.5)
                            .background((vm.licenseState.isPaidPro ? Color.green : Color.purple).opacity(0.16), in: Capsule())
                            .foregroundStyle(vm.licenseState.isPaidPro ? .green : .purple)
                    }

                    Text(vm.licenseState.validationMessage)
                        .font(.system(size: 11.2))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 5) {
                        Image(systemName: "cpu.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.teal)
                        Text(
                            vm.lang == .de
                                ? "Kopierschutz aktiv (Hardware-gebunden an Mac-ID \(CopyProtectionGuard.shortDeviceCode(productID: "com.diskslim.ai")))"
                                : "Hardware Copy Protection active (Bound to Mac ID \(CopyProtectionGuard.shortDeviceCode(productID: "com.diskslim.ai")))"
                        )
                        .font(.system(size: 10.2, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                    }

                    HStack(spacing: 8) {
                        tierComparisonBox(
                            title: "Pro Cleaner",
                            price: "19 €",
                            desc: vm.lang == .de ? "Unbegrenzt Caches, Cookies, KI-Modelle & Externe Drives" : "Unlimited Caches, Cookies, AI Models & External Drives",
                            unlocked: vm.licenseState.isPaidPro,
                            tint: .teal
                        )
                        tierComparisonBox(
                            title: "Recovery Add-On",
                            price: "+15 € (34 €)",
                            desc: vm.lang == .de ? "Schaltet Daten-Rettung & Magic-Byte-Rekonstruktion frei (DSREC-…)" : "Unlocks Deleted File Rescue & Binary Reconstruction (DSREC-…)",
                            unlocked: vm.licenseState.isRecoveryUnlocked,
                            tint: .indigo
                        )
                    }

                    HStack(spacing: 7) {
                        TextField("DSPRO-… / DSREC-… / MSBUN-…", text: $licenseInput)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11.5, design: .monospaced))

                        Button(vm.lang == .de ? "Aktivieren" : "Activate") {
                            Task {
                                licenseFeedback = await vm.activateLicense(licenseInput)
                                if vm.licenseState.isPaidPro { licenseInput = "" }
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .disabled(licenseInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        if vm.licenseState.isPaidPro {
                            Button(vm.lang == .de ? "Trennen" : "Deactivate", role: .destructive) {
                                vm.deactivateLicense()
                            }
                            .controlSize(.small)
                        }
                    }

                    HStack(spacing: 8) {
                        if !vm.licenseState.isPaidPro {
                            Button(L10n.tr("unlock_pro", lang: vm.lang)) {
                                vm.openProCheckout()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        if !vm.licenseState.isRecoveryUnlocked {
                            Button(L10n.tr("unlock_recovery", lang: vm.lang)) {
                                vm.openRecoveryAddonCheckout()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.indigo)
                            .controlSize(.small)
                        }
                    }

                    if let fb = licenseFeedback {
                        Text(fb)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(vm.licenseState.isPaidPro ? .green : .orange)
                    }
                }
                .padding(13)
                .background(Color(nsColor: .controlBackgroundColor).opacity(0.78), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                macGuardianCoopBanner
            }
            .padding(14)
        }
    }

    private func tierComparisonBox(title: String, price: String, desc: String, unlocked: Bool, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.system(size: 11.5, weight: .bold))
                Spacer()
                Text(unlocked ? "✓ AKTIV" : price)
                    .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(unlocked ? .green : tint)
            }
            Text(desc)
                .font(.system(size: 10.2))
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.07), in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(tint.opacity(0.25), lineWidth: 1))
    }

    // MARK: - Bottom Action Footer

    private var bottomActionFooter: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1.5) {
                Text(
                    vm.lang == .de
                        ? "Ausgewählt: \(vm.formattedBytes(vm.selectedBytes)) (\(vm.selectedCount))"
                        : "Selected: \(vm.formattedBytes(vm.selectedBytes)) (\(vm.selectedCount))"
                )
                .font(.system(size: 12, weight: .bold))

                if !vm.licenseState.isPaidPro {
                    Text(
                        vm.lang == .de
                            ? "Gratis übrig: \(vm.licenseState.formattedFreeRemaining) / 2,0 GB • Pro: 19 € • Recovery: +15 €"
                            : "Free left: \(vm.licenseState.formattedFreeRemaining) / 2.0 GB • Pro: €19 • Recovery: +€15"
                    )
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if !vm.licenseState.isPaidPro {
                Button(L10n.tr("unlock_pro", lang: vm.lang)) {
                    vm.showProPaywallSheet = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Button {
                vm.requestMoveSelectedToTrash()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "trash.circle.fill")
                    Text("\(L10n.tr("move_to_trash", lang: vm.lang)) (\(vm.formattedBytes(vm.selectedBytes)))")
                }
                .font(.system(size: 11.5, weight: .bold))
            }
            .buttonStyle(.borderedProminent)
            .tint(.teal)
            .controlSize(.regular)
            .disabled(vm.selectedCount == 0 || vm.isCleaning || vm.isScanning)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    // MARK: - Confirmation, Pro Cleaner Paywall & Paid Recovery Add-On Paywall Sheets

    private var trashConfirmationSheet: some View {
        let selectedItems = vm.items.filter(\.isSelected)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "trash.circle.fill")
                    .font(.system(size: 25))
                    .foregroundStyle(.teal)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("confirm_title", lang: vm.lang))
                        .font(.system(size: 14.5, weight: .bold))
                    Text(L10n.tr("safety_badge", lang: vm.lang))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(selectedItems.prefix(25)) { item in
                        HStack {
                            Text(item.title)
                                .font(.system(size: 11.5, weight: .medium))
                                .lineLimit(1)
                            Spacer()
                            Text(item.formattedSize)
                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(10)
            }
            .frame(maxHeight: 200)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 9))

            HStack {
                Text("\(selectedItems.count) • \(vm.formattedBytes(vm.selectedBytes))")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                Spacer()
                Button(L10n.tr("cancel", lang: vm.lang)) {
                    vm.showTrashConfirmation = false
                }
                Button(L10n.tr("move_to_trash", lang: vm.lang)) {
                    Task { await vm.confirmMoveSelectedToTrash() }
                }
                .buttonStyle(.borderedProminent)
                .tint(.teal)
            }
        }
        .padding(18)
        .frame(width: 490)
    }

    private var proPaywallSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.system(size: 24))
                    .foregroundStyle(.teal)
                VStack(alignment: .leading, spacing: 2) {
                    Text(
                        vm.lang == .de
                            ? "Unbegrenzte 1-Klick-Bereinigung freischalten (19 € statt 35 €)"
                            : "Unlock Unlimited 1-Click Cleanup (€19 instead of €35)"
                    )
                    .font(.system(size: 14.5, weight: .bold))
                    Text(
                        vm.paywallReasonOverride
                            ?? (vm.lang == .de
                                ? "Deine Auswahl (\(vm.formattedBytes(vm.selectedBytes))) überschreitet dein eingeschränktes 5-Tage-Trial-Kontingent (\(vm.licenseState.formattedFreeRemaining) für Alltags- & Browser-Caches)."
                                : "Your selection (\(vm.formattedBytes(vm.selectedBytes))) exceeds your restricted 5-day trial allowance (\(vm.licenseState.formattedFreeRemaining) for Everyday & Browser Caches).")
                    )
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                }
            }

            if vm.licenseState.freeBytesRemaining > 10 * 1024 * 1024 {
                Button {
                    vm.showProPaywallSheet = false
                    vm.fitSelectionToRemainingFreeQuota()
                } label: {
                    Text(
                        vm.lang == .de
                            ? "Erstmal bis zu \(vm.licenseState.formattedFreeRemaining) kostenlos auswählen & testen"
                            : "Auto-fit selection to my remaining \(vm.licenseState.formattedFreeRemaining) free quota first"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }

            HStack(spacing: 8) {
                TextField("DSPRO-… / DSREC-… / MSBUN-…", text: $licenseInput)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11.5, design: .monospaced))
                Button(vm.lang == .de ? "Aktivieren" : "Activate") {
                    Task { licenseFeedback = await vm.activateLicense(licenseInput) }
                }
                .disabled(licenseInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            HStack {
                Button(L10n.tr("cancel", lang: vm.lang)) {
                    vm.showProPaywallSheet = false
                }
                Spacer()
                Button(
                    vm.lang == .de
                        ? " Apple Pay & Karte • Pro Cleaner kaufen (19 €)"
                        : " Apple Pay & Card • Buy Pro Cleaner (€19)"
                ) {
                    vm.openProCheckout()
                }
                .buttonStyle(.borderedProminent)
                .tint(.teal)
            }
        }
        .padding(18)
        .frame(width: 510)
    }

    private var recoveryAddonPaywallSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "lifepreserver.fill")
                    .font(.system(size: 25))
                    .foregroundStyle(.indigo)
                VStack(alignment: .leading, spacing: 2) {
                    Text(
                        vm.lang == .de
                            ? "Daten-Rettung & Datei-Rekonstruktion freischalten (+15 € Aufpreis)"
                            : "Unlock Data Rescue & Binary Reconstruction (+€15 Add-On)"
                    )
                    .font(.system(size: 14.5, weight: .bold))
                    Text(
                        vm.lang == .de
                            ? "\(vm.selectedRecoverableCount) wiederherstellbare Datei(en) (\(vm.formattedBytes(vm.selectedRecoverableBytes))) bereit zur Rettung. Die Daten-Rettung & Magic-Byte-Rekonstruktion ist ein exklusives Pro+ Add-On (DSREC-… oder MSBUN-…)."
                            : "\(vm.selectedRecoverableCount) recoverable file(s) (\(vm.formattedBytes(vm.selectedRecoverableBytes))) ready. File Recovery & Magic-Byte Reconstruction requires the paid Recovery Add-On (DSREC-… or MSBUN-…)."
                    )
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 8) {
                TextField("DSREC-… / MSBUN-…", text: $licenseInput)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11.5, design: .monospaced))
                Button(vm.lang == .de ? "Freischalten" : "Unlock") {
                    Task { licenseFeedback = await vm.activateLicense(licenseInput) }
                }
                .buttonStyle(.borderedProminent)
                .tint(.indigo)
                .disabled(licenseInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            if let fb = licenseFeedback {
                Text(fb)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(vm.licenseState.isRecoveryUnlocked ? .green : .orange)
            }

            HStack {
                Button(L10n.tr("cancel", lang: vm.lang)) {
                    vm.showRecoveryAddonPaywallSheet = false
                }
                Spacer()
                Button(
                    vm.licenseState.isPaidPro
                        ? (vm.lang == .de ? " Recovery-Upgrade freischalten (+15 €)" : " Unlock Recovery Add-On (+€15)")
                        : (vm.lang == .de ? " Pro Cleaner + Recovery Komplettpaket (34 €)" : " Buy Pro Cleaner + Recovery Complete (€34)")
                ) {
                    vm.openRecoveryAddonCheckout()
                }
                .buttonStyle(.borderedProminent)
                .tint(.indigo)
            }
        }
        .padding(18)
        .frame(width: 520)
    }
}
