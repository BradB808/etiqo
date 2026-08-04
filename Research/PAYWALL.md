# Etiqo paywall: the design

Written 4 August 2026. This document decides. It is the builder's instruction sheet, not a survey.
Where a choice was genuinely open, it has been made here and the reason is recorded so nobody
relitigates it in a pull request. Where a decision belongs to the owner and cannot be made in code,
it is in section 9 with the word BLOCKED on it.

Inputs: the three research notes in `paywall/storekit.md`, `paywall/appstore.md`,
`paywall/codebase.md`. Everything they established is taken as read. Everything they left open is
closed below.

**The rule that outranks every other rule in this document: the price string is never hardcoded.
It comes from `product.displayPrice` and from nowhere else.** It appears again at the end of
section 4, because it is the one mistake that is grounds for removal of the app and termination of
the developer account under guideline 2.3.1.

---

## 0. The shape of the thing, in six lines

- One non consumable. Product ID `com.etiqo.app.unlock.all`. No subscription, no tiers, no consumables.
- Free forever, per language, with no clock: the prologue plus the first **three units**.
- One purchase unlocks every remaining unit in every language course, permanently.
- The entitlement lives in StoreKit. The app persists nothing about it. Ever.
- The paywall is a sheet, reachable from four places, never shown at launch.
- Nothing about this feature adds an account, a server, a network call of Etiqo's own, or an analytic.

---

## 1. The product ID

```
com.etiqo.app.unlock.all
```

Reference name in App Store Connect: `Etiqo Full Unlock (all languages, lifetime)` (internal only,
64 character limit, editable later).
App Store display name: `Etiqo Full Course` (17 of the 30 allowed characters).
App Store description: `Every unit in every language, forever` (37 of the 45 allowed characters).

### Why this shape

The ID can never be edited after the product is saved, and it can never be reused by another
product in this app even if the first one is deleted. So it is chosen once, for the life of the
app, and every property of it has to survive facts that are not yet known.

- **Reverse DNS, prefixed with the bundle identifier.** `com.etiqo.app` is the bundle. An auditor
  reading a Sales and Trends report in three years can tell at a glance which app this belongs to.
- **`unlock.all`, not `unlockall`.** Dots read as structure. If a second product ever exists, it
  slots in beside this one (`com.etiqo.app.unlock.something`) instead of colliding with it
  alphabetically or semantically.
- **No price in the ID.** `unlock1099` would be a lie the first time the price moves, and the price
  can move while the ID cannot.
- **No language in the ID.** The product unlocks all of them.
- **No unit count in the ID.** `unlock_after_3` bakes the free boundary into a permanent string.
  The boundary is a product decision that lives in one Swift constant and might one day be four.
- **No year, no version, no `v2`.** There is no v2 of a lifetime unlock.

The string appears in exactly three places and they must be byte identical: the Swift constant
`Paywall.productID`, the `.storekit` configuration file, and the App Store Connect product. Drift
between them does not throw. `Product.products(for:)` silently excludes an unknown identifier, so
the symptom of a typo is an empty array and a paywall with no price, which is why the loading state
in section 4 has to be designed rather than assumed away.

---

## 2. The free boundary, exactly

### The definition

A unit is a **numbered leg**: a `Leg` that is neither the alphabet prologue nor the single stop
Departure finale. That is precisely the set that `CoursePathView.chapterMarks` prints `01 / 02 / 03`
on, which is the number the learner reads on the band. The boundary is defined off leg identity,
never off leg index, because `legs[3]` is unit 3 on the nine script courses and unit **4** on the
twelve Latin script authored courses, where `prologueLeg` returns nil by design.

```swift
// Etiqo/Core/PaidContent.swift

enum Paywall {
    /// Free units per language. One constant, so the boundary is one edit and never a literal 3
    /// scattered across a view, a predicate and a string.
    static let freeUnitCount = 3

    /// Permanent. Must match EtiqoProducts.storekit and App Store Connect byte for byte.
    static let productID = "com.etiqo.app.unlock.all"
}

extension Leg {
    /// The single stop finale. Same test as CoursePathView.isFinale, hoisted here so the path and
    /// the paywall agree by construction rather than by two copies drifting apart.
    var isDeparture: Bool { stops.count == 1 && stops.first?.kind == .departure }
}

extension Course {
    /// The legs the learner reads as 01, 02, 03 on the band. Neither prologue nor Departure.
    var units: [Leg] { legs.filter { !$0.isPrologue && !$0.isDeparture } }

    /// Free forever, in every language, with no clock and no account.
    var freeLegIds: Set<String> {
        let units = units
        // Degenerate case stated rather than left to prefix(): a course with three units or fewer
        // has nothing to sell, so Departure is free too instead of being a paid one stop stub.
        guard units.count > Paywall.freeUnitCount else { return Set(legs.map(\.id)) }
        var ids = Set(legs.filter(\.isPrologue).map(\.id))
        ids.formUnion(units.prefix(Paywall.freeUnitCount).map(\.id))
        return ids
    }
}
```

`freeLegIds` is called once per node while the path scrolls, so memoize it. A `@MainActor` cache
keyed by `course.code` in `PaidContent.swift` is enough: course content is immutable for a given
code within a process.

### What that comes out as, per course kind

**Authored course** (22 languages, 12 units each).

- Free: the prologue where one exists, which is the nine script courses only (Japanese, Arabic,
  Greek, Russian, Hindi, Korean, Thai, Chinese, Ukrainian) and not the twelve Latin script ones,
  then `u01`, `u02`, `u03` in full. Every stop in them: script stops, word stops, grammar stops,
  sentence stops and each unit's checkpoint.
- Paid: `u04` through `u12`, plus the Departure leg.

**Phrasebook course** (the other 97 languages, 8 spine legs, no unit concept in the builder). The
eight spine legs *are* the units, and `chapterMarks` numbers them 01 to 08, so the learner sees
exactly that.

- Free: the `l0` prologue, which always exists here because all 119 lexicons carry pronunciation
  tips, then `l1` Arrival, `l2` Getting by, `l3` Numbers, including their three checkpoints.
