# Etiqo: submission day working document

Written 3 August 2026. App **Etiqo**, Apple ID **6797440322**, bundle **com.etiqo.app**, Team **R47T8JJHYX**.
Version 1.0 is in **Prepare for Submission** and has never been submitted.

**How to read the source tags.** Every fact carries where it came from:
`[console]` read live in App Store Connect on 3 Aug 2026 · `[specs]` Apple developer documentation ·
`[guidelines]` App Review Guidelines and Apple help pages read on 3 Aug 2026 ·
`[process]` Apple process documentation · `[verified]` I checked the file in this repo myself ·
`[community]` developer-forum practice, not Apple policy · `[UNVERIFIED]` nobody has confirmed this,
do not act as if it is known.

This is not legal advice.

---

## 1. What is blocking right now

**The biggest blocker is that there is no website.** Two fields are mandatory and both need a live,
publicly reachable page that exists nowhere today: **Privacy Policy URL** and **Support URL**
`[console]`. `Research/SUBMISSION.md` says to use "GitHub Pages off this repository", and **that is
now wrong**: `github.com/BradB808/etiqo` returns 404 to an anonymous fetch, so the repo is private,
and GitHub Pages on a private repo needs a paid GitHub plan `[guidelines]`. Everything else on this
list is typing, clicking, or exporting images. This one is the only blocker with an outside
dependency, and it is one evening of work that has not started.

**The biggest piece of work overall is not on this list**, because it is not a console field: a
content-safety and accuracy pass over the 200 shipped country files against guidelines 1.1.1, 1.1.5
and 1.1.6. That is section 6. It is measured in days, not hours, and nobody has begun it.

### Hard blockers, hardest first

| # | Blocker | What "done" looks like | Source |
|---|---|---|---|
| 1 | No hosted privacy policy | A stable public URL, no login, no interstitial, serving `privacy-policy.md` as HTML. Pasted into App Privacy > Privacy Policy URL | `[console]` `[guidelines]` |
| 2 | No hosted support page | Same site, an `index.html` with a working contact route. Pasted into version page > Support URL. Guideline 2.1 names "empty websites" as grounds for rejection | `[console]` `[process]` |
| 3 | No screenshots at any size | At least 1, target 5 to 8, at the iPhone size ASC asks for, alpha channel stripped, showing the app in use | `[console]` `[specs]` |
| 4 | Description empty (4,000) | Written, evergreen, no legal or safety promises | `[console]` |
| 5 | Age Ratings questionnaire never started | Seven-step wizard completed, calculated rating 13+ | `[console]` `[guidelines]` |
| 6 | App Privacy questionnaire never started | "No, we do not collect data from this app", then **Publish**. One answer ends the flow | `[console]` |
| 7 | Primary Category not selected | One of Reference / Travel / Education chosen. See section 8, this is undecided | `[console]` |
| 8 | Content Rights not set up | Answered **Yes**, third-party content with rights held (flags MIT, country data ODbL) | `[console]` `[guidelines]` |
| 9 | Price Schedule not set | Free tier chosen explicitly. A free app still needs a price schedule | `[console]` |
| 10 | App Availability not set | Territories chosen. See section 8, this is undecided | `[console]` |
| 11 | Keywords empty (100) | Written, comma separated, no spaces after commas | `[console]` `[specs]` |
| 12 | Copyright empty (200) | Filled. Apple adds the © symbol itself | `[console]` |
| 13 | Subtitle empty (30) | Written. Must not imply a child audience (guideline 2.3.8) | `[console]` `[guidelines]` |
| 14 | App Review contact empty | First name, last name, phone, email all filled | `[console]` |
| 15 | **"Sign-in required" is ticked with blank credentials** | Unticked. Etiqo has no accounts. One click | `[console]` `[guidelines]` |
| 16 | No build attached to version 1.0 | Build 1.0 (4) uploaded and selected. TestFlight availability does not carry over | `[console]` `[process]` |
| 17 | EU DSA trader status not declared | Declared. See section 2 item 3 and section 8 | `[console]` `[guidelines]` `[process]` |

Item 15 is the one that gets missed. It is ticked by **default** on an app with no sign-in, and
leaving it ticked means Metadata Rejected while a reviewer waits for a login that does not exist
`[console]` `[guidelines]`.

### Not blocking, but decide before you press anything

- Release option is currently **"Automatically release this version"** `[console]`. Recommendation is
  to change it to **Manually release** so approval and publication are two events you control
  `[process]`. Phased release is **not available for a new app**, only for version updates `[process]`.
- **Apple Vision Pro availability is checked**, and ASC already says "Version 1.0 is not compatible"
  `[console]`. Untick it or accept that it will not appear there.
- **Apple Silicon Mac availability is checked** `[console]`. Decide deliberately, section 8.
- **App Distribution Method is Public** `[console]`, which is right, and ASC warns it **cannot be
  changed after approval** `[console]`.
- Promotional Text (170), Marketing URL, App Review Notes, Secondary Category and App Accessibility
  are all optional and all empty `[console]`. Notes are worth writing anyway, section 6.

### Things that look alarming and are not

- **Paid Apps Agreement "Pending User Info", no bank account, both tax forms "Missing Tax Info"**
  `[console]`. None of these block a free app with no in-app purchases. The **Free Apps Agreement is
  Active**, effective 30 Jul 2026 to 29 Jul 2027, All Countries or Regions `[console]`, and that is
  the only agreement a free 1.0 needs `[console]` `[guidelines]`.
