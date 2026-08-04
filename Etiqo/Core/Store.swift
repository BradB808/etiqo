import Foundation
import Observation
import StoreKit

// MARK: - The entitlement, in one paragraph
//
// StoreKit is the database. Etiqo does not own the entitlement, Apple does. `state` is DERIVED
// from `Transaction.currentEntitlements` at launch and re-derived on every `Transaction.updates`
// event, and it is assigned wholesale every time. Nothing about it is written to disk, to
// UserDefaults, or into `UserProgress`. That is what makes a refund correct with no refund
// specific code (a revoked product simply stops appearing) and what keeps
// `PrivacyInfo.xcprivacy` literally true: this feature adds no account, no server of Etiqo's
// own, no identifier and no analytic.

/// Three states, not a Bool. `unknown` is the window before the first entitlement pass finishes.
/// It exists so a paying customer is never shown a wall for one frame at launch, which is the
/// worst reviewed failure mode this feature has.
enum UnlockState: Equatable {
    case unknown
    case locked
    case unlocked
}

/// Owns the single non consumable unlock. The only type in Etiqo that talks to StoreKit.
///
/// Marked `@MainActor` because every property it publishes is read from a view body, and because
/// the alternative (hopping actors around a value that changes perhaps twice in an app's life) buys
/// nothing. None of the work here blocks the UI: all of it is `await`ed off the first frame.
@MainActor
@Observable
final class EntitlementStore {

    // MARK: Published state

    private(set) var state: UnlockState = .unknown

    /// The one product. Nil until the App Store answers.
    ///
    /// The paywall renders NO price while this is nil. Not a placeholder, not a struck through
    /// number, not the string "10.99". `displayPrice` is already formatted for the customer's
    /// storefront; `Product.price` is a `Decimal` with no currency attached and formatting it by
    /// hand produces the wrong symbol in most of the world. Rendering a price Apple did not give us
    /// is "promoting a false price" under guideline 2.3.1, which is grounds for removal of the app
    /// and termination of the developer account.
    private(set) var product: Product?

    /// Distinguishes "still asking the App Store" from "asked, and got nothing back". The second is
    /// the offline case and the mistyped product ID case, and it is the difference between showing
    /// a quiet loading label and offering a retry.
    private(set) var isLoadingProduct = false

    /// Where a purchase or a restore currently is. Drives the inline sentences on the paywall,
    /// never a modal alert.
    private(set) var purchase: PurchasePhase = .idle

    /// Set by `restore()` only, so the paywall can report an outcome either way. A Restore button
    /// that appears to do nothing is the same rejection as no Restore button at all.
    private(set) var lastRestore: RestoreOutcome?

    enum PurchasePhase: Equatable {
        case idle
        case buying
        /// Ask to Buy: a parent has to approve, possibly hours later and on a later launch.
        case awaitingApproval
        case unverified
        case failed
        case restoring
    }

    enum RestoreOutcome: Equatable {
        case found
        case notFound
    }

    // MARK: The one question the app asks

    /// Whether paid content should be playable right now.
    ///
    /// Permissive while `state == .unknown`, deliberately. See "Failing open" below. This is the
    /// value that mirrors onto `ProgressStore.paidUnlocked`, and it is the one to gate content on.
    var isUnlocked: Bool { state != .locked }

    /// A CONFIRMED purchase. For copy that must not congratulate somebody who has not paid, such as
    /// the Settings status row. Never gate playable content on this: `.unknown` is not `.locked`,
    /// and treating it as locked is exactly the launch flash `UnlockState` exists to prevent.
    var isPurchased: Bool { state == .unlocked }

    /// The localised price, or nil while unknown. Nil means the paywall shows no number anywhere.
    var displayPrice: String? { product?.displayPrice }

    /// Read from the product rather than hardcoded, so the family line on the paywall is correct
    /// whichever way the owner decides in App Store Connect, with no code change here.
    var isFamilyShareable: Bool { product?.isFamilyShareable == true }

    /// False under a parental restriction or an MDM profile. The buy button is replaced with a
    /// sentence rather than left to fail on tap.
    var canMakePayments: Bool { AppStore.canMakePayments }

    // MARK: Lifetime

    /// Not observed: it is plumbing, and nothing renders it.
    @ObservationIgnored private var updatesTask: Task<Void, Never>?