- Paid: `l4` Finding your way through `l8` If something goes wrong, plus Departure.

One predicate serves both kinds. There is no special case and there must not be one.

### Three facts that are part of the boundary and not decoration

1. **The prologue is always free.** It is the only place the alphabet is taught. Selling unit 4 of
   Japanese to somebody who has not been allowed to read hiragana is not a business model. Note the
   deliberate asymmetry: on an authored course the script *rows* are staged into units, so hiragana
   rows due at unit 7 sit behind the paywall. That is correct. They are unit 7's content. What must
   never happen is the prologue leg itself going behind it.
2. **A played stop is free forever.** `isPaidLocked` returns false for any stop with
   `record.isPlayed(stop.id) == true`, mirroring what `isUnlocked` already does. Without this, a
   failed entitlement read would re-lock work the learner has finished, which is the single most
   corrosive thing a paywall can do.
3. **Adding a language is free.** The course picker and `StartLanguageView` get no lock. Three free
   units *per language* is the whole feature. A traveller must be able to sample the language they
   actually need before deciding.

### The index space trap, stated so nobody falls into it

`ProgressStore.isUnlocked` indexes over `course.legs.filter { !$0.isPrologue }`, and that list
**includes Departure at the end**. `unlockedLegs` counts in that space. Anything that derives the
free boundary by comparing against `unlockedLegs` inherits an off-by-Departure error. Compute the
boundary from leg identity. Compare against `unlockedLegs` for progression only, never for
entitlement.

---

## 3. Entitlement architecture

### The one sentence version

StoreKit is the database. Etiqo does not own the entitlement, Apple does. The app derives
`isUnlocked` from `Transaction.currentEntitlements` at launch and on every `Transaction.updates`
event, assigns it wholesale, and persists nothing.

### Files to create

| Path | Contents |
|---|---|
| `/Users/bradb/Coding/Cultra/Etiqo/Core/Entitlement.swift` | `UnlockState`, `EntitlementStore`, the `Transaction.updates` listener, `loadProduct`, `refreshEntitlements`, `buy`, `restore`. The only file in the app that imports StoreKit. |
| `/Users/bradb/Coding/Cultra/Etiqo/Core/PaidContent.swift` | `Paywall` constants, `Leg.isDeparture`, `Course.units`, `Course.freeLegIds`, the `freeLegIds` memo, and the `ProgressStore` extension holding `isPaidLocked` / `canPlay` / `lockState`. Imports Foundation only. No StoreKit. |
| `/Users/bradb/Coding/Cultra/Etiqo/Features/Learn/PaywallView.swift` | The sheet. Copy in section 4. |
| `/Users/bradb/Coding/Cultra/Etiqo/EtiqoProducts.storekit` | Local test configuration. Unique basename per the flat bundle namespace rule. Section 8. |

### Files to edit

| Path | Edit |
|---|---|
| `Etiqo/Core/Progress.swift` | Add one non persisted stored property to `ProgressStore`. It cannot live in an extension, so it goes on the class. |
| `Etiqo/EtiqoApp.swift` | Construct `EntitlementStore`, inject it, mirror its state onto `ProgressStore`. |
| `Etiqo/Core/GameProgress.swift` | `cursorStop` switches from `isUnlocked` to `canPlay`. |
| `Etiqo/Features/Learn/CoursePathView.swift` | Three way node state, `currentlyOpenLegIds`, `focusLegId`, `landingTarget`, `drawNewlyOpened`, band lock. |
| `Etiqo/Features/Learn/LearnComponents.swift` | `StopNode` three way state, `CollapsedLegStrip` caption, `RouteIndexRail` VoiceOver, `LegStationHeader` lock glyph. |
| `Etiqo/Features/Learn/LearnHomeView.swift` | `play(_:in:)` guard, paywall sheet, `scrollToCursor` nil case. |
| `Etiqo/Features/Learn/StopPlayerView.swift` | `nextStop` computation, `startNextStop` guard, paywall sheet. |
| `Etiqo/Features/Learn/StopSummaryView.swift` | The wall state in place of `nextPreview`, and the placement sentence. |
| `Etiqo/Features/Profile/SettingsView.swift` | A Purchases section: status row and Restore purchases. |

`project.pbxproj` is not edited. New Swift files under `Etiqo/` are picked up by the synchronized
root group. `EtiqoProducts.storekit` is a new non Swift file and lands in the bundle automatically,
which is why the basename is unique. It is inert at runtime: a `.storekit` file only does anything
when a **scheme** selects it under Run > Options > StoreKit Configuration, and that setting must
read **None** before any archive.

### The type that owns it

```swift
// Etiqo/Core/Entitlement.swift
import StoreKit

/// Three states, not a Bool. `unknown` is the window before the first entitlement pass finishes,
/// and it exists so a paying customer is never shown a wall for one frame at launch. That flash is
/// the worst reviewed failure mode this feature has.
enum UnlockState: Equatable { case unknown, locked, unlocked }

@MainActor
@Observable
final class EntitlementStore {

    private(set) var state: UnlockState = .unknown
    private(set) var product: Product?
    private(set) var purchase: PurchasePhase = .idle

    enum PurchasePhase: Equatable { case idle, buying, awaitingApproval, unverified, failed, restoring }

    private var updatesTask: Task<Void, Never>?

    init() {
        // Started in init, not in a view, and not in .task. Apple: unfinished transactions are
        // delivered "once, immediately after the app launches", so a listener that only exists
        // while the paywall is on screen misses Ask to Buy approvals and cross device purchases.
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                await self?.handle(result)
            }
        }
        Task { await refreshEntitlements() }
        Task { await drainUnfinished() }
        Task { await loadProduct() }
    }

    deinit { updatesTask?.cancel() }
}
```

`isUnlocked` is derived, never accumulated:

