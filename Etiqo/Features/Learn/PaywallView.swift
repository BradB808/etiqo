import SwiftUI

// MARK: - The paywall
//
// One non consumable, one price, and the price is StoreKit's own string. `EntitlementStore` hands
// over `displayPrice` already formatted for the storefront the customer is actually standing in, so
// nothing here ever assembles a price out of a number and a symbol. A paywall that renders "$10.99"
// to a customer in Japan is promoting a false price, which is grounds for removal of the app and
// termination of the developer account under guideline 2.3.1. While there is no product, this
// screen shows no price at all: not a placeholder, not a struck through figure, not a literal.
//
// No `import StoreKit` here, on purpose. Everything this screen needs, the price string, whether
// the product is family shareable and whether this iPhone may buy anything at all, is exposed by
// `EntitlementStore` as plain values. Nothing in this file owns the entitlement, derives it, or
// writes it down. StoreKit is the database and the store is the only thing that talks to it.
//
// It is also not a store bolted onto a passport. The app's vocabulary is stamps, ink, paper and
// flags, so the offer arrives as a stamp on a page rather than as a pricing table.

struct PaywallView: View {
    @Environment(EntitlementStore.self) private var entitlement
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ScaledMetric(relativeTo: .caption2) private var typeScale: CGFloat = 1

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Outside the scroll view and first in the hierarchy: present on the first frame,
                // never scrolled away from, and the first thing VoiceOver reaches.
                HStack {
                    IconButton(symbol: "xmark", size: 44, accessibilityTitle: "Close") { dismiss() }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, CU.S.md)
                .padding(.top, CU.S.sm)