- **Export compliance.** `INFOPLIST_KEY_ITSAppUsesNonExemptEncryption = NO` is already set in both
  build configurations `[verified: Etiqo.xcodeproj/project.pbxproj lines 215, 248]`. The console
  audit flagged this as unknown; it is done. No questionnaire, no upload.
- **iPad screenshots.** Not needed. `TARGETED_DEVICE_FAMILY = 1`, iPhone only
  `[verified: project.pbxproj lines 231, 264]`. The console audit marked this unknown because no
  build was attached; `[specs]` was right.
- **"What's New"** does not exist on a first version and there is nothing to write `[console]`.

---

## 2. Only you can do this

Every item here needs Bradley Brunton personally signed in as Account Holder, and several will
demand a two-factor code on a trusted device `[process]`. Nothing here can be delegated to anyone,
including an agent.

| # | Action | What it needs | Blocks submission? |
|---|---|---|---|
| 1 | Hold the 2FA trusted device | Sign-in, agreements, and DSA email/phone validation each prompt separately `[process]` | Yes, everything |
| 2 | Confirm Developer Program membership is not near expiry | Account Holder only, annual, payment gated. A lapse pulls the app from sale `[process]` | Yes if lapsed |
| 3 | Declare EU DSA trader status | See the three routes below | Yes, for EU distribution. The **declaration itself is required even if you exclude the EU** `[guidelines]` |
| 4 | Choose and set the price (Free) | Nothing beyond the click. A price must be set explicitly `[console]` | Yes |
| 5 | Choose territories | See section 8 | Yes |
| 6 | Press Add for Review, then Submit | Irreversible-ish, and the distribution method locks on approval `[console]` | Yes |
| 7 | Press Release This Version | Only if you pick manual release, which is the recommendation `[process]` | No, post-approval |
| 8 | Sign the Paid Apps Agreement | Account Holder only, no delegation possible `[process]` | **No**, not for a free 1.0 |
| 9 | Submit tax forms (U.S. questionnaire / W-8BEN needing SIN or ITIN, and Canadian GST/HST Form 506) | Personal tax data, entered by him only `[process]` | **No**, not for a free 1.0 |
| 10 | Add and approve a bank account | Blocked until 8 and 9 are done; processed within 24 h of approval `[process]` | **No**, not for a free 1.0 |
| 11 | Any legal entity name or address change | Not self-serve. Apple Developer Support only, "up to two weeks to appear" `[process]` | Only if the seller name is wrong, see section 8 |

Items 8, 9 and 10 are strictly sequential and each waits on the previous `[process]`. They cost
nothing to start now, in parallel with a free 1.0 review, and they are the whole money chain if
Etiqo is ever monetised.

### The DSA declaration: three routes, and the recorded answer is stale

`Research/SUBMISSION.md` says the DSA "wants a full street address rather than a city, which is the
actual reason to exclude the EU while you are working from a home address". **That is not how Apple
implements it** `[guidelines]`. The corrected picture:

| Route | What it costs | Address published? |
|---|---|---|
| **A. Declare "not a trader", stay in the EU** | Zero. Apple's own guidance: "if you're a hobbyist and you developed your app with no intention of commercializing it, you may not be considered a trader" `[guidelines]`. Etiqo today is free, no IAP, no ads, no revenue. EU consumers are told consumer-protection rights do not apply to contracts with you | **No address at all** |
| **B. Declare trader, stay in the EU** | Email 2FA validation, phone 2FA validation, document upload proving name and address, certification of EU-law compliance, Apple-side verification `[process]`. **Apple explicitly accepts a P.O. Box for individuals**, with a rental receipt or bill as the supporting document `[guidelines]`. A Canada Post box in Trail is roughly CAD 100 to 200 per year `[UNVERIFIED, price not checked]` | Yes, on the product page in all 27 EU territories, but it can be the P.O. Box |
| **C. Exclude the 27 EU territories** | 27 of 175 storefronts, including Germany, France, Italy, Spain and the Netherlands. Reversible later as a metadata change. **Does not avoid the declaration** `[guidelines]` | Depends on which of A or B you still declare |

Route A is free, is defensible on today's facts, and **stops being true the moment Etiqo is
monetised** `[guidelines]`. It is a declaration about the account, not about one app.

Note on the EU list: the UK, Switzerland, Norway, Iceland and Liechtenstein are **not** EU. Do not
let the availability picker's regional grouping cut them too `[guidelines]`.

Where the researchers disagreed: `[process]` called DSA "the single longest lead time item" and a
hard block. `[guidelines]` found that a non-trader declaration needs no verification at all. **My
reading: `[guidelines]` is more specific and is right.** The declaration is unavoidable, but only
Route B carries Apple-side verification latency. Route A is a dropdown.

---

## 3. Assets to produce