```swift
func refreshEntitlements() async {
    var found = false
    for await result in Transaction.currentEntitlements {
        guard case .verified(let transaction) = result else { continue }
        // Deliberately NOT filtered on ownershipType. A .familyShared transaction is a real
        // entitlement. Filtering to .purchased locks out four of five family members the day
        // Family Sharing is switched on, and that switch is a one way door.
        if transaction.productID == Paywall.productID { found = true }
    }
    state = found ? .unlocked : .locked   // assigned wholesale, never OR'd into the old value
}
```

Assigning wholesale is what makes refunds correct with no refund specific code: a revoked product
simply stops appearing in `currentEntitlements`. `state = state == .unlocked || found` would never
go back down and would leave a charged back customer unlocked forever.

### How it is observed

`ProgressStore` must not import StoreKit. `GameSelfTest` drives it, the persistence check
round trips it, and coupling the save layer to the store layer would make both harder to reason
about. So the entitlement is mirrored onto it as one plain property:

```swift
// Etiqo/Core/Progress.swift, on ProgressStore itself, NOT in UserProgress.
/// Mirrored from EntitlementStore. Deliberately not Codable and not part of the save file:
/// resetEverything() blanks UserProgress, and a customer who taps "delete my data" must not
/// also lose the thing they paid for. Starts true because the entitlement is unknown until the
/// first StoreKit pass completes, and being briefly open is better than walling a payer.
var paidUnlocked = true
```

Wired once, in `EtiqoApp`:

```swift
@State private var entitlement = EntitlementStore()
...
RootView()
    .environment(entitlement)
    .onChange(of: entitlement.state) { _, new in
        // .unknown is permissive. See "launch" below.
        progress.paidUnlocked = (new != .locked)
    }
```

Every play path then asks one question, and the signatures of existing call sites do not change:

```swift
// Etiqo/Core/PaidContent.swift
extension ProgressStore {

    /// Beyond the free boundary and not paid for. Pure, no I/O, no StoreKit.
    func isPaidLocked(_ stop: Stop, in course: Course) -> Bool {
        if paidUnlocked { return false }
        if courseProgress(course.code).isPlayed(stop.id) { return false }
        return !course.freeLegIds.contains(stop.legId)
    }

    /// What every path that can START a session must ask. `isUnlocked` keeps meaning progression
    /// and keeps all its existing callers and semantics.
    func canPlay(_ stop: Stop, in course: Course) -> Bool {
        isUnlocked(stop, in: course) && !isPaidLocked(stop, in: course)
    }

    /// The path needs three states, because "not reached yet" and "paid" are opposite messages.
    func lockState(_ stop: Stop, in course: Course) -> StopLockState {
        if isPaidLocked(stop, in: course) { return .paid }
        return isUnlocked(stop, in: course) ? .open : .notReached
    }
}

enum StopLockState { case open, notReached, paid }
```

### Call sites that must switch to `canPlay`

1. `GameProgress.swift:487` `cursorStop(in:)`. Otherwise the cursor and its START pill park on a
   stop the tap will refuse.
2. `CoursePathView.swift:73` `currentlyOpenLegIds`.
3. `CoursePathView.swift:317` into `StopNode`. Use `lockState`, not a Bool.
4. `LearnHomeView.swift:371` `play(_:in:)`. Guard in the model path, not only via `.disabled` in
   the view.
5. `StopPlayerView.swift:570`, where `next` is computed. **This is the important one.**
6. `StopPlayerView.swift:582` `startNextStop()`.

**The bypass, and its fix.** `summary.nextStop` is `course.stopAfter(result.stopId)`, pure route
arithmetic that asks `ProgressStore` nothing. Today that is harmless because finishing stop *n* is
exactly what unlocks stop *n+1*. With a paywall it becomes the hole: a learner finishes the unit 3
checkpoint, taps **Keep going**, and is inside unit 4 with no node tap and no path interaction, and
`finishSession` then records it and raises `unlockedLegs`, so the bypass persists in the save file
and repeats. All 321 Spanish stops are reachable this way. It is also invisible in screenshots,
because the path draws correctly and the path is not what is being tapped.

Fix at line 570, one line of intent:

```swift
let candidate = mode == .stop ? (result.stopId.isEmpty ? nil : course.stopAfter(result.stopId)) : nil
// nil when the next stop is beyond the free boundary, so the summary shows the purchase instead
// of a preview of paid content and a button that would walk straight into it.
let next = candidate.flatMap { progress.canPlay($0, in: course) ? $0 : nil }
```

Then `startNextStop()` keeps its `guard let next = summary?.nextStop` and is safe by construction,
and `StopSummaryView` renders the wall state described in section 5 wherever `nextStop` is nil and
`course.stopAfter` was not.

### Call sites that must NOT be locked

- **Warm up** (`GameScheduler.swift:96`) and **Refresh** (`:179`). Both compose from `memory` keys,
  and a key only enters memory by being graded, so they can only revisit material the learner has
  already legitimately played. Reviewing what you already earned is not a leak.
- **`replayStop`** (`StopPlayerView.swift:591`). Only ever the stop just played.
- **Placement.** See below.
- **The course picker.** Adding a language stays free.

### Placement

`CourseBuilder.placementLegs` keeps `wordLegCount - 3` legs, so a perfect run writes
`unlockedLegs = 10` on a 12 unit course, opening nine units before a single stop is played, and it
fires automatically the moment a language is picked.

**Decision: do not change placement and do not clamp what it writes.** Placement runs once per
course, it is a measurement rather than a sale, and clamping the credit to 3 would destroy
something the learner earned and can never re-earn. The paid predicate composes on top of the
frontier: a learner placed into unit 7 without paying plays the prologue and units 1 to 3 like
everyone else, and units 4 to 7 render as paid rather than as unreached. The instant the purchase
lands, the full credit is honoured with no re-run and no "take the test again".

Refusing placement to a non payer is the wrong alternative. It hides the one screen that tells an
experienced traveller this app is for them, and it makes the free tier feel like a demo.

The placement summary sentence has to stop over-promising, though. `StopSummaryView.subtitle`
currently says "We've opened the first 9 legs. The rest is yours to play." For a non payer that is
false. Section 4 has the replacement.

