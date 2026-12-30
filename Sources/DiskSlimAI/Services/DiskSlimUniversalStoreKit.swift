import Foundation
import StoreKit

/// Shared Universal `StoreKit 2` Manager for DiskSlim AI across **iPhone, iPad, and Mac App Store** (`com.mirkoleesch.diskslim`).
/// Universal Purchase ensures buying on iPhone unlocks iPad & Mac automatically (and vice versa).
@MainActor
final class DiskSlimStoreKitManager: ObservableObject {
    static let shared = DiskSlimStoreKitManager()

    static let monthlyProductID  = "com.mirkoleesch.diskslim.pro.monthly"   // 2,99 € / Monat ($2.99/mo)
    static let yearlyProductID   = "com.mirkoleesch.diskslim.pro.yearly"    // 14,99 € / Jahr ($14.99/yr + 3d Free Trial)
    static let lifetimeProductID = "com.mirkoleesch.diskslim.pro.lifetime"  // 24,99 € Einmalkauf ($24.99 Universal Lifetime + Recovery)

    static let allProductIDs: [String] = [
        monthlyProductID,
        yearlyProductID,
        lifetimeProductID,
    ]

    @Published private(set) var productsByID: [String: Product] = [:]
    @Published private(set) var activeProductIDs: Set<String> = []
    @Published private(set) var isLoading: Bool = false
    @Published var lastErrorMessage: String? = nil

    private var updatesTask: Task<Void, Never>?

    var isProUnlocked: Bool {
        !activeProductIDs.isEmpty
    }

    var activePlanBadge: String {
        if activeProductIDs.contains(Self.lifetimeProductID) {
            return "PRO LIFETIME"
        } else if activeProductIDs.contains(Self.yearlyProductID) {
            return "PRO JAHR"
        } else if activeProductIDs.contains(Self.monthlyProductID) {
            return "PRO MONAT"
        }
        return "FREE"
    }

    private init() {
        updatesTask = Task { [weak self] in
            for await verification in Transaction.updates {
                guard let self else { return }
                if case .verified(let tx) = verification {
                    await tx.finish()
                    await self.verifyCurrentEntitlements()
                }
            }
        }
        Task {
            await refreshEntitlementsAndProducts()
        }
    }

    func refreshEntitlementsAndProducts() async {
        await verifyCurrentEntitlements()
        if productsByID.count < Self.allProductIDs.count {
            do {
                let fetched = try await Product.products(for: Self.allProductIDs)
                var map: [String: Product] = [:]
                for p in fetched {
                    map[p.id] = p
                }
                self.productsByID = map
            } catch {
                // Offline or awaiting first StoreKit sync
            }
        }
    }

    func verifyCurrentEntitlements() async {
        var unlocked: Set<String> = []
        let now = Date()
        for await result in Transaction.currentEntitlements {
            if case .verified(let tx) = result,
               Self.allProductIDs.contains(tx.productID),
               tx.revocationDate == nil {
                if let exp = tx.expirationDate, exp < now {
                    continue
                }
                unlocked.insert(tx.productID)
            }
        }
        self.activeProductIDs = unlocked
    }

    func displayPrice(for productID: String, fallbackDE: String, fallbackEN: String, isGerman: Bool) -> String {
        if let prod = productsByID[productID] {
            return prod.displayPrice
        }
        return isGerman ? fallbackDE : fallbackEN
    }

    func purchase(productID: String, isGerman: Bool = true) async -> Bool {
        isLoading = true
        lastErrorMessage = nil
        defer { isLoading = false }

        do {
            if productsByID[productID] == nil {
                await refreshEntitlementsAndProducts()
            }
            guard let product = productsByID[productID] else {
                lastErrorMessage = isGerman
                    ? "App-Store-Produkt wird geladen — bitte Internetverbindung prüfen."
                    : "Loading App Store product — please check your internet connection."
                return false
            }
            let outcome = try await product.purchase()
            switch outcome {
            case .success(let verification):
                if case .verified(let tx) = verification {
                    await tx.finish()
                    await verifyCurrentEntitlements()
                    return true
                } else {
                    lastErrorMessage = isGerman
                        ? "App-Store-Quittung konnte nicht verifiziert werden."
                        : "Could not verify App Store receipt."
                    return false
                }
            case .pending:
                lastErrorMessage = isGerman
                    ? "Kauf wartet auf Freigabe (z. B. Familienfreigabe)."
                    : "Purchase pending approval (Ask to Buy)."
                return false
            case .userCancelled:
                return false
            @unknown default:
                return false
            }
        } catch {
            lastErrorMessage = isGerman
                ? "App-Store-Fehler: \(error.localizedDescription)"
                : "App Store error: \(error.localizedDescription)"
            return false
        }
    }

    func restorePurchases(isGerman: Bool = true) async -> Bool {
        isLoading = true
        lastErrorMessage = nil
        defer { isLoading = false }
        do {
            try await AppStore.sync()
            await verifyCurrentEntitlements()
            if !isProUnlocked {
                lastErrorMessage = isGerman
                    ? "Kein aktiver DiskSlim-AI-Kauf auf dieser Apple-ID gefunden."
                    : "No active DiskSlim AI purchase found on this Apple ID."
            }
            return isProUnlocked
        } catch {
            lastErrorMessage = isGerman
                ? "Wiederherstellung fehlgeschlagen: \(error.localizedDescription)"
                : "Restore failed: \(error.localizedDescription)"
            return false
        }
    }
}
