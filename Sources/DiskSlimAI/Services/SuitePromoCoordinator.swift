import AppKit
import Foundation
import SwiftUI

// MARK: - Zero-Telemetry Live Suite Promo, Subtle Expiry Hint & Sister-App Discovery Engine

struct SuiteRemotePromoPayload: Codable, Sendable {
    struct PromoInfo: Codable, Sendable {
        var enabled: Bool = true
        var campaign_id: String = "launch20_2027"
        var code: String = "LAUNCH20"
        var discount_percent: Int = 20
        var badge_de: String = "🎁 LAUNCH20 (-20 %)"
        var badge_en: String = "🎁 LAUNCH20 (-20%)"
        var info_de: String = "20 % Launch-Rabatt mit Code LAUNCH20 im  Apple Pay / Karten-Checkout"
        var info_en: String = "20% Launch Discount with code LAUNCH20 at  Apple Pay / Card checkout"
    }

    struct ExpiryNoticeInfo: Codable, Sendable {
        var enabled: Bool = true
        var warn_hours_before: Int = 36
        var auto_open_paywall_once_on_expiry: Bool = true
        var snooze_days_on_dismiss: Int = 3
        var headline_soon_de: String = "⏳ Dein Gratis-Vollzugriff endet in Kürze"
        var headline_soon_en: String = "⏳ Your complimentary access ends soon"
        var headline_expired_de: String = "Gratis-Zeitraum beendet — jetzt dauerhaft freischalten"
        var headline_expired_en: String = "Free period ended — unlock permanent access now"
    }

    struct SisterAppEntry: Codable, Identifiable, Hashable, Sendable {
        var id: String { slug }
        var slug: String
        var bundle_id: String
        var app_name: String
        var icon_sf: String
        var title_de: String
        var title_en: String
        var sub_de: String
        var sub_en: String
        var url: String
    }

    struct BundleBannerInfo: Codable, Sendable {
        var title_de: String = "🔥 Alle 4 Mac-Apps im All-Access-Bundle (3 Macs): 55,20 € mit LAUNCH20"
        var title_en: String = "🔥 All 4 Mac Apps in the All-Access Suite (3 Macs): €55.20 with LAUNCH20"
        var url: String = "https://macguardian.baseguard402.xyz/dictatebar?plan=suite_all4&utm_source=suite_inapp"
    }

    struct CrossPromoInfo: Codable, Sendable {
        var enabled: Bool = true
        var rotate_interval_seconds: Int = 45
        var snooze_days_on_dismiss: Int = 7
        var hide_installed_apps: Bool = true
        var apps: [SisterAppEntry] = SuiteRemotePromoPayload.defaultApps
        var bundle_banner: BundleBannerInfo = BundleBannerInfo()
    }

    var ok: Bool = true
    var promo: PromoInfo = PromoInfo()
    var expiry_notice: ExpiryNoticeInfo = ExpiryNoticeInfo()
    var cross_promo: CrossPromoInfo = CrossPromoInfo()

    /// Ein Rabattcode besteht nur aus Großbuchstaben, Ziffern, - und _. So kann der Server keinen Befehl
    /// in die Zwischenablage legen.
    static func isSafePromoCode(_ code: String) -> Bool {
        code.range(of: "\\A[A-Z0-9][A-Z0-9_-]{1,23}\\z", options: .regularExpression) != nil
    }

    /// Vom Server gelieferte Links dürfen nur auf die eigene Website zeigen.
    static func isOfficialURL(_ raw: String) -> Bool {
        guard let parts = URLComponents(string: raw), parts.scheme == "https",
              parts.user == nil, parts.password == nil, parts.port == nil else { return false }
        return parts.host?.lowercased() == "macguardian.baseguard402.xyz"
    }