### What happens at launch

1. `EtiqoApp` constructs `EntitlementStore`. `init` starts the `Transaction.updates` listener
   **first**, then kicks off `refreshEntitlements()`, a drain of `Transaction.unfinished`, and
   `loadProduct()`. All four are independent and none blocks the UI.
2. `state` is `.unknown`, `progress.paidUnlocked` is `true`, and the path renders exactly as it does
   today. Paid units of a non payer are behind the progression frontier anyway, so they draw in the
   ordinary not-yet-reached treatment and nothing about the purchase is visible yet.
3. The first `currentEntitlements` pass completes, typically before the first frame, and sets
   `.unlocked` or `.locked`. On `.locked` the path adopts the paid treatment.
4. **The paywall is never presented while `state == .unknown`.** Section 5.

**Why `.unknown` is permissive rather than restrictive.** The exposure of being briefly open is a
few milliseconds during which a non payer would have to tap a stop they have already reached. The
exposure of being briefly closed is a paying customer watching a paywall flash over content they
own, on every cold launch, and writing a review about it. `AppStore.sync()` is not an acceptable
belt and braces here: Apple's documentation explicitly forbids calling it outside an explicit tap,
because it throws an Apple Account password prompt.

### Offline

`currentEntitlements` is documented as being kept available to the app automatically, which implies
an on device signed store rather than a live request, and practitioner reports describe it as a
local cache. Apple never states the offline behaviour in so many words, so it is genuinely
undocumented.

**Decision: persist nothing, and derive from `currentEntitlements` on every launch.** Reasons: it
is Apple's documented design ("your app can immediately get the current entitlements"), it makes
refunds correct with zero refund specific code, and it keeps the privacy claim in
`PrivacyInfo.xcprivacy` literally true with `NSPrivacyCollectedDataTypes` still empty.

The residual risk is a payer on a plane whose device has somehow never synced, who would see the
wall and whose recovery is the Restore button. This is exactly the case a `.storekit` file cannot
prove, so it goes on the sandbox verification list in section 9. If it is ever observed, the fix is
an optimistic `UserDefaults` hint that seeds the first frame as `.unlocked` and that any completed
pass can revoke within the same session. Ten lines, and not to be written speculatively.

### Fresh install

Nothing to do, and no button to press. Apple, verbatim: "When users reinstall your app or download
it on a new device, the app automatically has all transactions available to it upon initial launch.
There's no need for users to ask your app to restore transactions." The launch sequence above is
the whole mechanism. A fresh install by a new Apple Account comes up `.locked`, with three free
units per language intact, which is correct.

### After a restore

`AppStore.sync()` returns `Void` and tells you nothing by itself, so the sequence is always sync,
then re-read, then report:

```swift
func restore() async {
    purchase = .restoring
    // Shows a system Apple Account prompt. Only ever from an explicit tap. Never at launch,
    // never in onAppear, never automatic.
    try? await AppStore.sync()
    await refreshEntitlements()
    purchase = .idle
}
```

The caller reports the outcome either way. Section 6.

### Buying

```swift
func buy() async {
    guard let product else { return }
    purchase = .buying
    do {
        switch try await product.purchase() {

        case .success(let verification):
            switch verification {
            case .verified(let transaction):
                await refreshEntitlements()   // grant access from the source of truth, first
                await transaction.finish()    // tell the App Store it was delivered, second
                purchase = .idle
            case .unverified:
                // Apple says only "handle based on your business model". For a 10.99 one off with
                // no server: do not unlock, and do not finish, because finishing claims delivery.
                // Unlocking here would make the paywall trivially bypassable on a jailbroken
                // device; crashing would be worse UX than a sentence.
                purchase = .unverified
            }

        case .pending:
            // Ask to Buy. A parent must approve, possibly hours later and on a later launch, and
            // the transaction arrives on Transaction.updates. Treating this as failure is what
            // makes a child tap buy again and spam their parent.
            purchase = .awaitingApproval

        case .userCancelled:
            purchase = .idle          // silence. No alert, no error, no log.

        @unknown default:
            purchase = .idle
        }
    } catch is CancellationError {
        purchase = .idle
    } catch {
        // StoreKitError has its OWN .userCancelled that arrives as a thrown error rather than a
        // result case, so it has to be swallowed here too.
        if case StoreKitError.userCancelled = error { purchase = .idle } else { purchase = .failed }
    }
}
```

Order is not negotiable: grant access, then `finish()`. Skipping `finish()` leaves the transaction
unfinished forever and `Transaction.updates` re-delivers it at every launch.

Purchase options Etiqo does not pass: `appAccountToken` (there is no account, and passing one would
mint an identifier the product promises does not exist), `quantity`, `promotionalOffer`.

`AppStore.canMakePayments` is checked before rendering the buy button. When false, a parental
restriction or MDM profile is blocking purchases and the button is replaced with the sentence in
section 4 rather than left to fail on tap.

---

## 4. What the paywall says

Etiqo's voice is plain and honest and the paywall does not get to be the exception. The copy below
is final. It is not a starting point for a marketing pass.

### The sheet, top to bottom

**Dismiss control.** Top leading. `IconButton(symbol: "xmark")`, 44 by 44 points minimum, full
contrast `CU.C.text` on `CU.C.surface1`, present on the first frame with no delay. The sheet is
also swipe dismissible. Accessibility label: "Close".

**Title**, `.cuTitle`, `CU.C.text`:

> Unlock every unit

**Subtitle**, `.cuBody`, `CU.C.textSoft`:

> The first three units of every language are free, always. This is for everything after them.

**Four rows**, symbol in `CU.C.brand` at `Font.cuMicroSize`, title `.cuLabel` in `CU.C.text`, body
`.cuCallout` in `CU.C.textSoft`:

| Symbol | Title | Body |
|---|---|---|
| `books.vertical.fill` | Every unit, every language | All 119 courses, and any course added in a later update. |
| `checkmark.seal.fill` | One payment, not a subscription | Nothing renews, nothing expires, and there is nothing to cancel. |
| `arrow.clockwise.icloud` | Yours on any iPhone | Restores on any iPhone signed in to the same Apple Account. |
| `iphone.and.arrow.forward` | Still no account, still offline | Etiqo has no sign in, no ads and no tracking. That does not change. |