| Done | Asset | Exact size | Count | Notes | Source |
|---|---|---|---|---|---|
| [ ] | App icon | 1024 × 1024 px | 1 | Ships **in the build**, not uploaded to ASC. Goes in the iOS 1,024 pt well of `AppIcon`. **Fully opaque, no alpha channel, 90° corners** (the system masks them). Alpha here is a hard upload failure: `ERROR ITMS-90717` | `[specs]` |
| [ ] | iPhone screenshots, primary set | **See the size warning below** | 1 minimum, 10 maximum. Target **5 to 8** | PNG or JPEG only. **No alpha channel, no transparency.** Only the first 3 show on the install sheet `[console]`. Must show the app **in use**, not title art or a splash screen (guideline 2.3.3) | `[specs]` `[console]` |
| [ ] | iPad screenshots | n/a | **0** | Not needed. `TARGETED_DEVICE_FAMILY = 1` | `[verified]` |
| [ ] | Other iPhone sizes (6.3", 6.1", 5.5", 4.7", 4", 3.5") | n/a | **0** | Apple scales down automatically from the largest size you supply | `[specs]` |
| [ ] | Apple Watch / iMessage assets | n/a | **0** | Not applicable | `[console]` |
| [ ] | App preview video | n/a | **0** | Optional, and the recommendation is to skip it for 1.0. If you ever do one: 15 to 30 s, max 3 per size, max 500 MB, 30 fps max, stereo audio required, **886 × 1920 for 6.9" portrait, which is not the screenshot size** | `[specs]` |
| [ ] | Mac App Store assets | n/a | **0** | Mac availability is an iPhone-app-on-Mac listing; it reuses the iPhone assets | `[console]` |

### The one screenshot number you must confirm on screen before exporting

The three researchers gave three different answers and none of them saw the same thing.

- `[specs]` (Apple documentation): the mandatory iPhone size is **6.9" at 1320 × 2868 portrait**, or
  6.5" at 1284 × 2778 instead. Supply 6.9" and everything below inherits.
- `[process]`: "6.9" (**1290×2796 or 1260×2736** portrait); 6.5" (1284×2778) is accepted only if you
  provide no 6.9"".
- `[console]` (what App Store Connect actually displays): the 6.9" row was **collapsed and its
  accepted sizes were not readable**. The only size ASC showed on screen was **6.5": 1242 × 2688,
  2688 × 1242, 1284 × 2778 or 2778 × 1284**, and the version page surfaces the 6.5" slot directly.

**My reading:** Apple's 6.9" row accepts more than one pixel size, which is why `[specs]` and
`[process]` both look authoritative and disagree. 1320 × 2868 is the native resolution of the largest
current iPhone and is the safest single choice, and 1284 × 2778 is confirmed on screen for 6.5".

**Task before exporting anything:** open
`https://appstoreconnect.apple.com/apps/6797440322/distribution/ios/version/inflight/media-manager/iphone`,
expand the **6.9" Display** row, and read the accepted sizes off the page. Export to whatever it
says. Treat the numbers above as **[UNVERIFIED]** until you have done that. If you want to spend
zero time on it, export at **1284 × 2778** and fill the 6.5" slot, which is confirmed on screen
`[console]` and is a size Apple accepts `[specs]`.

### Screenshot content rules that will actually get you rejected

- **Guideline 2.3.3**: "Screenshots should show the app in use, and not merely the title art, login
  page, or splash screen." A branding hero as screenshot 1 is a common metadata rejection and costs a
  full review cycle `[specs]`.
- **Guideline 2.3.8**: metadata must be **4+ appropriate even though the app is rated 13+**
  `[guidelines]`. So do not screenshot a country card whose visible text is about drug penalties,
  executions or LGBTQ+ criminalisation. Use greetings, dining, the passport, the alphabet views.
- Flatten before export. Most design tools write an alpha channel into PNG by default and the upload
  is rejected `[specs]`.
- **[UNVERIFIED]:** Apple's current screenshot page states **no** colour space, **no** bit depth and
  **no** maximum file size `[specs]`. 8-bit sRGB flattened is a safe convention, not a documented
  rule. Do not repeat "P3 is required" or "sRGB is required" as if it were an Apple rule.

---

## 4. Every text field

Character limits marked `[console]` were read off the field on screen; those are the ones the form
will actually enforce.

### Version page, 1.0 (English (Canada), the only localization)

| Field | Limit | Required | Value |
|---|---|---|---|
| Promotional Text | 170 `[console]` | No | **UNDECIDED.** Optional, and the only field editable without a new version. Leave empty for 1.0 if you like |
| Description | 4,000 `[console]` | **Yes** | **UNDECIDED, NOT WRITTEN.** Must not promise legal or safety advice. Do not list ODbL/MIT attribution here, it belongs in-app `[guidelines]` |
| Keywords | 100 `[console]`, described as 100 **bytes** by Apple `[specs]` | **Yes** | **UNDECIDED, NOT WRITTEN.** Comma separated, **no spaces after commas**. Do not repeat "Etiqo" or the developer name, both are already indexed, and stuffing is a 2.3.7 violation |
| Support URL | none shown `[console]` | **Yes** | **UNDECIDED, BLOCKED ON HOSTING.** Must include the protocol |
| Marketing URL | none shown `[console]` | No | Leave empty |
| Version | n/a | **Yes** | `1.0` (already set) `[console]` |
| Copyright | 200 `[console]` | **Yes** | **UNDECIDED.** Proposed: `2026 Bradley Brunton`. Apple adds the © symbol automatically `[specs]`. See the name mismatch in section 8 |
| What's New | n/a | n/a | **Does not exist on a first version** `[console]` |

### App Review Information