    /// Ersetzt alles Unzulässige durch die fest eingebauten Werte. Gilt für Serverantwort und Zwischenspeicher.
    func sanitized() -> SuiteRemotePromoPayload {
        var clean = self
        if !promo.code.isEmpty, !Self.isSafePromoCode(promo.code) {
            clean.promo = PromoInfo()
        }
        clean.cross_promo.apps = cross_promo.apps.filter { Self.isOfficialURL($0.url) }
        if !Self.isOfficialURL(cross_promo.bundle_banner.url) {
            clean.cross_promo.bundle_banner = BundleBannerInfo()
        }
        return clean
    }

    static let defaultApps: [SisterAppEntry] = [
        SisterAppEntry(
            slug: "macguardian",
            bundle_id: "com.macguardian.ai",
            app_name: "MacGuardian AI.app",
            icon_sf: "shield.lefthalf.filled.badge.checkmark",
            title_de: "MacGuardian AI · Echtzeit-Schutz gegen ClickFix & offene KI-Ports",
            title_en: "MacGuardian AI · Real-Time ClickFix & Local AI Port Shield",
            sub_de: "Schützt Zwischenablage, MCP-Configs & Ollama-Ports (5 Tage frei)",
            sub_en: "Protects clipboard, MCP configs & Ollama ports (5-day free trial)",
            url: "https://macguardian.baseguard402.xyz/?utm_source=suite_inapp"
        ),
        SisterAppEntry(
            slug: "diskslim",
            bundle_id: "com.diskslim.ai",
            app_name: "DiskSlim AI.app",
            icon_sf: "internaldrive.fill",
            title_de: "DiskSlim AI · 15–80 GB Ollama-, Xcode- & Cache-Ballast befreien",
            title_en: "DiskSlim AI · Free 15–80 GB of Ollama, Xcode & Cache Bloat",
            sub_de: "Projektweises DerivedData, Manifest-Schutz & Magic-Byte-Datenrettung",
            sub_en: "Per-project DerivedData, manifest guard & Magic-Byte file recovery",
            url: "https://macguardian.baseguard402.xyz/diskslim?utm_source=suite_inapp"
        ),
        SisterAppEntry(
            slug: "dictatebar",
            bundle_id: "com.mirkoleesch.dictatebar.ai",
            app_name: "DictateBar AI.app",
            icon_sf: "waveform",
            title_de: "DictateBar AI · 4× schneller per Stimme in jede Mac-App diktieren",
            title_en: "DictateBar AI · Write 4× Faster by Voice in Every Mac App",
            sub_de: "Fn halten & lossprechen • Dynamic-Notch & Magic Edit (15 Diktate frei)",
            sub_en: "Hold Fn & speak • Dynamic-Notch & Magic Edit (15 free dictations)",
            url: "https://macguardian.baseguard402.xyz/dictatebar?utm_source=suite_inapp"
        ),
        SisterAppEntry(
            slug: "shrinkdrop",
            bundle_id: "com.mirkoleesch.shrinkdrop.pro",
            app_name: "ShrinkDrop Pro.app",
            icon_sf: "arrow.down.doc.fill",
            title_de: "ShrinkDrop Pro · PDFs, Bilder & Videos in der Notch um 85 % schrumpfen",
            title_en: "ShrinkDrop Pro · Shrink PDFs, Images & Videos by 85% in Your Notch",
            sub_de: "100 % offline auf Apple Silicon • entfernt GPS/EXIF (5 Dateien frei)",
            sub_en: "100% offline on Apple Silicon • strips GPS/EXIF (5 free files)",
            url: "https://macguardian.baseguard402.xyz/shrinkdrop?utm_source=suite_inapp"
        ),
    ]
}

@MainActor
final class SuitePromoCoordinator: ObservableObject {
    nonisolated static let strictOfflineDefaultsKey = "suite_strict_offline_mode"

    let appSlug: String
    let defaultCheckoutURL: String