Row 1 promises that future courses are included. That is a real commitment and it is deliberate:
the product is one purchase that unlocks everything forever, and hedging it would be the dishonest
option. Hardcoding `119` is acceptable only if it is read from the catalog count; if that is not a
one line read, drop the number and write "Every unit of every language course, including courses
added later."

Row 3 says "Apple Account", not "iCloud" and not "your account", because Etiqo has no account.

**The family line**, rendered **only** when `product.isFamilyShareable == true`, `.cuCallout`,
`CU.C.textSoft`:

> Shared with your Family Sharing group.

Apple asks that the UI indicate whether a product can be shared. Reading the flag from the product
means the copy is right whichever way the owner decides in section 9, with no code change.

**The button.** `PrimaryButton`, full width, `CU.C.brand`. Its label carries the price:

- While `product == nil`: title `Checking the price`, `enabled: false`. **No price is rendered at
  all.** Not a placeholder number, not a struck through number, not "10.99".
- When loaded: `Unlock everything for \(product.displayPrice)`.
- While `purchase == .buying`: title `Contacting the App Store`, `enabled: false`.
- When `AppStore.canMakePayments == false`: no button. In its place, `.cuCallout` in
  `CU.C.textSoft`: "Purchases are turned off on this iPhone. The first three units of every
  language are still yours."

Under the button, `.cuCaption` in `CU.C.textSoft`:

> One time purchase. Handled by Apple.

**Restore.** Directly under that line, `SecondaryButton(title: "Restore purchases")`. It must be
visible without scrolling on an iPhone SE at the default text size. Section 6.

**Legal.** Two links side by side, `.cuCaption`, `CU.C.brand`, full contrast rather than grey on
grey: `Terms of Use` and `Privacy Policy`. Both push `LegalDocumentView` via the existing
`Route.legal(.terms)` and `Route.legal(.privacy)`.

### State messages inside the sheet

Rendered inline, in place of the caption under the button. Never as a modal alert, because an alert
on top of a sheet on top of the path is three layers of chrome for one sentence.

| State | Copy |
|---|---|
| `.awaitingApproval` | Waiting for approval. You can keep playing the free units while you wait, and this unlocks as soon as it is approved. |
| `.unverified` | We could not verify that purchase. If you have already paid, tap Restore purchases. |
| `.failed` | That did not go through. Nothing was charged. |
| Restore found it | Everything is unlocked. Thank you. |
| Restore found nothing | No purchase found on this Apple Account. |

`.userCancelled` produces nothing. No message, no haptic, no state change.

### Sentences that must never appear

These are not stylistic preferences. Etiqo sells a non consumable, so subscription boilerplate is
factually wrong here and lands on the wrong side of guideline 2.3.1. Most paywall templates on the
internet ship it.

- "Renews automatically", "cancel anytime", "payment will be charged to your Apple Account at
  confirmation and renews unless cancelled 24 hours before the end of the period".
- Any struck through price, "was", "normally", "save X%", "limited time", "today only". There is no
  discount. Inventing one is 2.3.1's "false price".
- Any countdown, any timer, any "2 free units left", any badge on the tab bar.
- "Pro", "Premium", "Plus", "Unlimited". The product has a name: the full course.
- "Free trial". Etiqo's free tier is a permanent content boundary with no clock. Calling it a trial
  misdescribes it and would imply a Price Tier 0 "XX-day Trial" product that does not and must not
  exist.

### The placement sentence

`StopSummaryView.subtitle`, `.placement` case, when the learner is not unlocked and placement
credited past unit 3:

> You placed at unit 7. Units 1 to 3 are yours now, and unit 7 is waiting when you unlock the rest.

Unit numbers come from `Course.units.firstIndex` of the credited leg, not from `unlockedLegs`. When
the learner is unlocked, or placement credited three units or fewer, the existing sentence is
correct and stays.

### Again, because it is the one that ends the app

**The price string is never hardcoded.** `product.displayPrice` is a `String` already formatted for
the storefront's locale. `Product.price` is a `Decimal` for arithmetic and carries no currency, so
formatting it by hand produces a number with the wrong symbol in most of the world. A paywall that
renders "$10.99" to a customer in Japan is "promoting a false price", which guideline 2.3.1 makes
grounds for removal of the app from the App Store and termination of the developer account. There
is no build configuration, no debug shortcut and no placeholder in which a literal price string is
acceptable in this codebase. If `products(for:)` has not returned, the paywall shows no price.

---

## 5. Where the paywall appears

### The four triggers, and nothing else

1. **Tapping a stop node inside a paid unit on the course path.** The node is **not**
   `.disabled(true)`. A tap opens the paywall, which is the one useful thing a tap there can do.
2. **Tapping the band or the collapsed strip of a paid unit.**
3. **The stop summary after the last free stop.** When `nextStop` is nil but `course.stopAfter`
   returned something, the summary replaces `nextPreview` and "Keep going" with the wall state
   below.
4. **Settings.** A Purchases section, always present. Section 6.

Presentation is a local `@State private var showPaywall = false` at each of the three view sites
(`LearnHomeView`, `StopPlayerView`, `SettingsView`), each presenting the same `PaywallView` with
the same copy. There is no global presenter object and no reason enum: three local sheet states
cannot fight each other, and one honest paywall reads correctly from all four entry points.

### Where it must never appear

- On launch, on first launch, or during onboarding.
- After every stop, or on any schedule.
- Over a session in progress.
- On the course picker or when adding a language.
- While `entitlement.state == .unknown`.
- Immediately again after being dismissed.

Dismissing it always returns the learner to the course path with the prologue and units 1 to 3
fully playable. Never to a locked screen.

### What a locked leg looks like

The design's existing rule stands: **no padlocks shouting down a column of nodes.** The file header
in `LearnComponents.swift` says so and `CoursePathView.swift` repeats it. The purchase is per unit
and beyond, so the lock belongs on the unit band, which is already the handle for a unit as a whole.