| Field | Limit | Required | Value |
|---|---|---|---|
| Sign-in required | checkbox | n/a | **UNTICK IT.** Currently ticked with blank credentials `[console]` |
| User name / Password | n/a | n/a | Leave empty once the box is unticked |
| Contact first name | none shown | **Yes** | `Bradley` (or `Brad`) **UNDECIDED, trivial** |
| Contact last name | none shown | **Yes** | `Brunton` |
| Contact phone | none shown | **Yes** | **UNDECIDED, not recorded anywhere in the research** |
| Contact email | none shown | **Yes** | `sakaclothing.customerservice@gmail.com` per `SUBMISSION.md` `[verified: it is the address in privacy-policy.md and terms-of-use.md]`. See section 8, this address is odd for this app |
| Notes | 4,000 `[console]` | No | **UNDECIDED, but write it.** One paragraph: what the app is, that it works fully offline with no accounts, where the data comes from and under what licence. This is your one chance to pre-empt a 4.2 or 5.2 question `[process]` |
| Attachment | n/a | No | None |

### App Information (applies to all versions)

| Field | Limit | Required | Value |
|---|---|---|---|
| Name | **25** `[console]`, Apple documents 30 `[specs]` | **Yes** | `Etiqo` (already set) `[console]`. Disagreement is moot at 5 characters; **trust the console's 25** |
| Subtitle | 30 `[console]` | No, but always fill it | **UNDECIDED, NOT WRITTEN.** Must not imply a child audience: "For Kids" and "For Children" are reserved by 2.3.8 `[guidelines]` |
| Bundle ID | n/a | set | `com.etiqo.app` |
| SKU | n/a | set | `etiqo-ios-1` |
| Primary Language | n/a | set | English (Canada) |
| Primary Category | n/a | **Yes** | **UNDECIDED.** Options seen on screen include Reference, Travel, Education, Lifestyle `[console]`. Section 8 |
| Secondary Category | n/a | No | **UNDECIDED**, optional |
| License Agreement | n/a | set | Apple's Standard License Agreement, correct, nothing to do `[console]` |

### App Privacy

| Field | Required | Value |
|---|---|---|
| Privacy Policy URL | **Yes, for every app regardless of data practices** `[guidelines]` | **UNDECIDED, BLOCKED ON HOSTING** |
| User Privacy Choices URL | No, marked Optional on screen `[console]` | Leave empty |

### Hosting: the task that unblocks both URLs

The cheapest honest route `[guidelines]`:

1. Create a **second, public, content-only** GitHub repo, e.g. `BradB808/etiqo-legal`, containing
   `privacy.html`, `terms.html`, `acknowledgements.html` converted from the markdown already shipping
   in `Etiqo/Resources/`, plus an `index.html` linking all three and giving the support email.
   Enable Pages on `main`. Result: `https://bradb808.github.io/etiqo-legal/privacy.html`. Cost zero,
   under an hour. The source stays private; only text already inside every user's binary goes public.
2. Alternative: Cloudflare Pages or Netlify Drop. Same result, no version history tying the hosted
   copy to a commit.
3. Eventually: a domain you own. Not required for submission.

Do **not** use `raw.githubusercontent.com` (served as text/plain, branch-tied), Gists, or Notion and
Google Docs public links, which show account interstitials that reviewers hit and reject
`[guidelines]`.

**Task:** add "push the hosted legal copy" to the release checklist, and keep the "Last updated"
date identical in the hosted and in-app copies. The in-app copy is frozen at build time and the
hosted one is not. Two different dates on the same policy is a free reason to reject `[guidelines]`.
Current in-app date is **1 August 2026** `[verified: privacy-policy.md line 3]`.

---

## 5. The questionnaires

### 5.1 Age rating: target 13+, and **`SUBMISSION.md` is now stale**

It is a **seven-step wizard**, and it changed since `SUBMISSION.md` was written `[guidelines]`.
Eleven questions in the live questionnaire are not in `SUBMISSION.md` at all, and **"Made for Kids /
Kids Category" is no longer part of this questionnaire** (the Kids Category is chosen in the Category
field, and is only offered at 4+ or 9+, so at 13+ it will never be presented) `[guidelines]`.

**Step 1 of 7, Features. All Yes/No, all NO for Etiqo, none of them raise the rating** `[guidelines]`:

| Question | Answer | One-line reason |
|---|---|---|
| Parental Controls | No | The app has none |
| Age Assurance | No | No age check anywhere |
| Unrestricted Web Access | No | No web view, no browsing |
| User-Generated Content | No | No accounts, no posting, no server |
| Social Media | No | No feed, no sharing |
| Social Media Disabled for Users Under 13 | No | No social media to disable |
| Messaging and Chat | No | No user-to-user anything |
| Advertising | No | No ads, no ad SDK |

**Steps 2 to 7, content descriptors:**

