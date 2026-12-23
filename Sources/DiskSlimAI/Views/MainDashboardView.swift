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
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(banner)
                        .font(.system(size: 11.5, weight: .semibold))
                    Spacer()
                    Button("✕") { vm.statusBanner = nil }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(Color.green.opacity(0.12))
                Divider().opacity(0.4)
            }

            Group {
                switch vm.selectedSection {
                case .overview:
                    overviewDetailView
                case .everydayMac, .aiModels, .devCaches, .duplicates:
                    categoryItemsDetailView(section: vm.selectedSection)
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
    }

    // MARK: - Top Header & Tab Pill Bar (MacGuardian-Grade Clean Popover Ergonomics)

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
                HStack(spacing: 6) {
                    Text("DiskSlim AI")
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))

                    Button {
                        vm.selectedSection = .proLicense
                    } label: {
                        Text(vm.licenseState.isPaidPro ? "PRO" : "2 GB FREE")
                            .font(.system(size: 9, weight: .heavy, design: .rounded))
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2)
                            .background((vm.licenseState.isPaidPro ? Color.mint : Color.purple).opacity(0.18), in: Capsule())
                            .foregroundStyle(vm.licenseState.isPaidPro ? .teal : .purple)
                    }
                    .buttonStyle(.plain)
                }

                Text("\(vm.volumeOverview.formattedAvailable) \(vm.lang == .de ? "frei auf" : "free on") \(vm.volumeOverview.volumeName)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Language Switcher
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

    private var tabPillBar: some View {
        HStack(spacing: 4) {
            ForEach(SidebarSection.allCases) { sec in
                let isSelected = (vm.selectedSection == sec)
                Button {
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.86)) {
                        vm.selectedSection = sec
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: sec.symbolName)
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(shortTabLabel(sec))
                            .font(.system(size: 11, weight: isSelected ? .bold : .medium))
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
            case .everydayMac: return "Alltag"
            case .aiModels: return "KI-Modelle"
            case .devCaches: return "Dev & Build"
            case .duplicates: return "Duplikate"
            case .proLicense: return "Lizenz"
            }
        }
        switch sec {
        case .overview: return "Overview"
        case .everydayMac: return "Everyday"
        case .aiModels: return "AI Models"
        case .devCaches: return "Dev/Build"
        case .duplicates: return "Duplicates"
        case .proLicense: return "License"
        }
    }

    // MARK: - Overview Dashboard

    private var overviewDetailView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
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
                        sub: vm.licenseState.isPaidPro
                            ? (vm.lang == .de ? "Pro Lifetime aktiv ✓" : "Pro Lifetime active ✓")
                            : (vm.lang == .de ? "von 2,0 GB gratis übrig" : "of 2.0 GB free quota left"),
                        tint: vm.licenseState.isPaidPro ? .mint : .purple
                    )
                }

                storageBreakdownCard

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    categoryOverviewCard(.everydayMac, section: .everydayMac, tint: .blue)
                    categoryOverviewCard(.aiModels, section: .aiModels, tint: .purple)
                    categoryOverviewCard(.devCaches, section: .devCaches, tint: .orange)
                    categoryOverviewCard(.duplicates, section: .duplicates, tint: .pink)
                }

                HStack(spacing: 6) {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundStyle(.teal)
                        .font(.system(size: 12))
                    Text(L10n.tr("safety_badge", lang: vm.lang))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 2)
            }
            .padding(14)
        }
    }

    private func metricHeroTile(title: String, value: String, sub: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(tint)
                .lineLimit(1)
            Text(sub)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.75), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(tint.opacity(0.28), lineWidth: 1)
        )
    }

    private var storageBreakdownCard: some View {
        let total = max(Int64(1), vm.totalReclaimableBytes)
        let bEveryday = vm.bytes(for: .everydayMac)
        let bAI = vm.bytes(for: .aiModels)
        let bDev = vm.bytes(for: .devCaches)
        let bDup = vm.bytes(for: .duplicates)

        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(vm.lang == .de ? "Gefundener Speicher-Ballast nach Bereich" : "Detected Reclaimable Space Breakdown")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                Spacer()
                Text("\(vm.volumeOverview.volumeName) • \(Int(vm.volumeOverview.usedFraction * 100))% \(vm.lang == .de ? "belegt" : "used")")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            GeometryReader { geo in
                let w = max(10, geo.size.width)
                HStack(spacing: 2) {
                    if vm.totalReclaimableBytes == 0 {
                        RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.18))
                    } else {
                        if bEveryday > 0 {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.blue)
                                .frame(width: max(6, w * CGFloat(bEveryday) / CGFloat(total)))
                        }
                        if bAI > 0 {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.purple)
                                .frame(width: max(6, w * CGFloat(bAI) / CGFloat(total)))
                        }
                        if bDev > 0 {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.orange)
                                .frame(width: max(6, w * CGFloat(bDev) / CGFloat(total)))
                        }
                        if bDup > 0 {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.pink)
                                .frame(width: max(6, w * CGFloat(bDup) / CGFloat(total)))
                        }
                    }
                }
            }
            .frame(height: 12)
            .clipShape(Capsule())

            HStack(spacing: 12) {
                legendDot(color: .blue, label: shortTabLabel(.everydayMac), bytes: bEveryday)
                legendDot(color: .purple, label: shortTabLabel(.aiModels), bytes: bAI)
                legendDot(color: .orange, label: shortTabLabel(.devCaches), bytes: bDev)
                legendDot(color: .pink, label: shortTabLabel(.duplicates), bytes: bDup)
            }
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.75), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
        )
    }

    private func legendDot(color: Color, label: String, bytes: Int64) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text("\(label): \(vm.formattedBytes(bytes))")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private func categoryOverviewCard(_ cat: CleanupCategory, section: SidebarSection, tint: Color) -> some View {
        let catItems = vm.items.filter { $0.category == cat }
        let catBytes = catItems.reduce(Int64(0)) { $0 + $1.sizeBytes }

        return Button {
            vm.selectedSection = section
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Image(systemName: cat.symbolName)
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundStyle(tint)
                    Text(cat.localizedTitle(lang: vm.lang))
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .lineLimit(1)
                    Spacer()
                    Text(vm.formattedBytes(catBytes))
                        .font(.system(size: 13, weight: .heavy, design: .monospaced))
                        .foregroundStyle(catBytes > 0 ? tint : .secondary)
                }

                Text(cat.localizedSubtitle(lang: vm.lang))
                    .font(.system(size: 10.8))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                HStack {
                    Text("\(catItems.count) \(vm.lang == .de ? "Elemente prüfen →" : "items to review →")")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(tint)
                    Spacer()
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .controlBackgroundColor).opacity(0.75), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(tint.opacity(0.25), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Category Items Checklist View

    private func categoryItemsDetailView(section: SidebarSection) -> some View {
        let cat = section.matchingCategory
        let listItems = vm.items(for: section)

        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(section.title(lang: vm.lang))
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    if let cat {
                        Text(cat.localizedSubtitle(lang: vm.lang))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button(L10n.tr("select_safe", lang: vm.lang)) {
                    vm.selectRecommended(in: cat)
                }
                .controlSize(.small)

                Button(L10n.tr("deselect_all", lang: vm.lang)) {
                    vm.clearSelection(in: cat)
                }
                .controlSize(.small)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)

            Divider().opacity(0.45)

            if listItems.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 30))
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
                                    .font(.system(size: 10.5))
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

    // MARK: - Pro License & MacGuardian Suite View

    private var licenseAndSuiteView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("DiskSlim AI Pro — Lifetime (Kein Abo)", systemImage: "checkmark.seal.fill")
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
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)

                    if vm.licenseState.isPaidPro {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Licensed to: \(vm.licenseState.licensedEmail ?? "Pro User")")
                                    .font(.system(size: 11.5, weight: .semibold))
                                if let masked = vm.licenseState.licenseKeyMasked {
                                    Text(masked)
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Button(vm.lang == .de ? "Lizenz trennen" : "Deactivate Key", role: .destructive) {
                                vm.deactivateLicense()
                            }
                            .controlSize(.small)
                        }
                    } else {
                        HStack(spacing: 7) {
                            TextField("DSPRO-… / MSBUN-…", text: $licenseInput)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 11.5, design: .monospaced))

                            Button(vm.lang == .de ? "Aktivieren" : "Activate") {
                                licenseFeedback = vm.activateLicense(licenseInput)
                                if vm.licenseState.isPaidPro { licenseInput = "" }
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                            .disabled(licenseInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                            Button(L10n.tr("unlock_pro", lang: vm.lang)) {
                                vm.openProCheckout()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        if let fb = licenseFeedback {
                            Text(fb)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(vm.licenseState.isPaidPro ? .green : .orange)
                        }
                    }
                }
                .padding(14)
                .background(Color(nsColor: .controlBackgroundColor).opacity(0.78), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label(
                            vm.lang == .de
                                ? "Schwester-App: MacGuardian AI (System- & KI-Angriffs-Schutzschild)"
                                : "Companion App: MacGuardian AI (Menu Bar Telemetry & AI-Attack Shield)",
                            systemImage: "shield.lefthalf.filled.badge.checkmark"
                        )
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        Spacer()
                        Button(vm.lang == .de ? "Ansehen ↗" : "Explore ↗") {
                            vm.openMacGuardianCompanion()
                        }
                        .controlSize(.small)
                    }
                    Text(
                        vm.lang == .de
                            ? "Schützt lokale Ollama/MLX-Ports im öffentlichen WLAN, erkennt unsichtbare U+E0001-MCP-Angriffe & ClickFix-Trojaner im RAM. Ein Mac-Suite-Bundle-Key (MSBUN-…) schaltet beide Apps frei!"
                            : "Locks exposed Ollama/MLX ports on public Wi-Fi, blocks invisible U+E0001 MCP prompt injections & ClickFix clipboard droppers in local RAM. One Suite Bundle key (MSBUN-…) unlocks both apps!"
                    )
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                }
                .padding(14)
                .background(Color(nsColor: .controlBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .padding(14)
        }
    }

    // MARK: - Bottom Action Bar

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
                            ? "Gratis übrig: \(vm.licenseState.formattedFreeRemaining) / 2,0 GB • Pro: 19 €"
                            : "Free left: \(vm.licenseState.formattedFreeRemaining) / 2.0 GB • Pro: €19"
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

    // MARK: - Confirmation & Pro Paywall Sheets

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
        .frame(width: 480)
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
                        vm.lang == .de
                            ? "Deine Auswahl (\(vm.formattedBytes(vm.selectedBytes))) überschreitet dein verbleibendes 2,0-GB-Gratiskontingent (\(vm.licenseState.formattedFreeRemaining))."
                            : "Your selection (\(vm.formattedBytes(vm.selectedBytes))) exceeds your remaining 2.0 GB free starter quota (\(vm.licenseState.formattedFreeRemaining))."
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
                TextField("DSPRO-… / MSBUN-…", text: $licenseInput)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11.5, design: .monospaced))
                Button(vm.lang == .de ? "Aktivieren" : "Activate") {
                    licenseFeedback = vm.activateLicense(licenseInput)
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
                        ? " Apple Pay & Karte • Lifetime Pro kaufen (19 €)"
                        : " Apple Pay & Card • Buy Lifetime Pro (€19)"
                ) {
                    vm.openProCheckout()
                }
                .buttonStyle(.borderedProminent)
                .tint(.teal)
            }
        }
        .padding(20)
        .frame(width: 490)
    }
}