**Nodes inside a paid unit.** Keep the `CU.C.surface3` fill, but keep the leg's ink ring at reduced
weight, around `ink.line.opacity(0.35)` at 1pt, instead of the `CU.C.hairlineStrong` used for
not-yet-reached. They must read as *present*, not *absent*. Not disabled. VoiceOver label appends
"included with the full course" instead of "locked"; hint becomes "Opens the full course" instead of
"Finish the stop before it first".

**The band.** One `lock.fill` glyph at `Font.cuMicroSize` in the leg's `ink.bandInk`, beside the
ordinal chip. One per unit, not one per stop. `TierPips` are suppressed for a unit that cannot be
played. The glyph sits in the row with `ordinalMark` and `disclosure` in **both** the inline and the
stacked layout, since the header already splits to stacked at accessibility sizes, and it is sized
off `Font.cuMicroSize` rather than a raw point value.

**The folded strip.** `captionText` changes from `"\(total) STOPS AHEAD"` to
`"\(total) STOPS · IN THE FULL COURSE"` for a paid leg. The trail and the dashed stamp are unchanged;
an unwalked route already reads correctly.

**The index rail.** A paid stub goes `CU.C.textSoft` rather than `CU.C.textFaint`, carrying the same
small lock, and its VoiceOver line becomes "included with the full course" instead of "not open yet".

**Colour.** Do **not** use `CU.C.gold` or `CU.C.goldTint`. Gold is already spent on Fluent and is
the app's one scarcity colour; reusing it makes a paid unit read as an achievement. The lock takes
the leg's own ink. The paywall's call to action takes `CU.C.brand`.

**Never** apply the paid treatment to the prologue, to units 1 to 3, or to any stop with
`record.isPlayed(stop.id) == true`.

### The stop summary wall state

Replacing `nextPreview` and the "Keep going" button:

- Heading, `.cuHeading`: `That's the free units done.`
- Body, `.cuCallout`, `CU.C.textSoft`: `Unit 4 onwards is in the full course, in this language and every other one.`
- `PrimaryButton(title: "See what's included")` opening the paywall. Not "Buy now", not "Unlock
  now" with a price the sheet has not loaded yet.
- `SecondaryButton(title: "Back to the path")`, which is also what the swipe and the close control
  do. The exit is never harder to find than the purchase.

### Cosmetic call sites that will look wrong if skipped

- `CoursePathView.swift:79` `focusLegId` falls back to `course.legs.last`, which is Departure, on
  the assumption that no cursor means finished. With a paywall, no cursor also means walled. Fall
  back to the **last free unit**, not to Departure.
- `CoursePathView.swift:246` `land` / `landingTarget` and `LearnHomeView.swift:425`
  `scrollToCursor` both give up on a nil cursor, dropping a walled learner at stop one of a 321 stop
  course. Same fallback.
- `CoursePathView.swift:285` `drawNewlyOpened`: on purchase every remaining leg enters
  `currentlyOpenLegIds` at once and `opened.first` on a `Set` animates an arbitrary one. Guard it:
  when more than one leg opens in a single change, that is a purchase and not progression, so draw
  them without the single leg ink animation. This is the most important frame in the app and it must
  not look like a glitch.

---

## 6. Restore Purchases

Two locations, one method, never automatic.

1. **On the paywall**, immediately under the buy button, as a `SecondaryButton`. It must be visible
   without scrolling on the smallest supported iPhone at the default text size. Guideline 3.1.1
   requires a restore mechanism for restorable in-app purchases, a non consumable is the canonical
   restorable purchase, and a missing or buried Restore control is a routine rejection.
2. **In Settings**, a new section placed above "Legal":

```
Section("Purchases") {
    // Locked:
    settingLabel("lock.open.fill", "Unlock every unit", "The first three units of every language are free. This opens the rest.")  -> opens the paywall
    settingLabel("arrow.clockwise", "Restore purchases", "Already paid? Bring it back on this iPhone.")

    // Unlocked:
    settingLabel("checkmark.seal.fill", "Full course unlocked", "Every unit in every language. Thank you.")
}
```

Restore stays visible in Settings even when unlocked, because a family member on a shared purchase
may need it and because it costs one row.

Behaviour, both places: `AppStore.sync()` then `refreshEntitlements()` then report. Apple's own
IMPORTANT box says `sync()` must only ever run in response to an explicit user action, because it
displays a system Apple Account authentication prompt. It is never called at launch, in `onAppear`,
in `.task`, on a retry timer, or as a fallback when a purchase fails.

It always reports a result, in the sheet inline or as a Settings alert: "Everything is unlocked.
Thank you." or "No purchase found on this Apple Account." A Restore button that appears to do
nothing is the same rejection as no Restore button.

For Etiqo specifically this is not a compliance box. With no account and no server, Restore is the
**only** way a customer who changes phone or reinstalls gets their purchase back.

---

## 7. Refunds and revocation

The app learns through the same two mechanisms it already uses, and needs no refund specific code:

1. `Transaction.updates` fires with the revoked transaction, and `handle` re-derives from
   `currentEntitlements`.
2. On the next launch, the refreshed pass simply does not see the product, because Apple's
   documentation states that products the App Store has refunded or revoked do not appear in
   `currentEntitlements`.

Either way `state` becomes `.locked`, `progress.paidUnlocked` becomes false, the path re-adopts the
paid treatment, and the paywall becomes reachable again. This is exactly why the entitlement is
never a persisted boolean.

What must happen alongside it:

- **Progress is not touched.** Not the streak, not the miles, not the badges, not `unlockedLegs`,
  not `memory`, not a single stop record. Nothing Apple says requires it and deleting a learner's
  work over a chargeback is punitive. A refunded customer who buys again finds everything intact.
- **Played stops stay playable forever.** `isPaidLocked` returns false for anything played. A
  learner who reached unit 9 and then refunded keeps units 1 to 3 plus every stop they actually
  completed, and units they never opened return to paid. That is the honest boundary.