    @Published var config: SuiteRemotePromoPayload
    @Published var activeSisterIndex: Int = 0
    @Published var copiedCodeToast: Bool = false
    @Published var strictOfflineMode: Bool {
        didSet {
            UserDefaults.standard.set(strictOfflineMode, forKey: Self.strictOfflineDefaultsKey)
        }
    }
    @Published private var snoozeRefreshTick: Int = 0

    private var rotationTimer: Timer?
    private var lastFetchDate: Date?

    private var cacheKey: String { "suite_promo_cfg_v1_\(appSlug)" }
    private var crossSnoozeKey: String { "suite_cross_snooze_until_\(appSlug)" }
    private var expirySnoozeKey: String { "suite_expiry_snooze_until_\(appSlug)" }
    private var moveAppsDismissKey: String { "suite_move_to_apps_dismissed_\(appSlug)" }

    nonisolated static var isStrictOfflineModeEnabled: Bool {
        UserDefaults.standard.bool(forKey: strictOfflineDefaultsKey)
    }

    init(appSlug: String, defaultCheckoutURL: String) {
        self.appSlug = appSlug
        self.defaultCheckoutURL = defaultCheckoutURL
        self.strictOfflineMode = UserDefaults.standard.bool(forKey: Self.strictOfflineDefaultsKey)
        if let raw = UserDefaults.standard.data(forKey: "suite_promo_cfg_v1_\(appSlug)"),
           let decoded = try? JSONDecoder().decode(SuiteRemotePromoPayload.self, from: raw) {
            self.config = decoded.sanitized()
        } else {
            self.config = SuiteRemotePromoPayload()
        }
        self.activeSisterIndex = abs(Int(Date().timeIntervalSince1970) / 45)
    }

    func onViewAppear() {
        #if !MAC_APP_STORE
        refreshFromServerIfNeeded()
        startGentleRotationTimer()
        #endif
    }

    func onViewDisappear() {
        rotationTimer?.invalidate()
        rotationTimer = nil
    }

    func refreshFromServerIfNeeded() {
        #if !MAC_APP_STORE
        guard !strictOfflineMode, !Self.isStrictOfflineModeEnabled else { return }
        if let last = lastFetchDate, Date().timeIntervalSince(last) < 1_200 {
            return
        }
        lastFetchDate = Date()
        guard let url = URL(string: "https://macguardian.baseguard402.xyz/api/v1/suite/promo-config?app=\(appSlug)") else { return }
        var req = URLRequest(url: url)
        req.timeoutInterval = 5.0
        req.cachePolicy = .reloadIgnoringLocalCacheData
        Task.detached(priority: .utility) { [cacheKey] in
            guard let (data, resp) = try? await URLSession.shared.data(for: req),
                  let http = resp as? HTTPURLResponse,
                  http.statusCode == 200,
                  let decoded = try? JSONDecoder().decode(SuiteRemotePromoPayload.self, from: data),
                  decoded.ok else { return }
            await MainActor.run { [weak self] in
                self?.config = decoded.sanitized()
                UserDefaults.standard.set(data, forKey: cacheKey)
            }
        }
        #endif
    }