| Descriptor | `SUBMISSION.md` recorded | **Answer to give** | Rating floor it forces | One-line reason |
|---|---|---|---|---|
| Profanity or Crude Humor | None | **None** | none | Nothing in the content |
| Horror/Fear Themes | None | **None** | none | Nothing in the content |
| **Alcohol, Tobacco, or Drug Use or References** | Infrequent | **Infrequent** | **13+** | Cautionary and legal references only, never depiction or encouragement. See the warning below |
| **Health or Wellness Topics** (new, Present/Not Present) | not listed | **Present** | 9+, free | Tap water, heat, altitude, medication rules. Honest and costs nothing |
| **Medical or Treatment Information** | None | **Infrequent** | 13+, free | 41 of 200 files (21%) carry prescription/medication/vaccination language `[guidelines]`. **Never answer Frequent**: that is 16+ **and** it triggers Apple's Regulated Medical Device declaration `[guidelines]` |
| **Mature or Suggestive Themes** | None | **Infrequent** | 9+, free | 185 of 200 files (93%) carry LGBTQ+ legal-status language, 194 of 200 (97%) carry illegality/arrest/jail/deport language, 19 of 200 discuss the death penalty `[guidelines]`. **Never answer Frequent**: 16+ |
| Sexual Content or Nudity | None | **None** | none | Nothing in the content |
| Graphic Sexual Content and Nudity | None | **None** | none | Nothing in the content |
| Cartoon or Fantasy Violence | None | **None** | none | Nothing in the content |
| Realistic Violence | None | **None** | none | Nothing in the content |
| Prolonged Graphic or Sadistic Realistic Violence | None | **None** | none | Nothing in the content |
| **Guns or Other Weapons** (new) | not listed | **None** | none | 53 of 200 files hit weapon terms but the contexts are cutlery and airport warnings `[guidelines]`. Infrequent (9+) is free if you want belt and braces |
| **Contests** | None | **Infrequent** | 4+, and Frequent is only 13+, so free either way | Apple's own definition names "trivia quizzes" and "achievement of personal goals". Etiqo has 2,270 quiz questions, 38 badges, 10 ranks, streaks `[guidelines]` |
| **Simulated Gambling** (new) | not listed | **None** | none | No wagering mechanic of any kind |
| Gambling (now Present/Not Present) | None | **Not Present** | none | Gambling terms appear in 9 of 200 files, all descriptive `[guidelines]`. The descriptor is about what the app **does** |
| **Loot Boxes** (new) | not listed | **Not Present** | none | No randomised rewards |

**Net calculated rating: still 13+** `[guidelines]`. Every correction above sits below the 13+ that
the alcohol answer already forces, so all four corrections are **free**.

**Three answers in `SUBMISSION.md` are now explicitly wrong and must be changed:** Mature or
Suggestive Themes (None → **Infrequent**), Contests (None → **Infrequent**), Medical or Treatment
Information (None → **Infrequent**). Each "None" is an easy guideline 2.3.6 challenge and each
correction costs nothing.

**Where the researchers disagreed on Mature or Suggestive Themes:** `Research/LEGAL.md` concluded
**Frequent**, `SUBMISSION.md` recorded **None**, `[guidelines]` recommends **Infrequent**. **My
reading: Infrequent.** It is materially more honest than None, it costs nothing because 9+ is below
13+, and it leaves you arguing Frequent-versus-Infrequent if challenged rather than
None-versus-anything.

**The alcohol answer is the one real risk, and it got harder, not easier.**
`SUBMISSION.md` records "100% of country files, median 8 sentences each, roughly 1,600" measured over
a partial set. `[guidelines]` re-measured across all 200 shipped files: **197 of 200 (98.5%),
1,788 raw occurrences**. Use the second figure. The descriptor has **no 16+ rung**: Infrequent is
13+, Frequent is **18+**, nothing in between `[guidelines]`. 98.5% coverage is the hardest single
fact in this submission to characterise as "Infrequent". `SUBMISSION.md`'s position is the right one
and it still stands: the descriptor targets use and depiction, Etiqo never depicts or encourages, and
every reference is cautionary and legal. Its procedural advice is also right and worth following:
**do not argue twice**, and consider asking App Review through Contact Us **before** submitting
rather than eating a rejection on the record.

Also worth keeping true: `terms-of-use.md` sets **no minimum user age** `[guidelines]`. If it ever
does, Apple requires you to use "Override to Higher Age Rating" to match.

### 5.2 App Privacy: one answer

**Answer: "No, we do not collect data from this app."** That single answer ends the questionnaire,
none of the data-type screens appear, and the product page reads "Data Not Collected" `[console]`.

Reason in one line: Etiqo makes no network calls at all, has no server, account, identifier, SDK,
analytics or crash reporter, and Apple defines "collect" as transmitting data off the device.
`Etiqo/PrivacyInfo.xcprivacy` ships declaring no tracking and no collected data.

Then press **Publish**. It is a separate step and an unpublished label blocks submission `[process]`.

The Privacy Policy URL is still mandatory even with nothing collected `[console]` `[guidelines]`.

### 5.3 Export compliance: already done, nothing to do

`INFOPLIST_KEY_ITSAppUsesNonExemptEncryption = NO` is set in both build configurations
`[verified: project.pbxproj lines 215 and 248]`. That answer is correct for an app with only local
content and `AVSpeechSynthesizer`, and it retires the questionnaire permanently for every future
submission `[specs]`. No CCATS, no French declaration, no upload.

If the questionnaire ever does appear: Yes the app uses encryption (only because iOS does), then Yes
it meets the exemption, specifically "use of encryption is limited to encryption within Apple's
operating system" `[specs]`.

One residual obligation Apple pushes onto you rather than absorbing: apps using exempt encryption
"might alternatively be required to submit a year-end self-classification report to the U.S.
government" `[specs]`. **[UNVERIFIED]** whether this applies to Etiqo in practice; nobody has checked.

### 5.4 Content Rights: Yes

**Answer: "Yes, it contains, shows, or accesses third-party content, and I have the necessary
rights."** `[guidelines]`

Reason in one line: Etiqo bundles 201 flag PDFs under MIT and 14 metadata fields per country from
`mledoze/countries` under ODbL-1.0, and provenance is provable by anyone who unzips the IPA.