- **No alert, no accusation, no "your purchase was revoked" banner.** The customer asked Apple for
  the refund and Apple already told them. A dialog here reads as a shakedown.
- **Placement credit survives.** `unlockedLegs` is progression, and the paid predicate composes on
  top of it, so the credit is honoured again the moment a repurchase lands.
- `Transaction.beginRefundRequest(in:)` is **not** built. Apple's refund flow is one tap away in the
  system UI and the in-app sheet is surface area a 10.99 non consumable does not need.

Family Sharing revocation, if sharing is ever enabled, arrives by exactly the same route with no
extra code, because a revoked shared entitlement also just disappears from `currentEntitlements`.

---

## 8. Test plan

All of it runs against `Etiqo/EtiqoProducts.storekit`, locally, in the already booted simulator, with
no network, no Apple Account, no App Store Connect product and no Paid Apps Agreement. **Nothing
below is blocked today.**

### Setting it up

1. File > New > File from Template, filter `storekit`, choose **StoreKit Configuration File**, leave
   "sync with App Store Connect" **unselected**, save as `EtiqoProducts.storekit` under `Etiqo/`.
2. Add one **Non-Consumable**: product ID exactly `com.etiqo.app.unlock.all`, reference name
   `Etiqo Full Unlock`, price 10.99, at least one localization. The price here is a placeholder with
   no relationship to real price points; it proves `displayPrice` renders, and proves nothing about
   what a customer will pay.
3. Edit Scheme > **Run** > **Options** > **StoreKit Configuration** > select the file. This is a
   scheme change. `project.pbxproj` is not touched.
4. Before any archive, set it back to **None**.

### The cases

| # | Case | Drive it by | Must be true |
|---|---|---|---|
| 1 | **Buy** | Reach unit 4 on any course, tap a node, tap the buy button, complete the sheet | `.success(.verified)`; `refreshEntitlements` runs before `finish()`; every unit in **every** language opens, not just the current one; the sheet dismisses itself; the path redraws without a per-leg ink animation storm |
| 2 | **Cancel** | Tap the buy button, dismiss the system sheet | No alert, no error text, no haptic, no state change. `purchase` returns to `.idle`. This is the most common bad-paywall complaint there is |
| 3 | **Pending (Ask to Buy)** | Configuration Settings > Purchase Options > enable **Ask to Buy**, then buy and choose Ask | Sheet shows "Waiting for approval"; nothing unlocks; the free units stay playable; no error anywhere |
| 3b | **Pending, approved** | In the Xcode transaction manager, control-click the pending transaction and **Approve** | It arrives on `Transaction.updates` and unlocks with the app already running. Then repeat with the app relaunched between request and approval, which is the case the launch listener exists for |
| 3c | **Pending, declined** | **Decline** it instead | Nothing unlocks, nothing errors, the sheet is dismissible |
| 4 | **Restore, entitled** | Buy, delete all transactions is NOT used here; just tap Restore | Reports "Everything is unlocked", state stays unlocked |
| 4b | **Restore, not entitled** | Delete all transactions, relaunch, tap Restore | Reports "No purchase found on this Apple Account", stays locked, no error styling |
| 5 | **Revoke** | Refund the transaction in the Xcode transaction manager | State returns to locked within the running session; paid units re-adopt the paid treatment; **every played stop is still playable**; streak, miles, badges and `unlockedLegs` are byte identical before and after |
| 6 | **Offline** | Turn off the Mac's network, cold launch | The app never blocks on the entitlement read; an entitled user is not walled; a `.locked` user sees no error, only the paywall |
| 7 | **No products** | Configuration Settings > Simulated StoreKit Failures > enable a Load Products failure | The paywall shows **no price**, the buy button is disabled and reads "Checking the price", Restore still works, nothing crashes and no placeholder number appears anywhere |
| 8 | **Wrong ID** | Temporarily change the product ID in the `.storekit` file only | Identical to case 7. This is the shape a production typo takes, and it is why case 7 is a designed state rather than an accident |
| 9 | **Fresh install** | Delete all transactions, delete the app's data | Comes up locked; prologue plus three units playable in **three different languages** at once, one authored with a script, one authored Latin, one phrasebook |
| 10 | **Storefront** | Change storefront and locale in the configuration editor | The price string changes symbol and format. If any number on screen does not change, a literal has been hardcoded and the build is not shippable |
| 11 | **Boundary, authored Latin** | Spanish, no prologue | Free ends after `u03`. If `u04` is free, somebody used `legs.prefix(4)` |
| 12 | **Boundary, authored script** | Japanese, has a prologue | Prologue free, free ends after `u03`, and the hiragana rows staged into unit 7 are correctly paid |
| 13 | **Boundary, phrasebook** | Any of the 97 | `l0` plus Arrival, Getting by, Numbers free; Finding your way paid; Departure paid |
| 14 | **The bypass** | Finish the unit 3 checkpoint, look at the summary | No `nextPreview` of paid content, no "Keep going" button, the wall state instead. Then buy, and confirm "Keep going" returns |
| 15 | **Placement** | Fresh course, ace the placement | Summary states the placed unit honestly; units 4 to 7 render paid, not unreached; the path lands on the wall rather than on Departure; after buying, the full credit is live with no re-run |
| 16 | **Warm up and Refresh** | Locked account with played material | Both still work and draw only from played material |
| 17 | **Reset** | Settings > delete everything, then relaunch | The entitlement **survives**, because it was never in `UserProgress`. An unlocked user is still unlocked with a blank course |
| 18 | **Payments disabled** | Screen Time > Content and Privacy Restrictions > disallow purchases | No buy button; the "purchases are turned off" sentence instead; free units unaffected |
| 19 | **Dynamic Type at AX5** | Every screen touched | The paywall button label wraps rather than truncates and the price stays legible; the band lock sits correctly in the stacked layout; the summary wall state fits |
| 20 | **VoiceOver** | Path and paywall | Paid nodes say "included with the full course", not "locked"; the rail says the same; the close control is reachable first |
| 21 | **Self test** | Run `GameSelfTest` | Check 1 structure and check 8 persistence both pass. If check 8 fails, something became a required Codable key; if check 1 fails, something trimmed `course.legs` |

