import AppKit
import SwiftUI

// MARK: - Native macOS `NSVisualEffectView` Frosted HUD Glass Backdrop (Aligned 1:1 with DictateBar AI)

struct DiskSlimFrostedBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = .behindWindow
        v.state = .active
        v.isEmphasized = true
        return v
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
    }
}

struct MainDashboardView: View {
    @ObservedObject var vm: DiskSlimViewModel
    var isPopoverMode: Bool = true
    @Environment(\.colorScheme) private var colorScheme
    @State private var licenseInput: String = ""
    @State private var licenseFeedback: String? = nil
    @StateObject private var suitePromo = SuitePromoCoordinator(
        appSlug: "diskslim",
        defaultCheckoutURL: "https://macguardian.baseguard402.xyz/diskslim#pricing"
    )

    var body: some View {
        let storedTok = KeychainHelper.loadLicenseToken()
        let expiryState = suitePromo.shouldShowSubtleExpiryBar(
            isPermanentPro: vm.licenseState.isPaidPro,
            storedLicenseToken: storedTok,
            remainingTrialDays: vm.licenseState.isPaidPro ? nil : vm.licenseState.trialDaysRemaining
        )

        return VStack(spacing: 0) {
            topToolbarHeader

            tabPillBar
                .padding(.horizontal, 15)
                .padding(.bottom, 10)

            Divider().opacity(0.42)

            if expiryState.show {
                SuiteExpiryInlineHintBar(
                    coordinator: suitePromo,
                    isGerman: vm.lang == .de,
                    isExpired: expiryState.isExpired,
                    accentColor: .dsIndigo
                ) {
                    vm.showProPaywallSheet = true
                }
                Divider().opacity(0.32)
            }

            if let banner = vm.statusBanner {
                let isWarn = banner.hasPrefix("⚠️")
                HStack(spacing: 8) {
                    Image(systemName: isWarn ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        .foregroundStyle(isWarn ? .orange : Color.dsIndigo)
                    Text(banner)
                        .font(.system(size: 11.2, weight: .semibold))
                        .lineLimit(2)
                    Spacer()
                    Button("✕") { vm.statusBanner = nil }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 7.5)
                .background((isWarn ? Color.orange : Color.dsIndigo).opacity(0.13))
                Divider().opacity(0.35)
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

            if vm.selectedSection != .recovery {
                Divider().opacity(0.42)
                bottomActionFooter
            }

            SuiteSubtleCrossPromoFooter(
                coordinator: suitePromo,
                isGerman: vm.lang == .de,
                accentColor: .dsIndigo
            )
        }
        .onAppear {
            suitePromo.onViewAppear()
            let tok = KeychainHelper.loadLicenseToken()
            if suitePromo.consumeOneTimeExpirySheetTrigger(
                isPermanentPro: vm.licenseState.isPaidPro,
                storedLicenseToken: tok,
                isTrialOrQuotaExpired: vm.licenseState.isTrialExpired
            ) {
                vm.showProPaywallSheet = true
            }
        }
        .onDisappear {
            suitePromo.onViewDisappear()
        }
        .background(
            ZStack {
                DiskSlimFrostedBackground(material: .hudWindow)
                Rectangle().fill(.ultraThinMaterial)
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: isPopoverMode ? 12 : 0, style: .continuous)
                .strokeBorder(Color.white.opacity(isPopoverMode ? 0.12 : 0.06), lineWidth: 1)
                .allowsHitTesting(false)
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

    // MARK: - 1. Slim Single-Row Header (1:1 Aligned with DictateBar AI Visual Line-Up)

    private var topToolbarHeader: some View {
        HStack(spacing: 8) {
            Image(systemName: "internaldrive.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(
                    LinearGradient(colors: [.dsIndigo, .dsBlue], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .symbolEffect(.pulse, isActive: vm.isScanning || vm.isScanningCleanerDrive || vm.isScanningExternal || vm.isScanningRecovery)

            Text("DiskSlim AI")
                .font(.system(size: 14.5, weight: .semibold))

            // DictateBar-style Glowing Indigo PRO Capsule vs Orange Trial Capsule
            Button {
                withAnimation(.snappy(duration: 0.18)) {
                    vm.selectedSection = .proLicense
                }
            } label: {
                if vm.licenseState.isPaidPro {
                    Text(vm.licenseState.isRecoveryUnlocked ? "PRO+" : "PRO")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(0.5)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(Color.dsIndigo.opacity(0.24))
                                .overlay(Capsule().strokeBorder(Color.dsIndigo.opacity(0.55), lineWidth: 0.8))
                        )
                        .foregroundStyle(Color.dsIndigo)
                        .shadow(color: Color.dsIndigo.opacity(0.45), radius: 5, x: 0, y: 0)
                } else {
                    Text(headerPlanBadge)
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.22), in: Capsule())
                        .foregroundStyle(.orange)
                }
            }
            .buttonStyle(.plain)

            // Live Free Space Subtitle Pill
            Text("· \(vm.volumeOverview.formattedAvailable) \(L10n.tr("free_on", lang: vm.lang)) \(vm.volumeOverview.volumeName)")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer()

            #if !MAC_APP_STORE
            // MacGuardian Co-Pilot Status Pill
            Button {
                vm.handleMacGuardianAction()
            } label: {
                HStack(spacing: 3.5) {
                    Image(systemName: vm.macGuardianStatus.isInstalled ? "checkmark.shield.fill" : "shield.slash.fill")
                        .font(.system(size: 10, weight: .bold))
                    Text(vm.macGuardianStatus.isInstalled ? "Shield" : "Co-Pilot")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3.5)
                .background((vm.macGuardianStatus.isInstalled ? Color.dsEmerald : Color.orange).opacity(0.16), in: Capsule())
                .overlay(
                    Capsule().strokeBorder((vm.macGuardianStatus.isInstalled ? Color.dsEmerald : Color.orange).opacity(0.38), lineWidth: 0.7)
                )
                .foregroundStyle(vm.macGuardianStatus.isInstalled ? Color.dsEmerald : .orange)
            }
            .buttonStyle(.plain)
            .help(
                vm.macGuardianStatus.isInstalled
                    ? "MacGuardian AI erkannt & gekoppelt — Klicken zum Öffnen"
                    : "MacGuardian AI für Echtzeit-Gefahrenschutz herunterladen"
            )
            #endif

            // Full Disk Access / Sandbox Folder Grant Pill
            if !vm.hasFullDiskAccess {
                Button {
                    vm.openFullDiskAccessSettings()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "folder.badge.plus")
                            .font(.system(size: 9.5, weight: .bold))
                        #if MAC_APP_STORE
                        Text(vm.lang == .de ? "Ordner freigeben" : "Grant Folder")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        #else
                        Text(L10n.tr("fda_grant", lang: vm.lang))
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        #endif
                    }
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 3.5)
                    .background(Color.orange.opacity(0.18), in: Capsule())
                    .foregroundStyle(.orange)
                }
                .buttonStyle(.plain)
            }

            // DictateBar-style Language Capsule (`🌐 DE`)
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
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3.5)
                .background(Color.primary.opacity(0.07), in: Capsule())
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            // Quick Rescan Button
            Button {
                Task {
                    if vm.selectedSection == .recovery {
                        await vm.runRecoveryPreviewScan()
                    } else if vm.selectedSection == .cleaner && vm.isCleanerOnExternalDrive {
                        await vm.scanCleanerSelectedDrive()
                    } else {
                        await vm.runDeepScan()
                    }
                }
            } label: {
                Group {
                    if vm.isScanning || vm.isScanningCleanerDrive || vm.isScanningRecovery {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12, weight: .semibold))
                    }
                }
                .foregroundStyle(Color.dsIndigo)
                .frame(width: 24, height: 24)
                .background(Color.dsIndigo.opacity(0.14), in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(vm.isScanning || vm.isScanningCleanerDrive || vm.isScanningRecovery)
            .help(L10n.tr("scan_now", lang: vm.lang))

            if isPopoverMode {
                Button {
                    vm.onOpenDetachedWindow?()
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(vm.lang == .de ? "Als großes Desktop-Fenster öffnen" : "Open full desktop window")
            }

            // DictateBar-style Gear Button -> Toggles License & Setup View
            Button {
                withAnimation(.snappy(duration: 0.2)) {
                    vm.selectedSection = (vm.selectedSection == .proLicense) ? .overview : .proLicense
                }
            } label: {
                Image(systemName: vm.selectedSection == .proLicense ? "xmark.circle.fill" : "gearshape")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(vm.selectedSection == .proLicense ? Color.dsIndigo : .secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(L10n.tr("tab_license", lang: vm.lang))

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Image(systemName: "power")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(vm.lang == .de ? "DiskSlim AI beenden" : "Quit DiskSlim AI")
        }
        .padding(.horizontal, 15)
        .padding(.top, isPopoverMode ? 13 : 30)
        .padding(.bottom, 10)
    }

    private var headerPlanBadge: String {
        if vm.licenseState.isTrialExpired {
            return vm.lang == .de ? "TEST BEENDET" : "TRIAL ENDED"
        }
        return vm.lang == .de ? "\(vm.licenseState.trialDaysRemaining)T FREI" : "\(vm.licenseState.trialDaysRemaining)D FREE"
    }

    // MARK: - Frosted Indigo-Glow Segmented Navigation Bar

    private var tabPillBar: some View {
        HStack(spacing: 4) {
            ForEach(SidebarSection.allCases) { sec in
                let isSelected = (vm.selectedSection == sec)
                Button {
                    withAnimation(.snappy(duration: 0.18)) {
                        vm.selectedSection = sec
                        if sec == .recovery && vm.recoverableItems.isEmpty {
                            Task { await vm.runRecoveryPreviewScan() }
                        } else if sec == .cleaner {
                            vm.refreshExternalVolumes()
                        } else if sec == .externalDrives {
                            vm.refreshExternalVolumes()
                        } else if sec == .smartSearch && vm.smartSearchResults.isEmpty {
                            Task { await vm.performSmartSearch() }
                        }
                    }
                } label: {
                    HStack(spacing: 4.5) {
                        Image(systemName: sec.symbolName)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(isSelected ? Color.dsIndigo : .secondary)
                        Text(shortTabLabel(sec))
                            .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(isSelected ? Color.dsIndigo.opacity(0.18) : Color.clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(isSelected ? Color.dsIndigo.opacity(0.75) : Color.clear, lineWidth: 1.1)
                    )
                    .shadow(color: isSelected ? Color.dsIndigo.opacity(0.22) : .clear, radius: 4, x: 0, y: 1)
                    .foregroundStyle(isSelected ? .primary : .secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3.5)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.8)
        )
    }

    private func shortTabLabel(_ sec: SidebarSection) -> String {
        switch sec {
        case .overview: return L10n.tr("tab_overview", lang: vm.lang)
        case .cleaner: return L10n.tr("tab_cleaner", lang: vm.lang)
        case .smartSearch: return L10n.tr("tab_search", lang: vm.lang)
        case .externalDrives: return L10n.tr("tab_external", lang: vm.lang)
        case .recovery: return L10n.tr("tab_recovery", lang: vm.lang)
        case .proLicense: return L10n.tr("tab_license", lang: vm.lang)
        }
    }

    // MARK: - Shared Drive Selector Bar (Used in BOTH Bereinigung AND Recovery!)

    private func driveSelectorBar(
        title: String,
        drives: [SelectableDriveInfo],
        selectedDrive: SelectableDriveInfo,
        isBusy: Bool,
        onSelectDrive: @escaping (String) -> Void,
        onPickCustomFolder: @escaping () -> Void,
        onRefreshDrives: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                Label(title, systemImage: selectedDrive.symbolName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.dsIndigo)

                // Full Dropdown Menu Picker for all Internal + External + Custom Drives
                Menu {
                    Section(vm.lang == .de ? "Verfügbare Festplatten & Volumes" : "Available Drives & Volumes") {
                        ForEach(drives) { drv in
                            Button {
                                onSelectDrive(drv.id)
                            } label: {
                                HStack {
                                    Image(systemName: drv.symbolName)
                                    Text("\(drv.name) — \(drv.formattedAvailable) \(vm.lang == .de ? "frei" : "free") (\(drv.fileSystemType))")
                                    if drv.id == selectedDrive.id {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    }
                    Divider()
                    Button {
                        onPickCustomFolder()
                    } label: {
                        Label(
                            vm.lang == .de ? "Andere Festplatte / Ordner auswählen…" : "Choose Other Drive / Folder…",
                            systemImage: "folder.badge.plus"
                        )
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: selectedDrive.symbolName)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(Color.dsIndigo)
                        Text(selectedDrive.name)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text("· \(selectedDrive.formattedAvailable) \(vm.lang == .de ? "frei" : "free")")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4.5)
                    .background(Color.dsIndigo.opacity(0.14), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(Color.dsIndigo.opacity(0.45), lineWidth: 0.9)
                    )
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Spacer()

                if selectedDrive.totalBytes > 0 {
                    HStack(spacing: 6) {
                        Text(selectedDrive.fileSystemType)
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.primary.opacity(0.06), in: Capsule())
                            .foregroundStyle(.secondary)

                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.primary.opacity(0.10))
                                .frame(width: 58, height: 6)
                            Capsule()
                                .fill(
                                    LinearGradient(colors: [.dsIndigo, .dsBlue], startPoint: .leading, endPoint: .trailing)
                                )
                                .frame(width: max(5, 58 * selectedDrive.usedFraction), height: 6)
                        }
                    }
                }

                Button {
                    onPickCustomFolder()
                } label: {
                    HStack(spacing: 3.5) {
                        Image(systemName: "externaldrive.badge.plus")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(vm.lang == .de ? "Laufwerk…" : "Drive…")
                            .font(.system(size: 10.5, weight: .semibold))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.primary.opacity(0.06), in: Capsule())
                }
                .buttonStyle(.plain)
                .help(vm.lang == .de ? "Externe Festplatte, Partition oder Ordner im Finder wählen" : "Pick external drive, partition, or folder")

                Button {
                    onRefreshDrives()
                } label: {
                    Group {
                        if isBusy {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10.5, weight: .bold))
                        }
                    }
                    .foregroundStyle(Color.dsIndigo)
                    .frame(width: 22, height: 22)
                    .background(Color.primary.opacity(0.06), in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(isBusy)
                .help(vm.lang == .de ? "Festplattenliste aktualisieren & neu scannen" : "Refresh drives & rescan")
            }

            // 1-Click Visual Drive Pills Strip (so every connected SSD/USB/SD is visible immediately!)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(drives) { drv in
                        let active = (drv.id == selectedDrive.id)
                        Button {
                            onSelectDrive(drv.id)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: drv.symbolName)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(active ? Color.dsIndigo : .secondary)
                                Text(drv.name)
                                    .font(.system(size: 10.8, weight: active ? .semibold : .medium))
                                    .foregroundStyle(.primary)
                                if !drv.isAllDrivesAggregate {
                                    Text(drv.formattedAvailable)
                                        .font(.system(size: 9.8, weight: .medium, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                }
                                if active {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(Color.dsIndigo)
                                }
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4.5)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(active ? Color.dsIndigo.opacity(0.16) : Color.primary.opacity(0.045))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(active ? Color.dsIndigo : Color.white.opacity(0.07), lineWidth: active ? 1.3 : 0.7)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(colorScheme == .dark ? Color.black.opacity(0.20) : Color.primary.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.8)
        )
    }

    // MARK: - 1. Overview Dashboard

    private var overviewDetailView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 11) {
                macGuardianCoopBanner

                HStack(spacing: 10) {
                    metricHeroTile(
                        title: L10n.tr("reclaimable", lang: vm.lang),
                        value: vm.formattedBytes(vm.safeReclaimableBytes),
                        sub: vm.optionalReclaimableBytes > 0
                            ? "+ \(vm.formattedBytes(vm.optionalReclaimableBytes)) \(vm.lang == .de ? "optional (manuell wählen)" : "optional (manual opt-in)")"
                            : "\(vm.items.count) \(L10n.tr("items_detected", lang: vm.lang))",
                        tint: .dsIndigo
                    )
                    metricHeroTile(
                        title: L10n.tr("ssd_free", lang: vm.lang),
                        value: vm.volumeOverview.formattedAvailable,
                        sub: "\(vm.volumeOverview.formattedUsed) / \(vm.volumeOverview.formattedTotal)",
                        tint: .dsBlue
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
                                    ? (vm.lang == .de ? "5-Tage-Trial beendet" : "5-day trial ended")
                                    : (vm.lang == .de ? "\(vm.licenseState.trialDaysRemaining)T Trial (≤ 2 GB)" : "\(vm.licenseState.trialDaysRemaining)d Trial (≤ 2 GB)"))),
                        tint: vm.licenseState.isPaidPro ? .dsEmerald : .dsCyan
                    )
                }

                storageBreakdownCard

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 9), GridItem(.flexible(), spacing: 9)], spacing: 9) {
                    categoryOverviewCard(.everydayMac, tint: .dsBlue)
                    categoryOverviewCard(.cookiesAndBrowser, tint: .dsCyan)
                    categoryOverviewCard(.aiModels, tint: .dsIndigo)
                    categoryOverviewCard(.devCaches, tint: .orange)
                    categoryOverviewCard(.duplicates, tint: .pink)
                    quickRecoveryFeatureCard
                }

                HStack(spacing: 6) {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundStyle(Color.dsIndigo)
                        .font(.system(size: 11.5))
                    Text(L10n.tr("safety_badge", lang: vm.lang))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(15)
        }
    }

    @ViewBuilder
    private var macGuardianCoopBanner: some View {
        #if MAC_APP_STORE
        let granted = vm.hasFullDiskAccess
        let tint: Color = granted ? .dsEmerald : .dsIndigo
        HStack(spacing: 10) {
            Image(systemName: granted ? "checkmark.shield.fill" : "folder.badge.plus")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(
                    granted
                        ? (vm.lang == .de ? "100 % Lokaler Apple-Sandbox-Schutz aktiv" : "100% On-Device Apple Sandbox Protection Active")
                        : (vm.lang == .de ? "Benutzerordner für vollständigen Tiefenscan freigeben" : "Grant Home Folder for Complete Deep Scan")
                )
                .font(.system(size: 11.8, weight: .semibold))
                Text(
                    granted
                        ? (vm.lang == .de ? "Alle Analysen laufen lokal auf deinem Mac · Universal mit iPhone & iPad." : "All scans run locally on your Mac · Universal with iPhone & iPad.")
                        : (vm.lang == .de ? "Wähle einmal deinen Benutzerordner oder eine Festplatte aus, um Caches & Duplikate zu scannen." : "Select your Home folder or drive once to scan caches & duplicates inside the App Sandbox.")
                )
                .font(.system(size: 10.3))
                .foregroundStyle(.secondary)
            }
            Spacer()
            if !granted {
                Button(vm.lang == .de ? "Ordner wählen…" : "Select Folder…") {
                    vm.openFullDiskAccessSettings()
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.dsIndigo)
                .controlSize(.small)
            }
        }
        .padding(10.5)
        .background(tint.opacity(0.11), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(tint.opacity(0.32), lineWidth: 0.9))
        #else
        let installed = vm.macGuardianStatus.isInstalled
        let tint: Color = installed ? .dsIndigo : .orange

        HStack(spacing: 10) {
            Image(systemName: installed ? "shield.checkered" : "exclamationmark.shield.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(tint)

            VStack(alignment: .leading, spacing: 2) {
                if installed {
                    let ver = vm.macGuardianStatus.installedVersion.map { "v\($0)" } ?? "Live"
                    Text("\(L10n.tr("mg_banner_ok_title", lang: vm.lang)) (\(ver))")
                        .font(.system(size: 11.8, weight: .semibold))
                    Text(L10n.tr("mg_banner_ok_sub", lang: vm.lang))
                        .font(.system(size: 10.3))
                        .foregroundStyle(.secondary)
                } else {
                    Text(L10n.tr("mg_banner_miss_title", lang: vm.lang))
                        .font(.system(size: 11.8, weight: .semibold))
                    Text(L10n.tr("mg_banner_miss_sub", lang: vm.lang))
                        .font(.system(size: 10.3))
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
        .padding(10.5)
        .background(tint.opacity(0.11), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(tint.opacity(0.32), lineWidth: 0.9)
        )
        #endif
    }

    private func metricHeroTile(title: String, value: String, sub: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3.5) {
            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 18.5, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
                .lineLimit(1)
            Text(sub)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(tint.opacity(0.28), lineWidth: 0.9)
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
                Text(L10n.tr("breakdown_title", lang: vm.lang))
                    .font(.system(size: 11.8, weight: .semibold))
                Spacer()
                Text("\(vm.volumeOverview.volumeName) · \(Int(vm.volumeOverview.usedFraction * 100))% \(vm.lang == .de ? "belegt" : "used")")
                    .font(.system(size: 10.2, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            GeometryReader { geo in
                let w = max(10, geo.size.width)
                HStack(spacing: 2) {
                    if vm.totalReclaimableBytes == 0 {
                        RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.12))
                    } else {
                        if bEveryday > 0 {
                            RoundedRectangle(cornerRadius: 4).fill(Color.dsBlue)
                                .frame(width: max(5, w * CGFloat(bEveryday) / CGFloat(total)))
                        }
                        if bCookies > 0 {
                            RoundedRectangle(cornerRadius: 4).fill(Color.dsCyan)
                                .frame(width: max(5, w * CGFloat(bCookies) / CGFloat(total)))
                        }
                        if bAI > 0 {
                            RoundedRectangle(cornerRadius: 4).fill(Color.dsIndigo)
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
            .frame(height: 9)
            .clipShape(Capsule())

            HStack(spacing: 10) {
                legendDot(color: .dsBlue, label: vm.lang == .de ? "Alltag" : "App", bytes: bEveryday)
                legendDot(color: .dsCyan, label: "Cookies/Web", bytes: bCookies)
                legendDot(color: .dsIndigo, label: "KI/LLM", bytes: bAI)
                legendDot(color: .orange, label: "Dev", bytes: bDev)
                legendDot(color: .pink, label: vm.lang == .de ? "Duplikate" : "Dups", bytes: bDup)
            }
        }
        .padding(11)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.white.opacity(0.075), lineWidth: 0.8)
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
            vm.selectedCleanerDrivePath = SelectableDriveInfo.internalBootID
            vm.openCategoryInCleaner(cat)
        } label: {
            VStack(alignment: .leading, spacing: 5.5) {
                HStack {
                    Image(systemName: cat.symbolName)
                        .font(.system(size: 13.5, weight: .semibold))
                        .symbolRenderingMode(.monochrome)
                        .foregroundStyle(tint)
                    Text(cat.localizedTitle(lang: vm.lang))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if lockedInTrial {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.orange)
                    }
                    Spacer()
                    Text(vm.formattedBytes(catBytes))
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(catBytes > 0 ? tint : .secondary)
                }

                Text(cat.localizedSubtitle(lang: vm.lang))
                    .font(.system(size: 10.2))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text("\(catItems.count) \(L10n.tr("items_review", lang: vm.lang))")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .padding(10.5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.075), lineWidth: 0.8)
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
            VStack(alignment: .leading, spacing: 5.5) {
                HStack {
                    Image(systemName: "lifepreserver.fill")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(Color.dsIndigo)
                    Text(L10n.tr("recovery_card_title", lang: vm.lang))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer()
                    Text(vm.licenseState.isRecoveryUnlocked ? "AKTIV ✓" : "+15 €")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Color.dsIndigo.opacity(0.20), in: Capsule())
                        .foregroundStyle(Color.dsIndigo)
                }

                Text(L10n.tr("recovery_card_sub", lang: vm.lang))
                    .font(.system(size: 10.2))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text(L10n.tr("recovery_card_cta", lang: vm.lang))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.dsIndigo)
            }
            .padding(10.5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.dsIndigo.opacity(0.11), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.dsIndigo.opacity(0.38), lineWidth: 1.0)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 2. Bereinigung (`Cleaner`) View WITH Dedicated Festplatten-Auswahl!

    private var cleanerItemsDetailView: some View {
        let poolItems = vm.activeCleanerItems
        let listItems = vm.filteredCleanerItems

        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                // NEW: Festplatten-Auswahl right inside Bereinigung!
                driveSelectorBar(
                    title: vm.lang == .de ? "Festplatte:" : "Target Drive:",
                    drives: vm.availableCleanerDrives,
                    selectedDrive: vm.activeSelectedCleanerDrive,
                    isBusy: vm.isScanning || vm.isScanningCleanerDrive,
                    onSelectDrive: { vm.selectCleanerDrive($0) },
                    onPickCustomFolder: { vm.chooseCustomDriveForCleaner() },
                    onRefreshDrives: {
                        vm.refreshExternalVolumes()
                        Task {
                            if vm.isCleanerOnExternalDrive {
                                await vm.scanCleanerSelectedDrive()
                            } else {
                                await vm.runDeepScan()
                            }
                        }
                    }
                )

                // If cleaning an External Drive, display live MacGuardian Security Pre-Check badge right here
                if vm.isCleanerOnExternalDrive, let extRep = vm.cleanerExternalReport {
                    HStack(spacing: 7) {
                        Image(systemName: extRep.threats.isEmpty ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                            .foregroundStyle(extRep.threats.isEmpty ? Color.dsEmerald : .orange)
                            .font(.system(size: 11.5, weight: .semibold))
                        Text(
                            extRep.threats.isEmpty
                                ? (vm.lang == .de
                                    ? "MacGuardian-Vorprüfung bestanden: 0 Bedrohungen auf '\(extRep.volume.name)' • .Trashes, ._* & Duplikate bereit"
                                    : "MacGuardian Pre-Check passed: 0 threats on '\(extRep.volume.name)' • .Trashes, ._* & duplicates ready")
                                : (vm.lang == .de
                                    ? "MacGuardian hat \(extRep.threatsNeutralizedCount)/\(extRep.threats.count) Bedrohung(en) auf '\(extRep.volume.name)' isoliert!"
                                    : "MacGuardian isolated \(extRep.threatsNeutralizedCount)/\(extRep.threats.count) threat(s) on '\(extRep.volume.name)'!")
                        )
                        .font(.system(size: 10.4, weight: .medium))
                        .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5.5)
                    .background((extRep.threats.isEmpty ? Color.dsEmerald : Color.orange).opacity(0.10), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                HStack(spacing: 5) {
                    categoryFilterChip(title: vm.lang == .de ? "Alle (\(poolItems.count))" : "All (\(poolItems.count))", cat: nil)
                    ForEach(CleanupCategory.allCases) { cat in
                        categoryFilterChip(title: shortCategoryChipTitle(cat), cat: cat)
                    }
                    Spacer()

                    Button(L10n.tr("select_safe", lang: vm.lang)) {
                        vm.selectRecommended(in: vm.selectedCleanerCategoryFilter)
                    }
                    .font(.system(size: 10.5, weight: .semibold))
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.dsIndigo)

                    Text("·").foregroundStyle(.tertiary)

                    Button(L10n.tr("deselect_all", lang: vm.lang)) {
                        vm.clearSelection(in: vm.selectedCleanerCategoryFilter)
                    }
                    .font(.system(size: 10.5, weight: .medium))
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }

                if vm.selectedCleanerCategoryFilter == .cookiesAndBrowser && !vm.isCleanerOnExternalDrive {
                    Label(
                        vm.lang == .de
                            ? "Browser-/ServiceWorker-Caches sind sicher vorausgewählt. Aktive Login-Cookies bleiben geschützt."
                            : "Browser/ServiceWorker caches are safely pre-selected. Active login cookies stay unchecked.",
                        systemImage: "lock.shield.fill"
                    )
                    .font(.system(size: 10.3, weight: .medium))
                    .foregroundStyle(Color.dsIndigo)
                }
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 10)

            Divider().opacity(0.38)

            if vm.isScanningCleanerDrive || vm.isScanning {
                VStack(spacing: 9) {
                    ProgressView()
                    Text(
                        vm.lang == .de
                            ? "Analysiere Speicherfresser auf '\(vm.activeSelectedCleanerDrive.name)'…"
                            : "Scanning reclaimable storage on '\(vm.activeSelectedCleanerDrive.name)'…"
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if listItems.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(Color.dsIndigo)
                    Text(
                        vm.lang == .de
                            ? "Alles sauber auf '\(vm.activeSelectedCleanerDrive.name)' in dieser Kategorie!"
                            : "Everything clean on '\(vm.activeSelectedCleanerDrive.name)' in this category!"
                    )
                    .font(.system(size: 12.5, weight: .semibold))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(listItems) { item in
                            cleanerGlassRow(item)
                        }
                    }
                    .padding(14)
                }
            }
        }
    }

    private func cleanerGlassRow(_ item: ReclaimableItem) -> some View {
        let isExpanded = vm.isItemExpanded(item.id)
        let hasExpandableDetail = item.hasSubItems || !item.associatedPaths.isEmpty
        let rowHighlighted = item.effectiveSelectedTargetCount > 0

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Toggle("", isOn: Binding(
                    get: { rowHighlighted },
                    set: { _ in vm.toggleItem(item.id) }
                ))
                .labelsHidden()
                .tint(Color.dsIndigo)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(item.title)
                            .font(.system(size: 12, weight: .semibold))
                            .lineLimit(1)
                        safetyPill(item.safety)

                        if item.hasSubItems {
                            Button {
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    vm.toggleExpandItem(item.id)
                                }
                            } label: {
                                HStack(spacing: 3.5) {
                                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                                        .font(.system(size: 8.5, weight: .bold))
                                    Text("\(item.selectedSubItems.count)/\(item.subItems.count)")
                                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                }
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(Color.dsIndigo.opacity(0.16), in: Capsule())
                                .foregroundStyle(Color.dsIndigo)
                            }
                            .buttonStyle(.plain)
                            .help(vm.lang == .de ? "Einzelne Projekt-Ordner aufklappen & wählen" : "Expand & select individual project folders")
                        } else if !item.associatedPaths.isEmpty {
                            Button {
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    vm.toggleExpandItem(item.id)
                                }
                            } label: {
                                HStack(spacing: 3.5) {
                                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                                        .font(.system(size: 8.5, weight: .bold))
                                    Text("+\(item.associatedPaths.count) Layer")
                                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                }
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(Color.dsIndigo.opacity(0.14), in: Capsule())
                                .foregroundStyle(Color.dsIndigo)
                            }
                            .buttonStyle(.plain)
                            .help(vm.lang == .de ? "Exklusive Ollama-Layer-Pfade anzeigen (geteilte Layer bleiben unberührt)" : "Preview exclusive Ollama layer blobs (shared blobs remain untouched)")
                        }
                    }
                    Text(item.subtitle)
                        .font(.system(size: 10.3))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .help(item.path)
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    if hasExpandableDetail {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            vm.toggleExpandItem(item.id)
                        }
                    }
                }

                Spacer()

                Text(item.formattedDisplaySize)
                    .font(.system(size: 11.8, weight: .bold, design: .monospaced))
                    .foregroundStyle(rowHighlighted ? Color.dsIndigo : .secondary)

                if hasExpandableDetail {
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            vm.toggleExpandItem(item.id)
                        }
                    } label: {
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(Color.dsIndigo)
                            .frame(width: 24, height: 24)
                            .background(Color.dsIndigo.opacity(0.11), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .help(vm.lang == .de ? "Unterelemente & Pfade ein-/ausklappen" : "Expand/collapse sub-targets & paths")
                }

                Button {
                    vm.quickPreviewFile(item.path)
                } label: {
                    Image(systemName: "eye")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.dsIndigo)
                        .frame(width: 24, height: 24)
                        .background(Color.dsIndigo.opacity(0.11), in: Circle())
                }
                .buttonStyle(.plain)
                .help(vm.lang == .de ? "QuickLook-Sofortvorschau" : "QuickLook Preview")

                Button {
                    vm.revealInFinder(item.path)
                } label: {
                    Image(systemName: "folder")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .background(Color.primary.opacity(0.05), in: Circle())
                }
                .buttonStyle(.plain)
                .help(L10n.tr("reveal_finder", lang: vm.lang))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)

            if isExpanded && item.hasSubItems {
                Divider().opacity(0.28).padding(.horizontal, 11)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Button {
                            vm.applySubItemPreset(parentID: item.id, onlyStaleKeepRecentWarm: true, selectAll: false)
                        } label: {
                            Label(L10n.tr("keep_active_warm", lang: vm.lang), systemImage: "flame.fill")
                                .font(.system(size: 9.8, weight: .semibold))
                                .padding(.horizontal, 7.5)
                                .padding(.vertical, 3)
                                .background(Color.dsEmerald.opacity(0.15), in: Capsule())
                                .foregroundStyle(Color.dsEmerald)
                        }
                        .buttonStyle(.plain)

                        Button {
                            vm.applySubItemPreset(parentID: item.id, onlyStaleKeepRecentWarm: false, selectAll: true)
                        } label: {
                            Text(vm.lang == .de ? "Alle wählen" : "Select All")
                                .font(.system(size: 9.8, weight: .semibold))
                                .padding(.horizontal, 7.5)
                                .padding(.vertical, 3)
                                .background(Color.dsIndigo.opacity(0.14), in: Capsule())
                                .foregroundStyle(Color.dsIndigo)
                        }
                        .buttonStyle(.plain)

                        Button {
                            vm.applySubItemPreset(parentID: item.id, onlyStaleKeepRecentWarm: false, selectAll: false)
                        } label: {
                            Text(L10n.tr("deselect_all", lang: vm.lang))
                                .font(.system(size: 9.8, weight: .medium))
                                .padding(.horizontal, 7.5)
                                .padding(.vertical, 3)
                                .background(Color.primary.opacity(0.06), in: Capsule())
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)

                        Spacer()
                    }
                    .padding(.bottom, 2)

                    ForEach(item.subItems) { sub in
                        HStack(spacing: 8) {
                            Toggle("", isOn: Binding(
                                get: { sub.isSelected },
                                set: { _ in vm.toggleSubItem(parentID: item.id, subItemID: sub.id) }
                            ))
                            .labelsHidden()
                            .controlSize(.small)
                            .tint(Color.dsIndigo)

                            VStack(alignment: .leading, spacing: 1.5) {
                                HStack(spacing: 5) {
                                    Text(sub.title)
                                        .font(.system(size: 11.2, weight: .semibold))
                                        .lineLimit(1)
                                    if sub.isActiveRecentBuild {
                                        Text(L10n.tr("active_warm_pill", lang: vm.lang))
                                            .font(.system(size: 8.6, weight: .bold, design: .rounded))
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(Color.dsEmerald.opacity(0.16), in: Capsule())
                                            .foregroundStyle(Color.dsEmerald)
                                    }
                                }
                                Text(SafeCleanupExecutor.abbreviateHomePath(sub.path))
                                    .font(.system(size: 9.8, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .help(sub.subtitle)
                            }

                            Spacer()

                            Text(sub.formattedSize)
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(sub.isSelected ? Color.dsIndigo : .secondary)

                            Button {
                                vm.revealInFinder(sub.path)
                            } label: {
                                Image(systemName: "folder")
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 21, height: 21)
                                    .background(Color.primary.opacity(0.05), in: Circle())
                            }
                            .buttonStyle(.plain)
                            .help(sub.path)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4.5)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(sub.isSelected ? Color.dsIndigo.opacity(0.08) : Color.primary.opacity(0.03))
                        )
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            } else if isExpanded && !item.associatedPaths.isEmpty {
                Divider().opacity(0.28).padding(.horizontal, 11)
                VStack(alignment: .leading, spacing: 3.5) {
                    Text(
                        vm.lang == .de
                            ? "Manifest + exklusive Gewicht-Layer (von anderen Modellen genutzte Layer bleiben geschützt):"
                            : "Manifest + exclusive weight blobs (layers shared with other models stay untouched):"
                    )
                    .font(.system(size: 9.8, weight: .semibold))
                    .foregroundStyle(.secondary)

                    Text(SafeCleanupExecutor.abbreviateHomePath(item.path))
                        .font(.system(size: 9.7, design: .monospaced))
                        .foregroundStyle(Color.dsIndigo)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    ForEach(item.associatedPaths, id: \.self) { blobPath in
                        Text("↳ " + SafeCleanupExecutor.abbreviateHomePath(blobPath))
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(rowHighlighted ? Color.dsIndigo.opacity(0.11) : Color.primary.opacity(0.045))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(rowHighlighted ? Color.dsIndigo.opacity(0.38) : Color.white.opacity(0.065), lineWidth: 0.8)
        )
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
                .font(.system(size: 10.5, weight: active ? .semibold : .medium))
                .padding(.horizontal, 8.5)
                .padding(.vertical, 4)
                .background(active ? Color.dsIndigo.opacity(0.20) : Color.primary.opacity(0.05), in: Capsule())
                .overlay(
                    Capsule().strokeBorder(active ? Color.dsIndigo.opacity(0.6) : Color.clear, lineWidth: 0.8)
                )
                .foregroundStyle(active ? Color.dsIndigo : .secondary)
        }
        .buttonStyle(.plain)
    }

    private func safetyPill(_ safety: SafetyConfidence) -> some View {
        let (label, col): (String, Color) = {
            switch safety {
            case .safeCache: return (L10n.tr("pill_safe", lang: vm.lang), .dsEmerald)
            case .reviewUnused: return (L10n.tr("pill_unused", lang: vm.lang), .dsBlue)
            case .manualOptIn: return (L10n.tr("pill_manual", lang: vm.lang), .orange)
            }
        }()
        return Text(label)
            .font(.system(size: 9, weight: .bold, design: .rounded))
            .padding(.horizontal, 5.5)
            .padding(.vertical, 1.5)
            .background(col.opacity(0.16), in: Capsule())
            .foregroundStyle(col)
    }

    // MARK: - 3. Intelligent Search & Visual Space Lens View (`SmartSearchEngine` + `Space Lens`)

    private var smartSearchDetailView: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Picker("", selection: $vm.showSpaceLensInSearchTab) {
                        Text(vm.lang == .de ? "🔎 Intelligente Suche" : "🔎 Smart Search").tag(false)
                        Text(vm.lang == .de ? "📊 Space Lens (Ordner-Röntgen)" : "📊 Space Lens (Folder Map)").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: vm.showSpaceLensInSearchTab) { _, isLens in
                        if isLens && vm.spaceLensNodes.isEmpty {
                            let home = (vm.sandboxGrantedHomeURL ?? FileManager.default.homeDirectoryForCurrentUser).path
                            Task { await vm.loadSpaceLens(at: home) }
                        }
                    }
                }

                if vm.showSpaceLensInSearchTab {
                    HStack(spacing: 6) {
                        Button {
                            vm.navigateSpaceLensUp()
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 10.5, weight: .bold))
                                .padding(5)
                                .background(Color.primary.opacity(0.07), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .help(vm.lang == .de ? "Eine Ordnerebene höher" : "Up one folder")

                        Text(vm.spaceLensPath)
                            .font(.system(size: 10.8, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.head)

                        Spacer()

                        ForEach([
                            (vm.lang == .de ? "Home" : "Home", FileManager.default.homeDirectoryForCurrentUser.path),
                            ("Library", FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library").path),
                            ("Downloads", FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads").path)
                        ], id: \.0) { label, p in
                            Button(label) {
                                Task { await vm.loadSpaceLens(at: p) }
                            }
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.dsIndigo.opacity(0.14), in: Capsule())
                            .foregroundStyle(Color.dsIndigo)
                            .buttonStyle(.plain)
                        }
                    }
                } else {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(Color.dsIndigo)
                        TextField(
                            L10n.tr("search_placeholder", lang: vm.lang),
                            text: $vm.smartSearchQuery
                        )
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12))
                        .onSubmit {
                            Task { await vm.performSmartSearch() }
                        }

                        Button(L10n.tr("search_btn", lang: vm.lang)) {
                            Task { await vm.performSmartSearch() }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.dsIndigo)
                        .controlSize(.small)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            quickChip("> 500 MB", query: "> 500mb")
                            quickChip("Videos > 100 MB", query: "videos > 100mb")
                            quickChip(vm.lang == .de ? "Installer > 14 Tage" : "Installers > 14d", query: "dmg > 14d")
                            quickChip("Cookies & Tracker", query: "cookies")
                            quickChip("KI / Ollama", query: "ki")
                            quickChip("PDF / ZIP > 20 MB", query: "archiv > 20mb")
                            quickChip(vm.lang == .de ? "Duplikate" : "Duplicates", query: "duplikate")
                        }
                    }
                }
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 10)

            Divider().opacity(0.38)

            if vm.showSpaceLensInSearchTab {
                if vm.isScanningSpaceLens {
                    VStack(spacing: 8) {
                        ProgressView()
                        Text(vm.lang == .de ? "Berechne visuelle Ordner-Größen…" : "Measuring visual folder sizes…")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if vm.spaceLensNodes.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "chart.bar.xaxis")
                            .font(.system(size: 28))
                            .foregroundStyle(Color.dsIndigo)
                        Text(vm.lang == .de ? "Keine großen Unterordner (> 256 KB) in diesem Pfad." : "No large items (> 256 KB) in this folder.")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 6) {
                            ForEach(vm.spaceLensNodes) { node in
                                HStack(spacing: 10) {
                                    Image(systemName: node.isDirectory ? "folder.fill" : "doc.fill")
                                        .foregroundStyle(node.isDirectory ? Color.dsIndigo : Color.dsCyan)
                                        .frame(width: 18)

                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(node.name)
                                                .font(.system(size: 12, weight: .semibold))
                                                .lineLimit(1)
                                            Spacer()
                                            Text(node.formattedSize)
                                                .font(.system(size: 11.8, weight: .bold, design: .monospaced))
                                                .foregroundStyle(Color.dsIndigo)
                                        }
                                        GeometryReader { geo in
                                            ZStack(alignment: .leading) {
                                                Capsule().fill(Color.primary.opacity(0.08))
                                                Capsule()
                                                    .fill(LinearGradient(colors: [.dsIndigo, .dsCyan], startPoint: .leading, endPoint: .trailing))
                                                    .frame(width: max(8, geo.size.width * node.fractionOfParent))
                                            }
                                        }
                                        .frame(height: 6)
                                    }

                                    if node.isDirectory {
                                        Button {
                                            Task { await vm.loadSpaceLens(at: node.path) }
                                        } label: {
                                            Image(systemName: "chevron.right.circle.fill")
                                                .foregroundStyle(Color.dsIndigo)
                                        }
                                        .buttonStyle(.plain)
                                        .help(vm.lang == .de ? "Ordner öffnen (Drill-Down)" : "Drill into folder")
                                    } else {
                                        Button {
                                            vm.quickPreviewFile(node.path)
                                        } label: {
                                            Image(systemName: "eye")
                                                .foregroundStyle(Color.dsIndigo)
                                        }
                                        .buttonStyle(.plain)
                                        .help("QuickLook")
                                    }

                                    Button {
                                        vm.revealInFinder(node.path)
                                    } label: {
                                        Image(systemName: "folder")
                                            .foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.plain)

                                    if SafeCleanupExecutor.isPathSafeToTrash(node.path) {
                                        Button {
                                            Task { await vm.trashSpaceLensNode(node) }
                                        } label: {
                                            Image(systemName: "trash")
                                                .foregroundStyle(.red)
                                        }
                                        .buttonStyle(.plain)
                                        .help(vm.lang == .de ? "Sicher in den Papierkorb" : "Move safely to Trash")
                                    }
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 8)
                                .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.065), lineWidth: 0.8)
                                )
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    if node.isDirectory {
                                        Task { await vm.loadSpaceLens(at: node.path) }
                                    }
                                }
                            }
                        }
                        .padding(14)
                    }
                }
            } else if vm.isSearching {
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
                        .foregroundStyle(Color.dsIndigo)
                    Text(
                        vm.lang == .de
                            ? "Keine Treffer für diese Filter-Abfrage gefunden."
                            : "No matching files found for this smart query."
                    )
                    .font(.system(size: 12.5, weight: .semibold))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(vm.smartSearchResults) { hit in
                            HStack(spacing: 10) {
                                Text(hit.kindBadge)
                                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.dsIndigo.opacity(0.18), in: Capsule())
                                    .foregroundStyle(Color.dsIndigo)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(hit.title)
                                        .font(.system(size: 12, weight: .semibold))
                                        .lineLimit(1)
                                    Text(hit.locationLabel)
                                        .font(.system(size: 10.3))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }

                                Spacer()

                                Text(hit.formattedSize)
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))

                                Button {
                                    vm.quickPreviewFile(hit.path)
                                } label: {
                                    Image(systemName: "eye")
                                        .foregroundStyle(Color.dsIndigo)
                                }
                                .buttonStyle(.plain)
                                .help("QuickLook")

                                Button {
                                    vm.revealInFinder(hit.path)
                                } label: {
                                    Image(systemName: "folder")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .help(L10n.tr("reveal_finder", lang: vm.lang))

                                Button {
                                    Task { await vm.moveSearchResultToTrash(hit) }
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundStyle(.red)
                                }
                                .buttonStyle(.plain)
                                .help(vm.lang == .de ? "Sicher in den Papierkorb verschieben" : "Move safely to macOS Trash")
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.065), lineWidth: 0.8)
                            )
                        }
                    }
                    .padding(14)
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

    // MARK: - 4. External Drives Security & Audit View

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
                .tint(Color.dsIndigo)
                .controlSize(.small)
                .disabled(vm.externalVolumes.isEmpty || vm.isScanningExternal)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 10)

            Divider().opacity(0.38)

            if let rep = vm.externalReport {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        Image(systemName: rep.cooperatedWithMacGuardian ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                            .font(.system(size: 19))
                            .foregroundStyle(rep.cooperatedWithMacGuardian ? Color.dsEmerald : .orange)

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
                                .font(.system(size: 11.8, weight: .semibold))
                                Text(
                                    vm.lang == .de
                                        ? "Geprüft auf Tarn-Doppelendungen (.pdf.command), ClickFix-Dropper & unsichtbare KI-Prompt-Injections."
                                        : "Screened for double-extension trojans, ClickFix droppers & invisible AI prompt injections."
                                )
                                .font(.system(size: 10.2))
                                .foregroundStyle(.secondary)
                            } else {
                                Text(
                                    vm.lang == .de
                                        ? "MacGuardian AI fehlt auf diesem Mac (\(rep.threats.count) Verdachtsfälle) — Installation empfohlen!"
                                        : "MacGuardian AI Not Installed (\(rep.threats.count) threats flagged) — Download Recommended!"
                                )
                                .font(.system(size: 11.8, weight: .semibold))
                                .foregroundStyle(.orange)
                            }
                        }

                        Spacer()

                        #if !MAC_APP_STORE
                        if rep.recommendMacGuardianDownload {
                            Button(vm.lang == .de ? "MacGuardian laden ↗" : "Get MacGuardian ↗") {
                                vm.openMacGuardianCompanion()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.orange)
                            .controlSize(.small)
                        }
                        #endif
                    }
                    .padding(10)
                    .background((rep.cooperatedWithMacGuardian ? Color.dsEmerald : Color.orange).opacity(0.11), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .padding(.horizontal, 15)
                    .padding(.top, 8)

                    if !rep.threats.isEmpty {
                        ForEach(rep.threats.prefix(4)) { t in
                            HStack(spacing: 8) {
                                Image(systemName: t.isNeutralized ? "lock.shield.fill" : "exclamationmark.octagon.fill")
                                    .foregroundStyle(t.isNeutralized ? Color.dsEmerald : .red)
                                Text("\(t.fileName) — \(t.threatType)")
                                    .font(.system(size: 11, weight: .bold))
                                Spacer()
                                Text(t.isNeutralized ? (vm.lang == .de ? "GEBANNT (Quarantäne)" : "QUARANTINED") : (vm.lang == .de ? "UNGESCHÜTZT" : "UNQUARANTINED"))
                                    .font(.system(size: 9.5, weight: .heavy))
                                    .foregroundStyle(t.isNeutralized ? Color.dsEmerald : .red)
                            }
                            .padding(.horizontal, 16)
                        }
                    }

                    HStack {
                        Text(
                            vm.lang == .de
                                ? "2. Gefundener Speicher-Ballast auf '\(rep.volume.name)' (\(vm.formattedBytes(rep.totalReclaimableBytes)))"
                                : "2. Reclaimable Space on '\(rep.volume.name)' (\(vm.formattedBytes(rep.totalReclaimableBytes)))"
                        )
                        .font(.system(size: 11.8, weight: .semibold))
                        Spacer()
                        Button(vm.lang == .de ? "Laufwerk jetzt bereinigen" : "Clean Selected Drive Items") {
                            Task { await vm.cleanSelectedExternalDriveItems() }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.dsIndigo)
                        .controlSize(.small)
                        .disabled(rep.reclaimableItems.filter(\.isSelected).isEmpty)
                    }
                    .padding(.horizontal, 15)

                    if rep.reclaimableItems.isEmpty {
                        Text(vm.lang == .de ? "✓ Keine versteckten .Trashes, ._* Geisterdateien oder Duplikate gefunden." : "✓ No hidden .Trashes, ._* ghost files, or duplicates found.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 15)
                            .padding(.top, 8)
                        Spacer()
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 6) {
                                ForEach(rep.reclaimableItems) { item in
                                    HStack(spacing: 10) {
                                        Toggle("", isOn: Binding(
                                            get: { item.isSelected },
                                            set: { _ in vm.toggleExternalItem(item.id) }
                                        ))
                                        .labelsHidden()
                                        .tint(Color.dsIndigo)

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.title).font(.system(size: 11.8, weight: .semibold)).lineLimit(1)
                                            Text(item.subtitle).font(.system(size: 10.3)).foregroundStyle(.secondary).lineLimit(1)
                                        }
                                        Spacer()
                                        Text(item.formattedSize)
                                            .font(.system(size: 11.8, weight: .bold, design: .monospaced))
                                            .foregroundStyle(item.isSelected ? Color.dsIndigo : .secondary)
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 8)
                                    .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .strokeBorder(Color.white.opacity(0.065), lineWidth: 0.8)
                                    )
                                }
                            }
                            .padding(14)
                        }
                    }
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "externaldrive.badge.shield.checkmark")
                        .font(.system(size: 32))
                        .foregroundStyle(Color.dsIndigo)
                    Text(
                        vm.lang == .de
                            ? "Externe Festplatten, USB-Sticks & SD-Karten sicher prüfen"
                            : "Safe External Hard Drive, USB & SD Card Check"
                    )
                    .font(.system(size: 13.5, weight: .semibold))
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

    // MARK: - 5. Recovery View WITH Dedicated Festplatten-Auswahl & DictateBar Hero CTA!

    private var fileRecoveryDetailView: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                // NEW: Festplatten-Auswahl right inside Recovery!
                driveSelectorBar(
                    title: vm.lang == .de ? "Rettungs-Laufwerk:" : "Recovery Drive:",
                    drives: vm.availableRecoveryDrives,
                    selectedDrive: vm.activeSelectedRecoveryDrive,
                    isBusy: vm.isScanningRecovery,
                    onSelectDrive: { vm.selectRecoveryDrive($0) },
                    onPickCustomFolder: { vm.chooseCustomDriveForRecovery() },
                    onRefreshDrives: {
                        vm.refreshExternalVolumes()
                        Task { await vm.runRecoveryPreviewScan() }
                    }
                )

                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Text(vm.lang == .de ? "Daten-Rettung & Magic-Byte-Rekonstruktion" : "Data Rescue & Binary Reconstruction")
                            .font(.system(size: 12, weight: .semibold))
                        Text(vm.licenseState.isRecoveryUnlocked ? "PRO+ AKTIV ✓" : "ADD-ON +15 €")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2)
                            .background((vm.licenseState.isRecoveryUnlocked ? Color.dsEmerald : Color.dsIndigo).opacity(0.20), in: Capsule())
                            .foregroundStyle(vm.licenseState.isRecoveryUnlocked ? Color.dsEmerald : Color.dsIndigo)
                    }

                    Spacer()

                    Button {
                        vm.pickCorruptedFileForBinaryReconstruction()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "wand.and.stars")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text(vm.lang == .de ? "Beschädigte Datei / Image rekonstruieren…" : "Carve Corrupted File / Image…")
                                .font(.system(size: 10.5, weight: .semibold))
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(Color.dsIndigo.opacity(0.14), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.dsIndigo.opacity(0.45), lineWidth: 0.8))
                        .foregroundStyle(Color.dsIndigo)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 10)

            Divider().opacity(0.38)

            if let savedDir = vm.lastRecoveredFolderPath {
                HStack(spacing: 8) {
                    Image(systemName: "folder.fill.badge.plus")
                        .foregroundStyle(Color.dsEmerald)
                    Text(vm.lang == .de ? "Gerettet nach: \(savedDir)" : "Recovered to: \(savedDir)")
                        .font(.system(size: 11, weight: .semibold))
                        .lineLimit(1)
                    Spacer()
                    Button(vm.lang == .de ? "Im Finder öffnen" : "Open Folder") {
                        vm.revealInFinder(savedDir)
                    }
                    .controlSize(.mini)
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 6.5)
                .background(Color.dsEmerald.opacity(0.12))
                Divider().opacity(0.35)
            }

            if vm.isScanningRecovery {
                VStack(spacing: 9) {
                    ProgressView()
                    Text(
                        vm.lang == .de
                            ? "Durchsuche '\(vm.activeSelectedRecoveryDrive.name)' nach gelöschten Dateien & Fragmenten…"
                            : "Scanning '\(vm.activeSelectedRecoveryDrive.name)' for deleted files & recoverable streams…"
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if vm.recoverableItems.isEmpty {
                VStack(spacing: 9) {
                    Image(systemName: "lifepreserver.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(Color.dsIndigo)
                    Text(
                        vm.lang == .de
                            ? "Keine gelöschten Fragmente auf '\(vm.activeSelectedRecoveryDrive.name)' gefunden — wechsle oben die Festplatte oder wähle eine beschädigte Datei zur Magic-Byte-Rekonstruktion."
                            : "No deleted fragments found on '\(vm.activeSelectedRecoveryDrive.name)' — switch drives above or pick a corrupted container for Magic-Byte carving."
                    )
                    .font(.system(size: 11.6))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 470)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(vm.recoverableItems) { rec in
                            HStack(spacing: 10) {
                                if rec.originSource != .apfsSnapshotInfo {
                                    Toggle("", isOn: Binding(
                                        get: { rec.isSelected },
                                        set: { _ in vm.toggleRecoverableItem(rec.id) }
                                    ))
                                    .labelsHidden()
                                    .tint(Color.dsIndigo)
                                } else {
                                    Image(systemName: "clock.arrow.circlepath")
                                        .foregroundStyle(Color.dsBlue)
                                }

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(rec.fileName)
                                            .font(.system(size: 11.8, weight: .semibold))
                                            .lineLimit(1)
                                        Text("\(rec.integrityPercent)%")
                                            .font(.system(size: 9, weight: .bold, design: .rounded))
                                            .padding(.horizontal, 5.5)
                                            .padding(.vertical, 1.5)
                                            .background(Color.dsEmerald.opacity(0.16), in: Capsule())
                                            .foregroundStyle(Color.dsEmerald)
                                    }
                                    Text("\(vm.driveBadgeForSourcePath(rec.sourcePath)) · \(rec.originSource.localizedLabel(lang: vm.lang))")
                                        .font(.system(size: 10.2))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }

                                Spacer()

                                if rec.sizeBytes > 0 {
                                    Text(rec.formattedSize)
                                        .font(.system(size: 11.8, weight: .bold, design: .monospaced))
                                        .foregroundStyle(rec.isSelected ? Color.dsIndigo : .secondary)
                                }

                                if rec.originSource != .apfsSnapshotInfo && rec.carveOffset == nil {
                                    Button {
                                        vm.quickPreviewFile(rec.sourcePath)
                                    } label: {
                                        Image(systemName: "eye")
                                            .font(.system(size: 11))
                                            .foregroundStyle(Color.dsIndigo)
                                    }
                                    .buttonStyle(.plain)
                                    .help(vm.lang == .de ? "QuickLook-Vorschau vor der Rettung" : "QuickLook Preview before rescue")
                                }
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(rec.isSelected ? Color.dsIndigo.opacity(0.11) : Color.primary.opacity(0.045))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(rec.isSelected ? Color.dsIndigo.opacity(0.38) : Color.white.opacity(0.065), lineWidth: 0.8)
                            )
                        }
                    }
                    .padding(14)
                }
            }

            Divider().opacity(0.42)

            // DictateBar-style Indigo->Blue Gradient Hero Footer for Recovery
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(
                        vm.lang == .de
                            ? "Zur Rettung gewählt: \(vm.selectedRecoverableCount) Datei(en)"
                            : "Selected for rescue: \(vm.selectedRecoverableCount) file(s)"
                    )
                    .font(.system(size: 11.8, weight: .semibold))
                    Text("\(vm.activeSelectedRecoveryDrive.name) · \(vm.formattedBytes(vm.selectedRecoverableBytes))")
                        .font(.system(size: 10.2))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    Task { await vm.executeFileRecoveryAndReconstruction() }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: vm.licenseState.isRecoveryUnlocked ? "lifepreserver.fill" : "lock.fill")
                            .font(.system(size: 12.5, weight: .semibold))
                        Text(
                            vm.licenseState.isRecoveryUnlocked
                                ? (vm.lang == .de ? "Jetzt retten & rekonstruieren" : "Recover & Reconstruct Now")
                                : (vm.lang == .de ? "Daten-Rettung freischalten" : "Unlock Data Recovery")
                        )
                        .font(.system(size: 12.5, weight: .semibold))

                        Text(vm.licenseState.isRecoveryUnlocked ? vm.formattedBytes(vm.selectedRecoverableBytes) : "+15 €")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2.5)
                            .background(Color.white.opacity(0.20), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8.5)
                    .background(
                        LinearGradient(colors: [.dsIndigo, .dsBlue], startPoint: .leading, endPoint: .trailing)
                    )
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .shadow(color: Color.dsIndigo.opacity(0.28), radius: 7, x: 0, y: 3)
                }
                .buttonStyle(.plain)
                .disabled(vm.licenseState.isRecoveryUnlocked && (vm.selectedRecoverableCount == 0 || vm.isRecoveringFiles))
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 10)
        }
    }

    // MARK: - 6. Pro License, Recovery Add-On (+€15) & Mac Suite View

    @ViewBuilder
    private var licenseAndSuiteView: some View {
        #if MAC_APP_STORE
        macAppStoreUniversalProView
        #else
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("DiskSlim AI — Offline Ed25519 Lizenz (Kein Abo)", systemImage: "checkmark.seal.fill")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(Color.dsIndigo)
                        Spacer()
                        Text(vm.licenseState.plan.rawValue)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2.5)
                            .background((vm.licenseState.isPaidPro ? Color.dsEmerald : Color.dsIndigo).opacity(0.18), in: Capsule())
                            .foregroundStyle(vm.licenseState.isPaidPro ? Color.dsEmerald : Color.dsIndigo)
                    }

                    Text(vm.licenseState.validationMessage)
                        .font(.system(size: 11.2))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 5) {
                        Image(systemName: "cpu.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(Color.dsIndigo)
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
                            tint: .dsBlue
                        )
                        tierComparisonBox(
                            title: "Recovery Add-On",
                            price: "+15 € (34 €)",
                            desc: vm.lang == .de ? "Schaltet Daten-Rettung & Magic-Byte-Rekonstruktion frei (DSREC-…)" : "Unlocks Deleted File Rescue & Binary Reconstruction (DSREC-…)",
                            unlocked: vm.licenseState.isRecoveryUnlocked,
                            tint: .dsIndigo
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
                        .tint(Color.dsIndigo)
                        .controlSize(.small)
                        .disabled(licenseInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        if vm.licenseState.isPaidPro {
                            Button(vm.lang == .de ? "Trennen" : "Deactivate", role: .destructive) {
                                vm.deactivateLicense()
                            }
                            .controlSize(.small)
                        }
                    }

                    Divider().opacity(0.3)

                    SuiteStrictOfflineToggleRow(
                        coordinator: suitePromo,
                        isGerman: vm.lang == .de
                    )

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
                            .tint(Color.dsIndigo)
                            .controlSize(.small)
                        }
                    }

                    if let fb = licenseFeedback {
                        Text(fb)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(vm.licenseState.isPaidPro ? Color.dsEmerald : .orange)
                    }
                }
                .padding(13)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.8)
                )

                macGuardianCoopBanner
            }
            .padding(15)
        }
        #endif
    }

    #if MAC_APP_STORE
    private var macAppStoreUniversalProView: some View {
        let store = DiskSlimStoreKitManager.shared
        let de = (vm.lang == .de)
        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("DiskSlim AI Universal Pro (Mac + iPhone + iPad)", systemImage: "crown.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Color.dsIndigo)
                        Spacer()
                        Text(store.isProUnlocked ? store.activePlanBadge : "FREE")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2.5)
                            .background((store.isProUnlocked ? Color.dsEmerald : Color.orange).opacity(0.20), in: Capsule())
                            .foregroundStyle(store.isProUnlocked ? Color.dsEmerald : .orange)
                    }

                    Text(
                        de
                            ? "Universal-Kauf über deine Apple-ID: Einmal freischalten — unbegrenzt Speicher bereinigen & Daten retten auf Mac, iPhone und iPad!"
                            : "Universal Purchase via your Apple ID: Unlock once — enjoy unlimited cleanup & data recovery across Mac, iPhone, and iPad!"
                    )
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)

                    HStack(spacing: 9) {
                        masPlanTile(
                            title: de ? "Monats-Pass" : "Monthly Pass",
                            sub: de ? "Flexibel · Jederzeit kündbar" : "Flexible · Cancel anytime",
                            price: store.displayPrice(for: DiskSlimStoreKitManager.monthlyProductID, fallbackDE: "2,99 € / Monat", fallbackEN: "$2.99 / mo", isGerman: de),
                            productID: DiskSlimStoreKitManager.monthlyProductID
                        )
                        masPlanTile(
                            title: de ? "Jahres-Pro (3T gratis)" : "Yearly Pro (3d Free)",
                            sub: de ? "Bestseller · Jederzeit kündbar" : "Most Popular · Cancel anytime",
                            price: store.displayPrice(for: DiskSlimStoreKitManager.yearlyProductID, fallbackDE: "14,99 € / Jahr", fallbackEN: "$14.99 / yr", isGerman: de),
                            productID: DiskSlimStoreKitManager.yearlyProductID
                        )
                        masPlanTile(
                            title: "Lifetime Universal",
                            sub: de ? "Einmalkauf · Mac + iOS" : "One-time · Mac + iOS",
                            price: store.displayPrice(for: DiskSlimStoreKitManager.lifetimeProductID, fallbackDE: "24,99 €", fallbackEN: "$24.99", isGerman: de),
                            productID: DiskSlimStoreKitManager.lifetimeProductID
                        )
                    }

                    if let err = store.lastErrorMessage {
                        Text(err)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.orange)
                    }

                    HStack(spacing: 14) {
                        Button(de ? "Käufe wiederherstellen" : "Restore Purchases") {
                            Task {
                                if await store.restorePurchases(isGerman: de) {
                                    vm.syncMASStoreKitLicense()
                                    vm.statusBanner = de ? "✓ App-Store-Kauf wiederhergestellt!" : "✓ App Store purchase restored!"
                                }
                            }
                        }
                        .controlSize(.small)

                        Spacer()

                        Link(de ? "Nutzungsbedingungen (EULA)" : "Terms of Use (EULA)",
                             destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                            .font(.system(size: 10.5))
                        Link(de ? "Datenschutz" : "Privacy Policy",
                             destination: URL(string: "https://macguardian.baseguard402.xyz/diskslim/privacy")!)
                            .font(.system(size: 10.5))
                    }
                }
                .padding(14)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Color.white.opacity(0.09), lineWidth: 0.9))

                macGuardianCoopBanner
            }
            .padding(15)
        }
    }

    private func masPlanTile(title: String, sub: String, price: String, productID: String) -> some View {
        let store = DiskSlimStoreKitManager.shared
        let de = (vm.lang == .de)
        return VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 12, weight: .bold))
            Text(sub).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
            Text(price).font(.system(size: 13.5, weight: .bold, design: .rounded)).foregroundStyle(Color.dsIndigo)
            Button(de ? "Auswählen" : "Choose") {
                Task {
                    if await store.purchase(productID: productID, isGerman: de) {
                        vm.syncMASStoreKitLicense()
                        vm.showProPaywallSheet = false
                        vm.showRecoveryAddonPaywallSheet = false
                        vm.statusBanner = de ? "✓ DiskSlim AI Universal Pro aktiviert!" : "✓ DiskSlim AI Universal Pro unlocked!"
                    }
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.dsIndigo)
            .controlSize(.small)
            .disabled(store.isLoading)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.dsIndigo.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.dsIndigo.opacity(0.35), lineWidth: 0.9))
    }
    #endif

    private func tierComparisonBox(title: String, price: String, desc: String, unlocked: Bool, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.system(size: 11.5, weight: .semibold))
                Spacer()
                Text(unlocked ? "✓ AKTIV" : price)
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .foregroundStyle(unlocked ? Color.dsEmerald : tint)
            }
            Text(desc)
                .font(.system(size: 10.2))
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.09), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(tint.opacity(0.28), lineWidth: 0.9))
    }

    // MARK: - DictateBar-Style Indigo->Blue Gradient Hero Bottom Footer

    private var bottomActionFooter: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 5) {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.dsIndigo)
                    Text("\(vm.activeSelectedCleanerDrive.name) · \(L10n.tr("selected_label", lang: vm.lang)): \(vm.selectedCount)")
                        .font(.system(size: 11.5, weight: .semibold))
                }

                if !vm.licenseState.isPaidPro {
                    Text(
                        vm.lang == .de
                            ? "Gratis übrig: \(vm.licenseState.formattedFreeRemaining) / 2,0 GB · Pro: 19 € · Recovery: +15 €"
                            : "Free left: \(vm.licenseState.formattedFreeRemaining) / 2.0 GB · Pro: €19 · Recovery: +€15"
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
                HStack(spacing: 8) {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 12, weight: .semibold))
                    Text(L10n.tr("move_to_trash", lang: vm.lang))
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(vm.formattedBytes(vm.selectedBytes))
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2.5)
                        .background(Color.white.opacity(0.20), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 8.5)
                .background(
                    LinearGradient(
                        colors: vm.selectedCount == 0
                            ? [Color.secondary.opacity(0.35), Color.secondary.opacity(0.25)]
                            : [Color.dsIndigo, Color.dsBlue],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .shadow(color: vm.selectedCount == 0 ? .clear : Color.dsIndigo.opacity(0.28), radius: 7, x: 0, y: 3)
            }
            .buttonStyle(.plain)
            .disabled(vm.selectedCount == 0 || vm.isCleaning || vm.isScanning || vm.isScanningCleanerDrive)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 10)
    }

    // MARK: - Confirmation & Paywall Sheets

    private var trashConfirmationSheet: some View {
        let previewTargets = vm.previewTrashTargets
        return VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 10) {
                Image(systemName: "trash.circle.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(Color.dsIndigo)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(L10n.tr("confirm_title", lang: vm.lang)) (\(vm.activeSelectedCleanerDrive.name))")
                        .font(.system(size: 14.5, weight: .bold))
                    Text(L10n.tr("safety_badge", lang: vm.lang))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    vm.copyTrashPreviewPathsToClipboard()
                } label: {
                    Label(
                        L10n.tr(vm.copiedPreviewPathsToast ? "paths_copied" : "copy_paths", lang: vm.lang),
                        systemImage: vm.copiedPreviewPathsToast ? "checkmark" : "doc.on.doc"
                    )
                    .font(.system(size: 10.5, weight: .semibold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4.5)
                    .background(Color.primary.opacity(0.07), in: Capsule())
                }
                .buttonStyle(.plain)
            }

            Text(
                vm.lang == .de
                    ? "Exakte Pfad-Vorschau (\(previewTargets.count) Ziele — alle Pfade werden ausschließlich via FileManager.trashItem verschoben):"
                    : "Exact Trash Target Preview (\(previewTargets.count) targets — moved strictly via FileManager.trashItem):"
            )
            .font(.system(size: 10.6, weight: .semibold))
            .foregroundStyle(.secondary)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(previewTargets) { target in
                        VStack(alignment: .leading, spacing: 2.5) {
                            HStack(spacing: 8) {
                                Text(target.title)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .lineLimit(1)
                                Spacer()
                                Text(target.formattedSize)
                                    .font(.system(size: 11.3, weight: .bold, design: .monospaced))
                                    .foregroundStyle(Color.dsIndigo)
                                Button {
                                    vm.revealInFinder(target.rawPath)
                                } label: {
                                    Image(systemName: "folder")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                        .frame(width: 20, height: 20)
                                        .background(Color.primary.opacity(0.06), in: Circle())
                                }
                                .buttonStyle(.plain)
                                .help(L10n.tr("reveal_finder", lang: vm.lang) + ": " + target.rawPath)
                            }

                            Text(target.displayPath)
                                .font(.system(size: 10.1, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                                .help(target.rawPath)

                            if !target.associatedExclusivePaths.isEmpty {
                                ForEach(target.associatedExclusivePaths, id: \.self) { assocPath in
                                    Text("↳ " + assocPath)
                                        .font(.system(size: 9.6, design: .monospaced))
                                        .foregroundStyle(.tertiary)
                                        .textSelection(.enabled)
                                }
                            }
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                }
                .padding(8)
            }
            .frame(minHeight: 150, maxHeight: 310)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

            HStack {
                Text("\(previewTargets.count) · \(vm.formattedBytes(vm.selectedBytes))")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                Spacer()
                Button(L10n.tr("cancel", lang: vm.lang)) {
                    vm.showTrashConfirmation = false
                }
                Button(L10n.tr("move_to_trash", lang: vm.lang)) {
                    Task { await vm.confirmMoveSelectedToTrash() }
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.dsIndigo)
            }
        }
        .padding(18)
        .frame(width: 610)
    }

    @ViewBuilder
    private var proPaywallSheet: some View {
        #if MAC_APP_STORE
        VStack(spacing: 0) {
            macAppStoreUniversalProView
            HStack {
                Spacer()
                Button(L10n.tr("cancel", lang: vm.lang)) { vm.showProPaywallSheet = false }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .frame(width: 590, height: 360)
        #else
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.system(size: 24))
                    .foregroundStyle(Color.dsIndigo)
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

            if vm.licenseState.freeBytesRemaining > 10 * 1024 * 1024 && !vm.isCleanerOnExternalDrive {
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

            SuitePaywallLivePromoBanner(
                coordinator: suitePromo,
                isGerman: vm.lang == .de,
                accentColor: .dsIndigo
            )

            HStack {
                Button(L10n.tr("cancel", lang: vm.lang)) {
                    vm.showProPaywallSheet = false
                }
                Spacer()
                Button(
                    vm.lang == .de
                        ? " Apple Pay & Karte · Pro Cleaner kaufen (19 €)"
                        : " Apple Pay & Card · Buy Pro Cleaner (€19)"
                ) {
                    vm.openProCheckout()
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.dsIndigo)
            }
        }
        .padding(18)
        .frame(width: 510)
        #endif
    }

    @ViewBuilder
    private var recoveryAddonPaywallSheet: some View {
        #if MAC_APP_STORE
        VStack(spacing: 0) {
            macAppStoreUniversalProView
            HStack {
                Spacer()
                Button(L10n.tr("cancel", lang: vm.lang)) { vm.showRecoveryAddonPaywallSheet = false }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .frame(width: 590, height: 360)
        #else
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "lifepreserver.fill")
                    .font(.system(size: 25))
                    .foregroundStyle(Color.dsIndigo)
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
                .tint(Color.dsIndigo)
                .disabled(licenseInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            if let fb = licenseFeedback {
                Text(fb)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(vm.licenseState.isRecoveryUnlocked ? Color.dsEmerald : .orange)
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
                .tint(Color.dsIndigo)
            }
        }
        .padding(18)
        .frame(width: 520)
        #endif
    }
}
