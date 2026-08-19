# Working on Etiqo

Etiqo is a shipped iOS app with real users. This file records the rules that are not obvious from
reading the code, and that are expensive to rediscover.

---

## The one that matters most: never destroy someone's progress

**Everything a user has ever done lives in one file, on their device, with no backup anywhere.**

`Library/Application Support/etiqo-progress.json`, inside the app's own container. There is no
account, no server and no iCloud sync. If that file is lost or fails to decode, their miles, level,
streak, stamps, seals, badges, saved phrases, quiz history, review schedule and every language
course they have worked through are gone, permanently, with nothing to restore from.

An App Store update never touches the data container, so **updating is safe by default.** The way
progress gets destroyed is not the update itself. It is a decode failure caused by a careless change
to a persisted type.

### The rule

**Every persisted struct hand-writes `init(from:)` using `decodeIfPresent` with a default for every
single property. Never let Swift synthesize a `Codable` conformance on anything that gets saved.**

Swift's synthesized decoder calls `decode(_:forKey:)` for non-optional properties and **never
consults the property's default value**. So the moment a new non-optional field is added, every save
file written by an older build throws `.keyNotFound`, `ProgressStore.init` catches it, falls back to
a blank `UserProgress`, and somebody's two hundred destinations are gone on the first launch after
an update.

This is not hypothetical. It has already happened once in this project: a file written before
`modulesOpened` existed really did reset on launch. The rule was written down and then not applied
to a new type, which is exactly how it will happen again.

### Practical checklist when touching a persisted type

Persisted types include `UserProgress`, `CountryProgress`, `ModuleMemory`, `ReviewCard`,
`LanguageProgress` and anything they contain.

- [ ] Add the property with a default value
- [ ] Add it to `CodingKeys`
- [ ] Add a `decodeIfPresent(...) ?? default` line to `init(from:)`
- [ ] **Never remove or rename an existing `CodingKey`.** Renaming is a silent data loss for
      everyone who already has that key on disk. Add a new one and migrate.
- [ ] Never change a property's type in place. Add a new key, read the old one, write the new one.
- [ ] Test the real thing: install the OLD build, use it, then install the NEW build **over the
      top without uninstalling**, and confirm the data is still there. `simctl install` over an
      existing app is exactly what an App Store update does.

`ProgressStore.init` already copies any file that fails to decode to
`etiqo-progress.corrupt-<timestamp>.json` before starting fresh, so a bad schema change is at least
recoverable by hand. Do not treat that as a safety net. It is a black box the user cannot open.

---

## Free now, paid later

`Paywall.sellsUpgrade` is `false` in the shipping build. 1.0 is free with no in-app purchase,
because the Canadian GST/HST registration the Paid Apps Agreement depends on is still outstanding.

Everything the purchase needs is already written and tested and stays in the binary:
`EntitlementStore`, the StoreKit listener, `PaywallView`, the free-unit boundary, every lock state.
None of it is reachable while the flag is false, because `ProgressStore.paidUnlocked` answers true
for everyone and all the locks, captions and both paywall triggers read that one predicate.

**Turning the purchase on is one line plus a build.** Do not re-plumb it.

`Paywall.unlockedForTesting` is a different thing: a temporary escape hatch that `GameSelfTest`
fails on while it is true, so a build can never ship with it left on. `sellsUpgrade` carries no
tripwire because false is a correct, shippable state.

### `firstSeenVersion`

`UserProgress.firstSeenVersion` records the marketing version an install first ran, written once and
never rewritten. It exists so a later release can tell an early adopter from a new arrival without
an account, a server or a network call.

It is deliberately local only. iCloud key-value storage would survive delete-and-reinstall too, and
was rejected because it makes network calls, and **"no network request of any kind" is a true and
load-bearing claim** in the privacy policy, the App Store description and the review notes. Do not
break that claim casually; it is one of the few genuinely distinctive things about this app.

Nothing decides anything on `firstSeenVersion` today. Grandfathering early users at 1.1 is a choice,
not an obligation.

---

## Content changes

`Etiqo/Resources/countries.json` is 200 records and about 6 MB. Never read it whole into context;
query it with python3.

The content has been through a guideline pass against 1.1.1, 1.1.5, 1.1.6 and 5.0. Two findings from
that work are worth keeping in mind when writing or editing any country text:

- **Describe expectations, not people.** "Expect X", "it is usual to X", "hosts often X" are safe.
  "They are X", "people here are X" is guideline 1.1.1 territory.
- **Accurate specifics are not a guideline problem, and removing them is.** An accurate
  blood-alcohol limit or fine is useful, checkable information. Stripping it makes the app less
  "particularly useful" under 4.2, which is a real rejection ground, in exchange for avoiding one
  that does not apply. The exception is a stated safe-to-carry quantity, where a stale figure is an
  arrest rather than an inconvenience.

`Tools/lintcourse.py` runs over authored language courses. `GameSelfTest` (opt in via
`SIMCTL_CHILD_ETIQO_GAME_SELFTEST=1`) rebuilds every course three times and is slow but thorough.

---

## Store and hosting

Etiqo is **live**: <https://apps.apple.com/us/app/etiqo/id6797440322>, app ID `6797440322`,
released 18 August 2026, free, iPhone only, iOS 18 or later. The public site is
<https://bradb808.github.io/etiqo-legal/>, built out of this repo into the sibling `etiqo-legal`
checkout and served from its `main` by GitHub Pages. A site change is not published until that
second repo is committed and pushed.

- `Tools/buildlegalsite.py` generates the public legal site **from the same markdown that ships
  inside the app**, so the hosted copy and the in-app copy cannot drift. Mismatched "Last updated"
  dates on one policy is a free rejection. Never hand-edit the HTML.
- Every asset the site needs is committed under `Tools/site-assets/`. It used to read the
  screenshots straight out of a scratch directory, which does not survive between sessions, and
  `build_shots` emptied the output directory *before* it read its inputs — so the first run after
  the scratch directory was cleared deleted all six published images and then failed. Write the
  replacements first, prune afterwards.
- The two App Store badges are **Apple's own SVGs, used unaltered**, because the Identity
  Guidelines forbid redrawing them and permit proportional scaling only. Black lockup on light
  backgrounds, white on dark. The hero band is dark whatever the theme, so it always takes the
  white one; the closer carries both and hides one.
- `Tools/makestoreshots.swift` generates App Store screenshots at both accepted sizes. App Store
  Connect renders the 6.5" row expanded and the **6.9" row collapsed**, so the obvious place to drop
  a file is the one that rejects the larger size.
- Any screenshot with an alpha channel fails at **upload** with `ERROR ITMS-90717`, not at review.
  `Tools/flattenshots.swift` strips it and `Tools/prepshots.py` verifies rather than assumes.
- The app is **iPhone only**. `TARGETED_DEVICE_FAMILY = 1`, and Mac and Vision Pro availability are
  deliberately unticked.

---

## Simulators

Boot **one** simulator at a time. Running the self-test harness across many courses on several
booted simulators has already exhausted this machine's memory twice.