`Etiqo/Resources/acknowledgements.md` already discharges both licences: the ODbL 4.3 attribution
notice, the 4.2(b) licence URI, the 4.6 upstream pointer, the Collective Database boundary sentence
that keeps share-alike off the 5,520 editorial rules, and the MIT notice reproduced verbatim
`[guidelines]`. Settings > Legal > Acknowledgements is an accepted placement. **No UI change needed.**

Do **not** put the attribution in the App Store description `[guidelines]`.

---

## 6. Guideline risks for this app specifically

### The three most likely rejections, in probability order

**1. Guideline 5.1.1(i) and the empty metadata block.** Certain, not a judgement call. Fixed by
section 1. Compounded by the default-ticked "Sign-in required" box, which is Metadata Rejected on its
own `[console]` `[guidelines]`.

**2. Guidelines 1.1.1 and 1.1.6, the content itself.** This is the real one.

1.1.1 bans "defamatory, discriminatory, or mean-spirited content, including references or commentary
about religion, race, sexual orientation, gender, national/ethnic origin, or other targeted groups"
`[guidelines]`. Read the enumerated list: that **is** Etiqo's subject matter, 200 times over. The
guideline does not ban describing cultures. The operative words are defamatory, discriminatory,
mean-spirited, and "likely to humiliate, intimidate, or harm". Description is fine; characterisation
of a people is not.

1.1.6 covers false information and says in terms that **"Stating that the app is 'for entertainment
purposes' won't overcome this guideline"** `[guidelines]`. **This is the most important limitation on
the current mitigation strategy and it is not addressed in `SUBMISSION.md` or `LEGAL.md`.** The two
onboarding disclaimers protect against liability for reliance. They do **nothing** against rejection
for a factually wrong legal claim. A reviewer who is a national of the country they are reviewing
will spot a wrong penalty figure immediately.

**Mitigation already in place:**
- The onboarding acknowledgement step, with primary button "I understand, let's go", and Skip landing
  **on** the acknowledgement rather than past it. `[guidelines]` judged this materially stronger than
  the usual "accept by using" fallback and sufficient for 1.1 and for civil liability.
- The framing "These are patterns, not people", repeated in `acknowledgements.md`.
- The invitation to correct, in `acknowledgements.md`.

**Mitigation still needed. These are tasks, and this is the days-not-hours item:**
- [ ] **Voice pass across all 200 country files.** Grep for `\b(they|people) (are|will|won't|tend to
      be)\b` and rewrite every hit as an expectation, not a claim about a people. "Expect X", "It is
      usual to X", "Hosts often X" are safe. "They are X", "People here are X" are not `[guidelines]`.
- [ ] **Read every `tagline`, `funFacts` and `cultureProfile` field.** These are written to be punchy,
      and punchy is where mean-spirited hides `[guidelines]`.
- [ ] **Delete or verify every scripture quotation (1.1.5).** Grep for quotation marks near religious
      terms. There is no upside to quoting scripture in an etiquette app. Describing a practice is
      safe; explaining the theology behind it, badly, is not `[guidelines]`.
- [ ] **Numbers pass on legal claims (1.1.6).** Years, fines, times. "Penalties for drug possession
      are severe, check current guidance" survives a change in the law; "possession carries up to five
      years" does not. Numbers are what get checked `[guidelines]`.
- [ ] **Grep for "they rarely check" / "you can usually get away" / "nobody enforces" (5.0).** One
      line of that shape converts a warning app into an app that encourages reckless behaviour
      `[guidelines]`.
- [ ] **Personally read the ~15 to 20 highest-risk country files**: the ones most likely to draw a
      national reviewer and most likely to have severe penalties `[guidelines]`.
- [ ] **Add the recurring inline note** that `LEGAL.md` §10 called its highest-value mitigation and
      that was never built: "Laws change and vary locally. Check official guidance before you travel",
      in the country detail and brief views. That language currently appears **exactly once in the
      whole app**, at `Etiqo/Features/Onboarding/OnboardingView.swift:308`, seen on day one and never
      again at the moment of reliance `[guidelines]`. One small view used in two places.

**3. Guideline 2.3.6, the age rating.** Covered in section 5.1. The alcohol answer at 98.5% coverage
is the most challengeable answer in the submission, and a push-back here costs the app its audience
(18+) rather than a week.

### Other guidelines worth knowing about

- **4.2 Minimum Functionality.** "If your app is not particularly useful, unique, or 'app-like', it
  doesn't belong on the App Store" `[specs]`. A reference app of 200 countries of generated text is
  exactly the shape that draws 4.2 scrutiny `[process]`. Mitigation: the quiz, badges, ranks, streaks,
  search and offline operation are real interactivity. **Task:** say so explicitly in the App Review
  Notes.
- **2.1 App Completeness.** "Placeholder text, empty websites, and other temporary content should be
  scrubbed" `[process]`. **Task:** walk every screen on a real device before submitting. No "coming
  soon", no lorem ipsum in any of 200 records, no dead links.
- **1.2 User-generated content.** Not triggered: no accounts, posting, comments, sharing or server
  `[guidelines]`. Note where the line is: a "suggest a correction" feature that posts to a server, or
  any route for one user's text to reach another, converts Etiqo into a 1.2 app overnight and brings
  filtering, reporting, blocking and published contact information with it. An email link is not UGC.