                ScrollView {
                    // `isPurchased` rather than `isUnlocked`: the second is permissive while the
                    // first entitlement pass is still running, and congratulating somebody who has
                    // not paid is worse than a beat of the ordinary offer.
                    if entitlement.isPurchased {
                        owned
                    } else {
                        offer
                    }
                }
            }
            .background(CU.C.surface0)
            .toolbar(.hidden, for: .navigationBar)
            .etiqoDestinations()
        }
        // A retry, not a first attempt: the store already asked at launch and this is idempotent.
        // Loading a product shows no prompt and touches no entitlement, which is exactly why it is
        // allowed here and why `restore()` never is.
        .task { await entitlement.loadProduct() }
        // A sentence from one visit must not be the first thing the next visit says. Waiting for
        // approval deliberately survives, because that one is still true.
        .onDisappear { entitlement.clearTransientMessages() }
    }

    // MARK: The offer

    private var offer: some View {
        VStack(alignment: .leading, spacing: CU.S.md) {
            intro
            benefits
            if entitlement.isFamilyShareable {
                // Read from the product rather than assumed, so the sentence is right whichever way
                // Family Sharing is set on the product and with no code change either way.
                Text("Shared with your Family Sharing group.")
                    .font(.cuCallout)
                    .foregroundStyle(CU.C.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            purchase
            legal
            Color.clear.frame(height: CU.S.md)
        }
        .cuGutter()
        .padding(.top, CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The stamp sits beside the title rather than above it. Stacked, this screen pushed Restore
    /// below the fold on the smallest iPhone, and a Restore control you have to go looking for is a
    /// routine 3.1.1 rejection as well as the only recovery path this product has.
    @ViewBuilder
    private var intro: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: CU.S.sm) {
                stamp(claimed: false)
                titleBlock
            }
        } else {
            HStack(alignment: .top, spacing: CU.S.md) {
                stamp(claimed: false)
                titleBlock
            }
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: CU.S.xxs) {
            Text("Unlock every course")
                .font(.cuTitle)
                .foregroundStyle(CU.C.text)
                .fixedSize(horizontal: false, vertical: true)
            Text("The first three units of every course are free, always. This is for everything after them.")
                .font(.cuBody)
                .foregroundStyle(CU.C.textSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var benefits: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            // No count of courses. It would have to be read from the catalog to stay true, that
            // read walks 200 destinations, and a stale literal on the one screen that must not
            // overstate the offer is not worth the sentence.
            //
            // "Course", not "language", and the distinction is load bearing rather than fussy. The
            // picker lists 119 languages and only 21 of them are authored courses; the other 98 are
            // the fifty word phrasebook and are now free end to end. Saying "every language" here
            // would promise 119 courses that do not exist. See `Paywall.computeFreeLegIds`.
            row("books.vertical.fill",
                "Every course, start to finish",
                "Every unit of every language course, including courses added later.")
            row("checkmark.seal.fill",
                "One payment, not a subscription",
                "Nothing renews, nothing expires, and there is nothing to cancel.")
            row("arrow.clockwise.icloud",
                "Yours on any iPhone",
                // "Apple Account", not "your account": Etiqo has no account and never implies one.
                "Restores on any iPhone signed in to the same Apple Account.")
            // A third row here said "Still no account, still offline" and explained that Etiqo has
            // no sign in, no ads and no tracking. All true, and none of it is what somebody is
            // weighing up while deciding whether to spend ten dollars. The two rows above answer
            // the questions actually being asked: does it recur, and do I get it on my other phone.
        }
        .padding(CU.S.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cuCard(radius: CU.R.md)
    }

    @ViewBuilder
    private func row(_ symbol: String, _ title: String, _ body: String) -> some View {
        let glyph = Image(systemName: symbol)
            .font(.system(size: Font.cuMicroSize * 1.3, weight: .bold))
            .foregroundStyle(CU.C.brand)
            .frame(width: Font.cuMicroSize * 2, alignment: .center)

        let words = VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.cuLabel)
                .foregroundStyle(CU.C.text)
                .fixedSize(horizontal: false, vertical: true)
            Text(body)
                .font(.cuCallout)
                .foregroundStyle(CU.C.textSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        Group {
            // At an accessibility size the body of a row runs to four lines, and four lines beside
            // a glyph in a fixed gutter is a column two words wide. The glyph goes above instead.
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: CU.S.xxs) {
                    glyph
                    words
                }
            } else {
                HStack(alignment: .top, spacing: CU.S.sm) {
                    glyph.padding(.top, 1)
                    words
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Buying

    private var purchase: some View {
        VStack(spacing: CU.S.xs) {
            if entitlement.canMakePayments {
                PrimaryButton(title: buyTitle, enabled: canBuy) { buy() }
            } else {
                // A parental restriction or an MDM profile is blocking purchases. Saying so is
                // kinder than a button that can only fail on tap, and the second sentence is the
                // one that matters: nothing they already had has been taken away.
                Text("Purchases are turned off on this iPhone.")
                    .font(.cuCallout)
                    .foregroundStyle(CU.C.textSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, CU.S.xs)
            }

            // "One time purchase" stays, because it is the thing a reader actually wants to know
            // and it rules out a subscription. Who processes the payment is Apple's business and
            // the system sheet says so itself a second later.
            Text("One time purchase.")
                .font(.cuCaption)
                .foregroundStyle(CU.C.textSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            restoreControl

            // Inline, never as a modal alert: an alert on top of a sheet on top of the path is
            // three layers of chrome for one sentence.
            if let message = stateMessage {
                Text(message)
                    .font(.cuCallout)
                    .foregroundStyle(CU.C.textSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, CU.S.xxs)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// The price, or nothing said about the price.
    ///
    /// This used to read "Checking the price" while `Product.products(for:)` was in flight, which
    /// narrated the app's own plumbing at somebody who only wants to know what it costs. The button
    /// is already disabled until a price exists, so the wait needs no commentary: it says what it
    /// does, and gains the number the moment there is one.
    ///
    /// Still never a hardcoded figure. `products(for:)` silently drops an identifier the App Store
    /// does not recognise, so an empty result looks exactly like a typo in the product id and
    /// exactly like a tunnel, and printing 10.99 from a string literal would state a price Apple
    /// has not confirmed and might not charge.
    private var buyTitle: String {
        if entitlement.purchase == .buying { return "Contacting the App Store" }
        guard let price = entitlement.displayPrice else { return "Unlock everything" }
        return "Unlock everything for \(price)"
    }

    private var canBuy: Bool {
        entitlement.displayPrice != nil
            && entitlement.purchase != .buying
            && entitlement.purchase != .restoring
    }

    @ViewBuilder
    private var restoreControl: some View {
        if entitlement.purchase == .restoring {
            HStack(spacing: CU.S.xs) {
                ProgressView().tint(CU.C.brand)
                Text("Contacting the App Store")
                    .font(.cuSubhead)
                    .foregroundStyle(CU.C.brand)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
                .fill(CU.C.brand.opacity(0.12)))
            .accessibilityElement(children: .combine)
        } else {
            SecondaryButton(title: "Restore purchases") { restore() }
        }
    }

    /// One sentence at a time, and the restore's own outcome outranks the rest: it is the answer to
    /// the tap that happened most recently.
    private var stateMessage: String? {
        if let outcome = entitlement.lastRestore {
            switch outcome {
            case .found:    return "Everything is unlocked. Thank you."
            case .notFound: return "No purchase found on this Apple Account."
            }
        }
        switch entitlement.purchase {
        case .awaitingApproval:
            // Ask to Buy. Reporting this as a failure is what makes a child tap buy again and spam
            // their parent.
            return "Waiting for approval. You can keep playing the free units while you wait, and this unlocks as soon as it is approved."
        case .unverified:
            return "We could not verify that purchase. If you have already paid, tap Restore purchases."
        case .failed:
            return "That did not go through. Nothing was charged."
        default:
            // A cancelled purchase produces nothing at all: no message, no haptic, no state change.
            return nil
        }
    }

    // MARK: Already bought

    /// Reached two ways: opened from Settings by somebody who has already paid, and an Ask to Buy
    /// approval landing while the sheet is still on screen. Neither is an error, and neither gets
    /// an alert.
    private var owned: some View {
        VStack(spacing: CU.S.md) {
            stamp(claimed: true)
            VStack(spacing: CU.S.xxs) {
                Text("Full course unlocked")
                    .font(.cuTitle)
                    .foregroundStyle(CU.C.text)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Every course, start to finish. Thank you.")
                    .font(.cuBody)
                    .foregroundStyle(CU.C.textSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            PrimaryButton(title: "Done") { dismiss() }
            legal
        }
        .cuGutter()
        .padding(.top, CU.S.lg)
        .frame(maxWidth: .infinity)
    }

    // MARK: The stamp

    /// Capped like every other disc in this app that has to hold a word: text that grows without
    /// the disc growing with it simply leaves the disc.
    private var stampSide: CGFloat { 82 * min(typeScale, 1.3) }

    private func stamp(claimed: Bool) -> some View {
        ZStack {
            Circle().fill(CU.C.brandTint)
            Circle()
                .strokeBorder(CU.C.brand.opacity(0.7), style: StrokeStyle(lineWidth: 2.2, dash: [5, 4]))
            Circle()
                .strokeBorder(CU.C.brand.opacity(0.28), lineWidth: 1)
                .padding(6)
            VStack(spacing: 1) {
                Image(systemName: claimed ? "checkmark.seal.fill" : "globe.europe.africa.fill")
                    .font(.system(size: stampSide * 0.27, weight: .bold))
                    .foregroundStyle(CU.C.brand)
                // The product has a name and this is it. Not "Pro", not "Premium", not "Unlimited".
                Text("FULL COURSE")
                    .font(.system(size: max(6.5, stampSide * 0.086), weight: .black, design: .rounded))
                    .tracking(0.6)
                    .foregroundStyle(CU.C.brand.opacity(0.85))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, stampSide * 0.1)
            }
        }
        .frame(width: stampSide, height: stampSide)
        .rotationEffect(.degrees(-4))
        // Ink soaks unevenly into paper. A perfectly opaque stamp looks printed, not stamped.
        .opacity(0.95)
        .accessibilityHidden(true)
    }

    // MARK: Legal

    /// Full contrast rather than grey on grey. Both push the copies compiled into the binary, so
    /// they are readable on a plane and cannot change under the customer after they have paid.
    @ViewBuilder
    private var legal: some View {
        let terms = link(.terms)
        let privacy = link(.privacy)

        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: CU.S.xs) {
                terms
                privacy
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: CU.S.md) {
                terms
                privacy
                Spacer(minLength: 0)
            }
        }
    }

    private func link(_ doc: LegalDoc) -> some View {
        NavigationLink(value: Route.legal(doc)) {
            Text(doc.title)
                .font(.cuCaption)
                .foregroundStyle(CU.C.brand)
                .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(.plain)
    }

    // MARK: Actions

    private func buy() {
        // Anything the last visit said is answered by what happens next.
        entitlement.clearTransientMessages()
        Task { @MainActor in
            await entitlement.buy()
            guard entitlement.isPurchased else { return }
            Haptics.success()
            // The stamp gets a beat, then the sheet takes itself away: somebody who has just paid
            // wants the path back, not a receipt. Shorter under Reduce Motion, where a screen that
            // lingers and then moves on its own is the thing being asked for less of.
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.5 : 1.1))
            dismiss()
        }
    }

    private func restore() {
        Task { @MainActor in
            // `AppStore.sync()` inside puts a system Apple Account prompt on screen, which is why
            // this only ever runs from an explicit tap: never at launch, never in `.task`, never as
            // a fallback when a purchase fails.
            await entitlement.restore()
            if entitlement.isPurchased { Haptics.success() }
        }
    }
}