Case 21 is not optional. The lock must never trim `course.legs` or `course.stops`. Trimming
renumbers every stop after the cut, changes what each checkpoint believes has been taught, breaks
the curriculum gate, makes `Course.stopAfter` lie and fails structure checks on all 119 courses. The
lock is a question asked **about** a stop, never a filter **over** the route. That is the single most
important structural rule in this document.

`StoreKitTest` / `SKTestSession` automation is available and is not built for 1.0. There is a single
shared test environment, so such tests must run serially, and the manual matrix above covers the
same ground at a fraction of the cost.

---

## 9. BLOCKED. Do not build these yet

Everything in sections 1 to 8 can be built and tested today. The following cannot, and attempting
any of them is out of scope, out of authority, or both.

### Blocked on the owner's paperwork, which is a strictly sequential chain

The Paid Apps Agreement reads **Pending User Info**, there is **no bank account**, and **both** tax
forms read **Missing Tax Info**. These gate Apple's sandbox as well as the store, and only the
Account Holder can do them: U.S. Tax Questionnaire, then Canadian GST/HST Form 506, then the bank
account, and then the agreement flips to Active on its own. Realistically several days to two weeks.

Therefore, do not:

- **Create the in-app purchase in App Store Connect.** Zero products exist for Etiqo today. Creating
  one burns the product ID permanently and it is the owner's real account. Also worth ten minutes of
  the owner's time once the agreement is Active: the Small Business Program, which is 15% instead of
  30% and roughly 1.65 per sale, and Apple does not enrol you automatically.
- **Attempt any sandbox or TestFlight purchase testing.** Apple's requirement is explicit: the
  agreement must be **Active** to test in-app purchases in the sandbox, and TestFlight purchases run
  against the sandbox. Use the `.storekit` file.
- **Ship a paywalled TestFlight build.** Testers would meet a buy button that cannot work. Worse,
  1.0 has been on TestFlight with everything open, so existing testers past unit 3 will hit a wall
  the first time they run a paywalled build. When that build does go out, the "What to Test" note
  has to say so. This is goodwill, not App Review.
- **Capture or upload the IAP review screenshot.** It must show the real paywall with the real price
  from the real product, at 1284 by 2778, flattened. It cannot be captured from a `.storekit` file
  because the price is a placeholder. It is the last step, not an early one.

### Blocked on an owner decision, not on code

- **Base currency, USD or CAD.** 10.99 sits exactly on a price point rung above 9.99, but only the
  base storefront sees exactly 10.99 and Apple derives the other 174. USD is the recommendation.
  Nothing in the app changes either way, because the price is never hardcoded.
- **Family Sharing on the product: DECIDED, OFF.** Chosen by the owner on 4 August 2026. It stays a
  one way door, so it can be switched on later if that turns out to be wrong, and never off again.
  `EtiqoProducts.storekit` already says `"familyShareable": false`, and App Store Connect must be
  set to match when the product is created. The code needs no change either way: it reads
  `product.isFamilyShareable` rather than assuming, and never filters entitlements on
  `ownershipType`, which is the mistake that would lock out four of five family members if sharing
  were ever turned on.
- **Tax category** on the product. A required field, and the label is unconfirmed. Read the dropdown.
- **The EU DSA trader declaration.** Route A, "not a trader", rested on Etiqo being free with no
  revenue and dies the moment it sells. It is now Route B (declare trader, publish a P.O. Box, clear
  Apple's verification) or Route C (drop the 27 EU storefronts, and still declare). Second longest
  lead time after the money chain.

### Blocked on things outside this feature

- **The hosted Privacy Policy and Terms of Use URLs.** Guideline 5.1.1(i) requires the privacy
  policy in the App Store Connect metadata field **and** in the app. The in-app copies already
  exist; the hosted pages do not. When they are written, the "Last updated" date must match the copy
  compiled into the binary exactly. Two dates on one policy is a free rejection.
- **The App Store description and screenshots.** Guideline 2.3.2 now requires them to make clear
  that content beyond three units per language requires a purchase. That is a metadata task and it
  is not this build's work, but it must not be forgotten: the paywall cannot ship as a metadata only
  change anyway, because a first in-app purchase must be submitted with a new app version.

### Do not build, on principle

- **Any external purchase link.** The External Purchase Link Entitlement exists on the U.S.
  storefront and it would mean a payment page, a customer record and an entitlement server. That
  destroys the "no account, no server, no tracking" property for a few points of margin on a 10.99
  product. Guideline 3.1.1 otherwise forbids license keys, QR codes and every other unlock mechanism.
- **A "XX-day Trial" product.** Etiqo's free tier is a content boundary, not a clock.
- **Promoted in-app purchase artwork.** A 1024 square public asset and another 2.3.2 surface, for no
  benefit on a first release.
- **Any analytics on the paywall.** No impression counting, no funnel, no third party SDK. There is
  no server and there will not be one for this.

### Two things only the sandbox can prove, so schedule them

1. That the shipped product ID matches App Store Connect exactly. A typo is invisible locally and
   fatal in production. Xcode's synced configuration mode closes this gap once the product exists.
2. That **restore on a fresh device** genuinely returns the entitlement, and that a cold offline
   launch on an entitled device does not wall the customer. With no account and no server, restore is
   the only recovery path, so these are the two behaviours that must be verified in sandbox before
   release rather than assumed.

## The product id, in one line for the person typing it in

`com.etiqo.app.unlock.all`

Copy it, do not retype it. The app asks the App Store for this exact string, the customer never
sees it, and a single wrong character means the paywall shows no price and a dead button with no
error anywhere saying why, which looks identical to being offline. It can never be renamed and can
never be reused even after deletion, because every purchase Apple has ever recorded points at it.
The Reference Name beside it is a label for reports only and can be changed freely: "Full course
unlock" is fine.