- **1.4.3 and 5.0.** Not triggered. Etiqo warns rather than encourages `[guidelines]`.
- **5.1.1 in-app link.** Already satisfied via `LegalDocumentView`, Settings > Legal `[guidelines]`.
  Worth re-checking on device, because fixing it needs a **new build**, not a metadata change
  `[specs]`.
- **COPPA.** Does not apply, on two independent grounds: the content is adult travel material, and
  there is no collection to regulate `[guidelines]`. The privacy policy's Children section already
  states this. **The exposure to guard is not the rating, it is adding an SDK.**
- **Kids Category.** Staying out is correct and is not even a decision: ASC only offers it at 4+ or
  9+ `[guidelines]`. And opting in is a one-way door under 1.3, since the obligations persist "even
  if you decide to deselect the category".
- **Local law in the storefronts you ship to.** Guideline 5.0 puts compliance with local law on you
  in every territory you distribute in. Etiqo will be on sale in storefronts belonging to countries
  whose laws it describes, some of which regulate content about religion, sexuality and criticism of
  the state `[guidelines]`. Apple removes on local-authority request rather than proactively, so this
  is unlikely to surface at review, but it is the reason to keep the register descriptive and never
  editorial.

---

## 7. The sequence, from here to live

Timings marked `[community]` are practitioner experience, not Apple policy `[process]`.

### Phase A: start today, only the Account Holder can do these

| Step | Rough time |
|---|---|
| A1. Check Developer Program membership expiry, renew if within 60 days | 10 min |
| A2. Decide Route A / B / C on the DSA and complete the declaration | Route A: minutes. Route B: hours of your time plus Apple-side verification of **unknown duration [UNVERIFIED]** |
| A3. Confirm Free Apps Agreement still shows Active on the Business tab | 2 min |
| A4. Optional, not on the critical path: Paid Apps Agreement, then tax forms, then bank account | Days, strictly sequential. Start now only if monetisation is coming |

### Phase B: outside App Store Connect

| Step | Rough time |
|---|---|
| B1. Create the public legal/support site, four HTML pages, enable Pages | 1 evening |
| B2. Verify both URLs load anonymously in a private browser window, no login, no interstitial, no 404 | 10 min |

### Phase C: the content pass (the long pole you control)

| Step | Rough time |
|---|---|
| C1. Voice pass, tagline/funFacts read, scripture check, numbers pass, greps, 15 to 20 country files read personally | **Days, not hours. Nobody has started this** `[guidelines]` |
| C2. Build the recurring "laws change and vary locally" inline note | 1 to 2 hours |
| C3. 2.1 completeness walk on a real device | 1 to 2 hours |

### Phase D: the binary

| Step | Rough time |
|---|---|
| D1. Bump `CURRENT_PROJECT_VERSION` to 4, upload **1.0 (4)** | 30 min |
| D2. Build processing, Processing → Ready to Submit | 5 to 60 min `[process]`, `[community]` typically 5 to 30 min |
| D3. Optional but recommended: run 1.0 (4) through **external** TestFlight first. Builds 1 to 3 went to the **internal** group only, which involves **no Apple review whatsoever**. No human at Apple has ever looked at this app `[process]` | 1 to 2 days, and the beta copy you write becomes 80% of the description |

### Phase E: the product page

| Step | Rough time |
|---|---|
| E1. Confirm the 6.9" accepted sizes on screen, then capture and export 5 to 8 screenshots | Half a day |
| E2. Write description, keywords, subtitle, copyright, review notes | Half a day |
| E3. App Information: category, Content Rights = Yes | 15 min |
| E4. Age rating wizard, seven steps | 20 min |
| E5. App Privacy questionnaire, then **Publish** | 10 min |
| E6. Pricing = Free, Availability = your territory decision | 15 min |
| E7. Untick "Sign-in required", fill review contact, set release to **Manual** | 10 min |
| E8. Untick Vision Pro; decide on Mac | 5 min |

### Phase F: submit and release

| Step | Rough time |
|---|---|
| F1. Attach build 1.0 (4), Save, **Add for Review**, Submit | 15 min |
| F2. Waiting for Review → In Review | Apple's public figure is "90% of submissions are reviewed in less than 24 hours"; `[community]` **24 to 72 h for a brand-new app from an account that has never shipped** `[process]` |
| F3. In Review → decision | `[community]` usually under an hour for a simple content app `[process]` |
| F4. Approved → Pending Developer Release. Final pass: product page renders, both URLs live, screenshots correct | 30 min, at a time of your choosing |
| F5. Release This Version → live | Apple: "may take up to 24 hours to appear". `[community]` the direct product-page URL usually works in 15 to 60 min `[process]` |
| F6. Appears in App Store **search** | `[community]` a further 24 to 72 h, ranking settles over a week or two. **Announce with the product-page URL, not search** `[process]` |

### If it is rejected

- **Metadata Rejected** needs **no new build**. Fix the text, screenshot or rating and reply
  `[process]`.
- **Rejected** on the binary: fix and upload **1.0 (5)**. Do **not** bump to 1.1. The version-string
  rule keys off the last **approved** version, and a rejected version was never approved `[process]`.
- **Reply without resubmitting** when you think the reviewer misread the app; you stay in the same
  thread, `[community]` answered in 24 to 48 h. **Fix and resubmit** when they are right; `[community]`
  often turned around faster than the original `[process]`.