    private func startGentleRotationTimer() {
        rotationTimer?.invalidate()
        let interval = TimeInterval(max(20, config.cross_promo.rotate_interval_seconds))
        rotationTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                withAnimation(.easeInOut(duration: 0.25)) {
                    self.activeSisterIndex += 1
                }
            }
        }
    }

    func advanceSisterApp() {
        withAnimation(.easeInOut(duration: 0.2)) {
            activeSisterIndex += 1
        }
    }

    var isCrossPromoSnoozed: Bool {
        _ = snoozeRefreshTick
        let until = UserDefaults.standard.double(forKey: crossSnoozeKey)
        return until > Date().timeIntervalSince1970
    }

    func snoozeCrossPromo() {
        let days = max(1, config.cross_promo.snooze_days_on_dismiss)
        let until = Date().addingTimeInterval(Double(days) * 86_400).timeIntervalSince1970
        UserDefaults.standard.set(until, forKey: crossSnoozeKey)
        snoozeRefreshTick += 1
    }

    var isExpiryHintSnoozed: Bool {
        _ = snoozeRefreshTick
        let until = UserDefaults.standard.double(forKey: expirySnoozeKey)
        return until > Date().timeIntervalSince1970
    }

    func snoozeExpiryHint() {
        let days = max(1, config.expiry_notice.snooze_days_on_dismiss)
        let until = Date().addingTimeInterval(Double(days) * 86_400).timeIntervalSince1970
        UserDefaults.standard.set(until, forKey: expirySnoozeKey)
        snoozeRefreshTick += 1
    }

    var eligibleSisterApps: [SuiteRemotePromoPayload.SisterAppEntry] {
        #if MAC_APP_STORE
        return []
        #else
        guard config.cross_promo.enabled else { return [] }
        return config.cross_promo.apps.filter { entry in
            guard entry.slug != appSlug else { return false }
            if config.cross_promo.hide_installed_apps && Self.isAppInstalledOnMac(bundleID: entry.bundle_id, appName: entry.app_name) {
                return false
            }
            return true
        }
        #endif
    }

    var currentSisterApp: SuiteRemotePromoPayload.SisterAppEntry? {
        let pool = eligibleSisterApps
        guard !pool.isEmpty else { return nil }
        return pool[abs(activeSisterIndex) % pool.count]
    }

    func copyPromoCodeAndOpenCheckout(customURL: String? = nil, openBrowser: Bool = true) {
        if config.promo.enabled && !config.promo.code.isEmpty {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(config.promo.code, forType: .string)
            copiedCodeToast = true
            Task {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                self.copiedCodeToast = false
            }
        }
        if openBrowser, let u = URL(string: customURL ?? defaultCheckoutURL) {
            NSWorkspace.shared.open(u)
        }
    }

    /// Evaluates whether a subtle expiring-soon pill should appear (without stealing focus!).
    func shouldShowSubtleExpiryBar(
        isPermanentPro: Bool,
        storedLicenseToken: String?,
        remainingTrialDays: Int? = nil,
        remainingFreeUnits: Int? = nil,
        lowUnitThreshold: Int = 2
    ) -> (show: Bool, isExpired: Bool) {
        #if MAC_APP_STORE
        return (false, false)
        #else
        guard config.expiry_notice.enabled, !isExpiryHintSnoozed else { return (false, false) }

        let tokenExp = Self.extractTokenExpirationDate(from: storedLicenseToken)
        if isPermanentPro && tokenExp == nil {
            return (false, false)
        }

        // Case A: Timed VIP Bridge / Subscription Token (`expires_at`)
        if let expDate = tokenExp {
            let hoursLeft = expDate.timeIntervalSinceNow / 3_600.0
            if hoursLeft <= 0 {
                return (true, true)
            }
            if hoursLeft <= Double(max(12, config.expiry_notice.warn_hours_before)) {
                return (true, false)
            }
            return (false, false)
        }

        // Case B: Day-based trial (e.g. 5-day trial in DiskSlim / MacGuardian)
        if let remDays = remainingTrialDays {
            if remDays <= 0 {
                return (true, true)
            }
            if remDays <= 1 {
                return (true, false)
            }
        }

        // Case C: Unit-based starter quota (e.g. <= 3 dictations left in DictateBar or <= 1 file left in ShrinkDrop)
        if let remUnits = remainingFreeUnits {
            if remUnits <= 0 {
                return (true, true)
            }
            if remUnits <= lowUnitThreshold {
                return (true, false)
            }
        }

        return (false, false)
        #endif
    }

    /// Returns `true` at most ONCE per campaign when a user's trial or timed VIP Bridge Key has actually expired,
    /// so the app can respectfully show its native upgrade sheet once without ever nagging repeatedly.
    func consumeOneTimeExpirySheetTrigger(
        isPermanentPro: Bool,
        storedLicenseToken: String?,
        isTrialOrQuotaExpired: Bool
    ) -> Bool {
        #if MAC_APP_STORE
        return false
        #else
        guard config.expiry_notice.enabled,
              config.expiry_notice.auto_open_paywall_once_on_expiry else {
            return false
        }
        let tokenExp = Self.extractTokenExpirationDate(from: storedLicenseToken)
        if isPermanentPro && tokenExp == nil {
            return false
        }
        let timedTokenExpired = (tokenExp != nil && tokenExp! < Date())
        guard isTrialOrQuotaExpired || timedTokenExpired else { return false }

        let onceKey = "suite_once_exp_shown_\(appSlug)_\(config.promo.campaign_id)"
        if UserDefaults.standard.bool(forKey: onceKey) {
            return false
        }
        UserDefaults.standard.set(true, forKey: onceKey)
        return true
        #endif
    }

    nonisolated static func extractTokenExpirationDate(from rawToken: String?) -> Date? {
        guard let raw = rawToken?.trimmingCharacters(in: .whitespacesAndNewlines),
              raw.count > 12,
              let dashIdx = raw.firstIndex(of: "-") else { return nil }
        let body = String(raw[raw.index(after: dashIdx)...])
        guard let dotIdx = body.firstIndex(of: ".") else { return nil }
        var b64 = String(body[..<dotIdx])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let rem = b64.count % 4
        if rem > 0 { b64.append(String(repeating: "=", count: 4 - rem)) }
        guard let data = Data(base64Encoded: b64),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let expStr = json["expires_at"] as? String,
              !expStr.isEmpty else { return nil }
        return ISO8601DateFormatter().date(from: expStr)
    }

    nonisolated static func isAppInstalledOnMac(bundleID: String, appName: String) -> Bool {
        let fm = FileManager.default
        let homeApps = fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications/\(appName)").path
        if fm.fileExists(atPath: "/Applications/\(appName)") || fm.fileExists(atPath: homeApps) {
            return true
        }
        if NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil {
            return true
        }
        return false
    }

    var shouldShowMoveToApplicationsHint: Bool {
        _ = snoozeRefreshTick
        if UserDefaults.standard.bool(forKey: moveAppsDismissKey) {
            return false
        }
        return Self.isRunningFromDownloadsOrTranslocation()
    }

    func dismissMoveToApplicationsHint() {
        UserDefaults.standard.set(true, forKey: moveAppsDismissKey)
        snoozeRefreshTick += 1
    }

    func openApplicationsFolderInFinder() {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications", isDirectory: true))
    }

    /// Detects when a user launched the `.app` directly from `~/Downloads` or macOS Gatekeeper `AppTranslocation`
    /// instead of dragging it into `/Applications` (`Programme`).
    nonisolated static func isRunningFromDownloadsOrTranslocation(
        bundlePath: String = Bundle.main.bundlePath,
        homePath: String = FileManager.default.homeDirectoryForCurrentUser.path
    ) -> Bool {
        guard bundlePath.lowercased().hasSuffix(".app") else { return false }
        if bundlePath.contains("/AppTranslocation/") {
            return true
        }
        let stdBundle = URL(fileURLWithPath: bundlePath).standardizedFileURL.path
        let stdHome = URL(fileURLWithPath: homePath).standardizedFileURL.path
        if stdBundle.hasPrefix(stdHome + "/Downloads/") || bundlePath.hasPrefix(homePath + "/Downloads/") {
            return true
        }
        return false
    }
}