    init() {
        // The listener starts FIRST, before any entitlement read. Apple delivers unfinished
        // transactions "once, immediately after the app launches", so a listener that only exists
        // while the paywall is on screen misses Ask to Buy approvals and purchases made on another
        // device. Starting it in `init` rather than in a `.task` is the whole point.
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                await self?.handle(result)
            }
        }

        // Three independent kick offs. None blocks the first frame and none depends on another.
        Task { await refreshEntitlements() }
        Task { await drainUnfinished() }
        Task { await loadProduct() }
    }

    deinit {
        // Cancelling a task holds no main actor state, and in practice this store outlives the
        // process anyway: it is held by `@State` in `EtiqoApp`.
        updatesTask?.cancel()
    }

    // MARK: - Entitlement

    /// Derives `state` from scratch. Never accumulates.
    ///
    /// `state = state == .unlocked || found` would be the tempting one liner and it is wrong: it
    /// can only ever ratchet upwards, so a refunded or charged back customer would stay unlocked
    /// forever. Assigning wholesale is what makes revocation work with no revocation specific code.
    func refreshEntitlements() async {
        var found = false
        for await result in Transaction.currentEntitlements {
            // An unverified entitlement is not evidence of anything. Apple has already checked the
            // signature and told us it does not hold, so trusting it here would make the paywall
            // trivially bypassable.
            guard case .verified(let transaction) = result else { continue }
            guard transaction.productID == Paywall.productID else { continue }
            // Deliberately NOT filtered on `ownershipType`. A `.familyShared` transaction is a real
            // entitlement, and filtering to `.purchased` would lock out four of five family members
            // the day Family Sharing is switched on, which is a one way door in App Store Connect.
            // `revocationDate` is not checked either: Apple already excludes revoked products from
            // this sequence, and second guessing it here would only add a way to be wrong.
            found = true
        }
        state = found ? .unlocked : .locked
    }

    /// Transactions the app has never acknowledged. Apple also replays these through
    /// `Transaction.updates` at launch, so this is belt and braces rather than the mechanism; it
    /// costs one pass over an almost always empty sequence and closes the case where the listener
    /// starts a fraction after a transaction was posted.
    private func drainUnfinished() async {
        for await result in Transaction.unfinished {
            await handle(result)
        }
    }

    /// One path for every transaction that arrives on its own: a purchase completed on another
    /// device, an Ask to Buy approval that landed hours later, a refund, a Family Sharing change.
    private func handle(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let transaction) = result else {
            // Not finished on purpose. `finish()` claims delivery, and nothing was delivered.
            return
        }

        // Re-derive from the source of truth rather than reading this transaction's fields: a
        // revocation arrives here as a transaction too, and `currentEntitlements` is the only
        // sequence that already knows what it means.
        await refreshEntitlements()
        await transaction.finish()

        // An approval can land while the paywall is still on screen saying "waiting for approval".
        // Clearing the phase stops the sheet asking for something the customer now owns.
        if state == .unlocked, purchase == .awaitingApproval || purchase == .buying {
            purchase = .idle
        }
    }

    // MARK: - Failing open, and why
    //
    // Entitlement cannot always be determined. There are two distinct windows and they are decided
    // differently, on purpose.
    //
    // 1. BEFORE the first pass completes, `state` is `.unknown` and `isUnlocked` reports true. We
    //    FAIL OPEN. The cost of being briefly open is a few milliseconds in which a non payer would
    //    have to tap a stop they have already reached. The cost of being briefly closed is a paying
    //    customer watching a paywall flash over content they own on every cold launch. One of those
    //    is a rounding error and the other is a one star review, so the choice is not close.
    //    `AppStore.sync()` is not an acceptable belt and braces here: Apple explicitly forbids
    //    calling it outside an explicit tap, because it throws an Apple Account password prompt.
    //
    // 2. AFTER a pass completes and finds nothing, `state` is `.locked`. Here we FAIL CLOSED, and
    //    it is worth being honest that this is a real choice with a real cost. StoreKit gives no
    //    error signal to distinguish "this Apple Account never bought it" from "this device has
    //    never seen the receipt": `currentEntitlements` does not throw and does not report
    //    confidence, it just yields nothing. Apple documents it as available to the app immediately
    //    and offline, so an empty result is overwhelmingly likely to mean not purchased, and the
    //    alternative (treat empty as unknown and stay open) makes the app permanently free for
    //    anyone who is offline. Three things keep the cost of being wrong small: the prologue plus
    //    the first three units of every language stay playable, every stop already played stays
    //    playable forever, and Restore is one tap away in both the paywall and Settings.
    //
    // A product that fails to load NEVER touches `state`. A paywall with no price re-locks nothing;
    // the two failures are independent and must stay that way.

    // MARK: - Product

    /// Loads the one product. Safe to call again from the paywall as a retry.
    func loadProduct() async {
        guard product == nil, !isLoadingProduct else { return }
        isLoadingProduct = true
        defer { isLoadingProduct = false }

        // Three attempts with a widening gap. A cold launch in a tunnel loses the first call
        // outright, and a paywall stuck with no price because one request failed at second zero is
        // indistinguishable to the customer from a product that does not exist.
        for attempt in 0..<3 {
            if attempt > 0 {
                try? await Task.sleep(nanoseconds: UInt64(attempt) * 2_000_000_000)
                if Task.isCancelled { return }
            }
            do {
                // An identifier the App Store does not recognise is silently EXCLUDED from the
                // result rather than thrown, so the symptom of a typo in `Paywall.productID` is an
                // empty array, not an error. That is why the no price state is designed rather than
                // treated as an accident.
                let found = try await Product.products(for: [Paywall.productID])
                if let match = found.first(where: { $0.id == Paywall.productID }) {
                    product = match
                    return
                }
            } catch {
                continue
            }
        }
    }

    // MARK: - Buying

    func buy() async {
        guard let product else { return }
        // Checked again here rather than trusting the view: a restriction can be switched on while
        // the sheet is open.
        guard AppStore.canMakePayments else { return }

        purchase = .buying
        do {
            // No `appAccountToken`: Etiqo has no account, and passing one would mint exactly the
            // identifier the product promises does not exist. No quantity, no promotional offer.
            switch try await product.purchase() {

            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    // Order is not negotiable. Grant access from the source of truth FIRST, then
                    // tell the App Store it was delivered. Skipping `finish()` leaves the
                    // transaction unfinished forever and `Transaction.updates` re-delivers it at
                    // every launch.
                    await refreshEntitlements()
                    await transaction.finish()
                    purchase = .idle

                case .unverified:
                    // Apple says only "handle based on your business model". For a one off unlock
                    // with no server: do not unlock, and do not finish, because finishing claims a
                    // delivery that did not happen. Unlocking here would make the paywall
                    // bypassable on a jailbroken device; crashing would be worse than a sentence.
                    purchase = .unverified
                }

            case .pending:
                // Ask to Buy. The approval may arrive hours later and on a later launch, and it
                // comes in on `Transaction.updates`. Reporting this as a failure is what makes a
                // child tap buy again and spam their parent.
                purchase = .awaitingApproval

            case .userCancelled:
                // Silence. No alert, no error text, no haptic. The most common complaint about
                // paywalls is being told off for changing your mind.
                purchase = .idle

            @unknown default:
                purchase = .idle
            }
        } catch is CancellationError {
            purchase = .idle
        } catch {
            // `StoreKitError` has its OWN `.userCancelled`, which arrives as a thrown error rather
            // than as a result case, so it has to be swallowed here as well.
            if case StoreKitError.userCancelled = error {
                purchase = .idle
            } else {
                purchase = .failed
            }
        }
    }

    // MARK: - Restore

    /// Sync, then re-read, then report. `AppStore.sync()` returns Void and tells us nothing by
    /// itself, so the outcome can only come from a fresh entitlement pass.
    ///
    /// ONLY ever call this from an explicit tap. Apple's own IMPORTANT box says so, because it
    /// presents a system Apple Account authentication prompt. Never at launch, never in `onAppear`,
    /// never in `.task`, never on a retry timer, never as a fallback when a purchase fails.
    ///
    /// With no account and no server, this is the only way a customer who changes phone or
    /// reinstalls gets their purchase back.
    func restore() async {
        purchase = .restoring
        lastRestore = nil
        // A thrown error here is usually the customer dismissing the password prompt, which is not
        // worth a sentence of its own: the entitlement pass below reports the truth either way.
        try? await AppStore.sync()
        await refreshEntitlements()
        lastRestore = state == .unlocked ? .found : .notFound
        purchase = .idle
    }

    // MARK: - Housekeeping

    /// Call when the paywall is dismissed, so a message from one visit is not the first thing the
    /// next visit shows. `.awaitingApproval` deliberately survives: that one is still true.
    func clearTransientMessages() {
        if purchase == .unverified || purchase == .failed { purchase = .idle }
        lastRestore = nil
    }
}