- **Do not argue in the resubmission notes.** State what you changed and where to see it `[process]`.
- **Do not request an expedited review** for a first launch you simply started late. Apple grants
  them for a critical bug in a live version or an event you are associated with; `[community]` the
  informal budget is one or two a year and burning one is a known way to have the next one declined
  `[process]`.
- Appeal only when you are certain you are right and complying is impossible. `[community]` appeals
  take days to a couple of weeks, longer than a resubmission `[process]`.

### Numbering, for reference

`MARKETING_VERSION = 1.0`, `CURRENT_PROJECT_VERSION = 3` `[verified: project.pbxproj]`. Builds 1, 2
and 3 are consumed, so the next upload must be **1.0 (4)** or higher `[process]`. Reusing a build
number inside the same version gives ITMS-4238 Redundant Binary Upload `[process]`.

---

## 8. Open questions you have to decide

These need a decision, not more research.

1. **Territories, and the EU.** Route A (declare non-trader, keep all 175 storefronts, publish no
   address), Route B (declare trader, publish a **P.O. Box** rather than the Trail street address,
   keep all storefronts, accept email and phone 2FA validation plus a document upload), or Route C
   (exclude the 27 EU storefronts, keep 148, and **still make a declaration anyway**). The thing you
   wanted to avoid, publishing a home address, is avoidable **without** giving up 27 storefronts. If
   you still want out of the EU knowing that, Route C is one dropdown and 27 unchecked boxes.
   `[guidelines]` `[console]`
2. **Primary Category.** Reference, Travel, Education or Lifestyle. Nobody has picked. This affects
   discovery more than anything else you will type. Secondary is optional and free.
3. **The support email.** Everything currently points at
   `sakaclothing.customerservice@gmail.com` `[verified: privacy-policy.md, terms-of-use.md]`. That is
   a clothing business address on an etiquette app's public product page and in its privacy policy.
   Not a rejection risk, but decide whether you want it there for the life of the app, because the
   address goes into the shipped documents and the hosted copies.
4. **The seller name.** The App Store Connect account entity is **BRADLEY DOUGLAS BRUNTON**
   `[console]`; `SUBMISSION.md` records **Brad Brunton**. If the all-caps legal name is not what you
   want shown as the seller, that is an Apple Developer Support ticket taking up to two weeks, not a
   self-serve change `[process]`. Discover that now, not launch week. Also decide the copyright
   string, which does not have to match.
5. **Apple Silicon Mac availability**, currently checked `[console]`. An iPhone-only app listed on the
   Mac App Store runs in the iOS-app-on-Mac compatibility mode. Decide whether you want it there in
   1.0 or want to turn it off and add it deliberately later.
6. **Free forever, or free for now?** It changes three things at once: the DSA trader answer stops
   being defensible, the Paid Apps Agreement plus tax forms plus bank account chain becomes the
   critical path, and the COPPA and privacy reasoning changes the moment any SDK lands
   `[guidelines]` `[process]`.
7. **External TestFlight before submitting, yes or no?** It costs 1 to 2 days and is the only way to
   get a human at Apple to look at the binary before the high-stakes submission. `[community]`
   clearing Beta App Review is weak evidence for App Review, but a Beta App Review rejection is a very
   strong early warning `[process]`.
8. **Does a lawyer read `privacy-policy.md` and `terms-of-use.md` first?** `SUBMISSION.md` lists this
   as a pre-submit checkbox and it is still unticked.
9. **How much of the content pass is enough?** All 200 files, or the greps plus the 15 to 20
   highest-risk countries? There is no right answer available from research; it is a risk appetite
   call, and it is the difference between a week and a day.

---

## Appendix: where `SUBMISSION.md` is now wrong

Do not silently follow the old sheet on these five points.

| `SUBMISSION.md` says | Corrected | Source |
|---|---|---|
| "GitHub Pages off this repository is free and sufficient" | The repo is **private**, so Pages needs a paid plan. Use a second public content-only repo, or Netlify/Cloudflare Pages | `[guidelines]` |
| Mature/Suggestive Themes = **None** | **Infrequent.** 185 of 200 files carry LGBTQ+ legal-status language. Free, 9+ is below the 13+ already forced | `[guidelines]` |
| Contests = **None** | **Infrequent.** Apple's definition names "trivia quizzes" and "achievement of personal goals". Free either way | `[guidelines]` |
| Medical/Treatment Information = **None** | **Infrequent.** 41 of 200 files carry medication guidance. Never Frequent, that is 16+ plus a medical-device declaration | `[guidelines]` |
| DSA "wants a full street address rather than a city, which is the actual reason to exclude the EU" | Apple **accepts a P.O. Box** for individuals, and a **non-trader declaration needs no address at all**. Excluding the EU does not avoid the declaration | `[guidelines]` `[process]` |
| "Made for Kids / Kids Category" listed as a questionnaire row | No longer part of the age questionnaire at all. The Kids Category lives in the Category field and is only offered at 4+ or 9+ | `[guidelines]` |
| Alcohol coverage "100% of country files, roughly 1,600" | Re-measured over all 200 shipped files: **197 of 200 (98.5%), 1,788 occurrences**. The conclusion (answer Infrequent) is unchanged | `[guidelines]` |

Still correct in `SUBMISSION.md`: the 13+ target, the alcohol position and the advice not to argue
twice, App Privacy = Data Not Collected, the COPPA reasoning, export compliance already declared, and
the instruction that screenshots and description must not promise legal or safety advice.