// MARK: - Subtle, Non-Intrusive SwiftUI Components (Shared Across All 4 Mac Suite Apps)

struct SuiteExpiryInlineHintBar: View {
    @ObservedObject var coordinator: SuitePromoCoordinator
    let isGerman: Bool
    let isExpired: Bool
    let accentColor: Color
    var isCompact: Bool = false
    let onOpenUpgrade: () -> Void

    var body: some View {
        let headline = isExpired
            ? (isGerman ? coordinator.config.expiry_notice.headline_expired_de : coordinator.config.expiry_notice.headline_expired_en)
            : (isGerman ? coordinator.config.expiry_notice.headline_soon_de : coordinator.config.expiry_notice.headline_soon_en)
        let promoBadge = isGerman ? coordinator.config.promo.badge_de : coordinator.config.promo.badge_en

        HStack(spacing: 6) {
            Button {
                coordinator.copyPromoCodeAndOpenCheckout(openBrowser: false)
                onOpenUpgrade()
            } label: {
                HStack(spacing: 5) {
                    Text(headline)
                        .font(.system(size: isCompact ? 9.8 : 10.5, weight: .semibold))
                        .lineLimit(1)
                    if coordinator.config.promo.enabled {
                        Text(coordinator.copiedCodeToast ? (isGerman ? "✓ Kopiert" : "✓ Copied") : promoBadge)
                            .font(.system(size: isCompact ? 9.0 : 9.6, weight: .bold, design: .rounded))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(accentColor.opacity(0.20), in: Capsule())
                            .foregroundStyle(accentColor)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer(minLength: 2)

            Button {
                coordinator.snoozeExpiryHint()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(.secondary)
                    .padding(4)
            }
            .buttonStyle(.plain)
            .help(isGerman ? "Hinweis für einige Tage ausblenden" : "Snooze reminder for a few days")
        }
        .padding(.horizontal, isCompact ? 9 : 13)
        .padding(.vertical, isCompact ? 4.5 : 5.5)
        .background(
            RoundedRectangle(cornerRadius: isCompact ? 8 : 0, style: .continuous)
                .fill((isExpired ? Color.orange : accentColor).opacity(0.11))
        )
    }
}

struct SuiteSubtleCrossPromoFooter: View {
    @ObservedObject var coordinator: SuitePromoCoordinator
    let isGerman: Bool
    let accentColor: Color
    var isCompact: Bool = false

    var body: some View {
        if coordinator.shouldShowMoveToApplicationsHint {
            HStack(spacing: 6) {
                Image(systemName: "folder.badge.plus")
                    .font(.system(size: isCompact ? 10 : 11, weight: .semibold))
                    .foregroundStyle(accentColor)

                Text(
                    isGerman
                        ? "Tipp: Ziehe die App in deinen Programme-Ordner"
                        : "Tip: Drag this app into your Applications folder"
                )
                .font(.system(size: isCompact ? 9.5 : 10.4, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

                Spacer(minLength: 2)

                Button {
                    coordinator.openApplicationsFolderInFinder()
                } label: {
                    Text(isGerman ? "Programme" : "Applications")
                        .font(.system(size: isCompact ? 9.0 : 9.6, weight: .semibold))
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2)
                        .background(accentColor.opacity(0.16), in: Capsule())
                        .foregroundStyle(accentColor)
                }
                .buttonStyle(.plain)

                Button {
                    coordinator.dismissMoveToApplicationsHint()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .padding(3)
                }
                .buttonStyle(.plain)
                .help(isGerman ? "Hinweis ausblenden" : "Dismiss tip")
            }
            .padding(.horizontal, isCompact ? 9 : 14)
            .padding(.vertical, isCompact ? 4.5 : 5.5)
            .background(
                RoundedRectangle(cornerRadius: isCompact ? 8 : 0, style: .continuous)
                    .fill(accentColor.opacity(0.08))
            )
        } else if !coordinator.isCrossPromoSnoozed, let app = coordinator.currentSisterApp {
            HStack(spacing: 6) {
                Image(systemName: app.icon_sf)
                    .font(.system(size: isCompact ? 10 : 11, weight: .semibold))
                    .foregroundStyle(accentColor)

                Button {
                    if let u = URL(string: app.url) {
                        NSWorkspace.shared.open(u)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(isGerman ? app.title_de : app.title_en)
                            .font(.system(size: isCompact ? 9.6 : 10.4, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .buttonStyle(.plain)
                .help(isGerman ? app.sub_de : app.sub_en)

                Spacer(minLength: 2)

                if coordinator.eligibleSisterApps.count > 1 {
                    Button {
                        coordinator.advanceSisterApp()
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 8.5))
                            .foregroundStyle(.tertiary)
                            .padding(3)
                    }
                    .buttonStyle(.plain)
                    .help(isGerman ? "Nächste Mac-Suite-App zeigen" : "Show next Mac Suite app")
                }

                Button {
                    coordinator.snoozeCrossPromo()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .padding(3)
                }
                .buttonStyle(.plain)
                .help(isGerman ? "Tipp für 7 Tage ausblenden" : "Hide tip for 7 days")
            }
            .padding(.horizontal, isCompact ? 9 : 14)
            .padding(.vertical, isCompact ? 4.5 : 5.5)
            .background(
                RoundedRectangle(cornerRadius: isCompact ? 8 : 0, style: .continuous)
                    .fill(Color.primary.opacity(0.035))
            )
        }
    }
}

struct SuitePaywallLivePromoBanner: View {
    @ObservedObject var coordinator: SuitePromoCoordinator
    let isGerman: Bool
    let accentColor: Color

    var body: some View {
        #if !MAC_APP_STORE
        VStack(alignment: .leading, spacing: 6) {
            if coordinator.config.promo.enabled {
                HStack(spacing: 8) {
                    Image(systemName: "tag.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.orange)
                    Text(isGerman ? coordinator.config.promo.info_de : coordinator.config.promo.info_en)
                        .font(.system(size: 10.8, weight: .medium))
                        .lineLimit(2)
                    Spacer(minLength: 4)
                    Button {
                        coordinator.copyPromoCodeAndOpenCheckout(openBrowser: false)
                    } label: {
                        Text(
                            coordinator.copiedCodeToast
                                ? (isGerman ? "✓ Kopiert" : "✓ Copied")
                                : coordinator.config.promo.code
                        )
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 3)
                        .background(Color.orange.opacity(0.18), in: Capsule())
                        .foregroundStyle(.orange)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6.5)
                .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            if coordinator.config.cross_promo.enabled {
                Button {
                    coordinator.copyPromoCodeAndOpenCheckout(
                        customURL: coordinator.config.cross_promo.bundle_banner.url,
                        openBrowser: true
                    )
                } label: {
                    HStack(spacing: 6) {
                        Text(
                            isGerman
                                ? coordinator.config.cross_promo.bundle_banner.title_de
                                : coordinator.config.cross_promo.bundle_banner.title_en
                        )
                        .font(.system(size: 10.2, weight: .semibold))
                        .foregroundStyle(accentColor)
                        .lineLimit(1)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(accentColor)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5.5)
                    .background(accentColor.opacity(0.09), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        #endif
    }
}

struct SuiteStrictOfflineToggleRow: View {
    @ObservedObject var coordinator: SuitePromoCoordinator
    let isGerman: Bool
    var isCompact: Bool = false

    var body: some View {
        #if !MAC_APP_STORE
        Toggle(
            isOn: $coordinator.strictOfflineMode
        ) {
            VStack(alignment: .leading, spacing: 1) {
                Text(
                    isGerman
                        ? "🔒 Strikter 100 %-Offline-Modus (Little-Snitch-sicher, 0 Verbindungen)"
                        : "🔒 Strict 100% Offline Mode (Little Snitch safe, 0 network calls)"
                )
                .font(.system(size: isCompact ? 11 : 11.5, weight: .medium))
                if !isCompact {
                    Text(
                        isGerman
                            ? "Deaktiviert auch den statischen Update- & Promo-Info-Feed (0 Byte Nutzerdaten)."
                            : "Disables even the static read-only update & promo info feed (0 bytes user data)."
                    )
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                }
            }
        }
        #endif
    }
}
