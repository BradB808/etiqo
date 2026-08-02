# Cultra: App Store legal and compliance research

**This is research and drafting, not legal advice.** I am not a lawyer and this document does not create a solicitor/client or attorney/client relationship. It is a structured summary of official Apple guidance and published regulator sources, applied to Cultra's verified technical facts, so that you and a qualified lawyer have something concrete to work from. **Have a qualified lawyer in your jurisdiction review this document, the privacy policy, and the terms of use before you submit.** Several points below are genuinely unsettled, and I have flagged each one rather than papering over it.

Last updated: 2026-08-01

---

## 0. The verified facts this analysis rests on

I re-audited the codebase rather than taking the brief on trust. Everything below checks out, and a few extra details matter later.

- **Zero networking.** The only imports across the entire app are `SwiftUI`, `UIKit` and `Observation`. No `URLSession`, no `Network`, no `CFNetwork`.
- **Zero third-party code.** No `Package.resolved`, no `Podfile`, no `Cartfile`, no `Package.swift`, no linked frameworks, empty `PBXFrameworksBuildPhase`. This is as clean as it gets.
- **Storage.** Exactly one write path, in `Cultra/Core/Progress.swift:289`. It resolves `.applicationSupportDirectory` via `FileManager`, then reads with `Data(contentsOf:)` and writes with `Data.write(to:options:.atomic)` to `cultra-progress.json`.
- **No `UserDefaults`, no `@AppStorage`, no `@SceneStorage`, no Keychain, no Core Data, no SwiftData, no iCloud.** Verified by grep across all Swift sources.
- **No file-attribute reads.** No `attributesOfItem`, no `creationDate`/`modificationDate`, no `stat`/`fstat`/`getattrlist` family. This matters a lot in section 3.
- **Deployment target** iOS 18.0, bundle id `com.cultra.app`, version 1.0, `GENERATE_INFOPLIST_FILE = YES` (no checked-in Info.plist).
- **Already present:** `Cultra/Resources/privacy-policy.md`, `terms-of-use.md` and `acknowledgements.md`, rendered in-app by `Cultra/Features/Legal/LegalDocumentView.swift`, reachable from Settings > Legal. The first two are marked "Interim version". The acknowledgements file already carries a full MIT notice and an ODbL notice.
- **Settings already has** "Delete all my data" with a confirmation alert, calling `resetEverything()`.

Two consequences worth stating up front. First, Cultra is close to the easiest possible compliance case: almost every obligation below is triggered by collection or transmission, and Cultra does neither. Second, the two areas that actually carry risk have nothing to do with privacy: they are the **age rating** (section 5) and the **ODbL data licence** (section 12).

---

## 1. Privacy policy

### Is one mandatory even though Cultra collects nothing?

**Yes. Unambiguously, and twice over.**

App Review Guideline 5.1.1(i) is explicit, and the "if any" is doing deliberate work:

> All apps must include a link to their privacy policy in the App Store Connect metadata field **and within the app in an easily accessible manner**. The privacy policy must clearly and explicitly:
> - Identify what data, **if any**, the app/service collects, how it collects that data, and all uses of that data.
> - Confirm that any third party with whom an app shares user data ... will provide the same or equal protection of user data ...
> - Explain its data retention/deletion policies and describe how a user can revoke consent and/or request deletion of the user's data.

Source: https://developer.apple.com/app-store/review/guidelines/

Separately, the **Privacy Policy URL field in App Store Connect is a required field** for iOS apps. You cannot submit without filling it. It lives under App Information in the General section, and Apple requires the URL to be publicly accessible without a login.

Source: https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy

There is no zero-collection exemption. An app that collects nothing still has to say so, in a document, at a URL.

### So: hosted URL, in-app link, or both?

**Both.** Guideline 5.1.1(i) requires the App Store Connect metadata link *and* an easily accessible in-app link. This is one of the more commonly missed rejection causes.

Cultra is already half done here: `LegalDocumentView` renders the bundled markdown from Settings > Legal, which satisfies the in-app half. What is missing is the **public URL**. You need to host the same policy somewhere reachable without login. A GitHub Pages site or any static host is fine. It costs nothing and takes an hour.

One nuance specific to Cultra: because the policy ships inside the app bundle and the app has no network access, the in-app copy and the hosted copy can drift. Keep them in sync as part of your release checklist. The drafted policy says the in-app copy always matches the running app, which is true and is a genuine user benefit, but it does mean you must push the hosted copy at the same time.

### What it must contain

Mapped to the three guideline bullets:

1. **What data, if any, is collected, how, and all uses.** Cultra's answer is "none collected", plus an honest description of what is stored locally and why. The draft does this explicitly rather than hiding behind "we value your privacy".
2. **Third-party confirmation.** There are none. Say so rather than omitting the section, because a reviewer scanning for it should find an answer.
3. **Retention and deletion, and how to revoke consent / request deletion.** Cultra's answer is unusually strong: in-app immediate deletion plus app deletion. Point at the actual Settings path.

I would add, and the draft includes: the identity of the developer, a contact address, the device-backup nuance, a children's statement, a statutory-rights section, and a pointer to the content disclaimer. None of those are strictly required by 5.1.1(i), but the first two are effectively expected and the rest close obvious questions.

### Draft

See `Research/privacy-policy.md`. It is written to drop into `Cultra/Resources/privacy-policy.md`, replacing the interim version, and uses only the markdown constructs `LegalDocumentView`'s renderer supports (`#`, `##`, `###`, `-`, `1.`, `>`, `---`, bold, italic). Placeholders in `[BRACKETS]` need filling before it ships.

---

## 2. App Privacy "nutrition label" in App Store Connect

### The correct answer for Cultra

**"Data Not Collected", for every category.** This is correct, and Apple's own definition is decisive.

Apple defines collection narrowly and by reference to transmission:

> "Collect" refers to transmitting data off the device in a way that allows you and/or your third-party partners to access it for a period longer than what is necessary to service the transmitted request in real time.

And, directly on point:

> **Data that is processed only on device is not "collected" and does not need to be disclosed in your answers.**

Source: https://developer.apple.com/app-store/app-privacy-details/

Cultra transmits nothing. Its progress file never leaves the device. So the local progress data, including the home country and destination country selections, is **not collected** and the correct declaration is "Data Not Collected". The resulting App Store product page will show the "Data Not Collected" card.

### What commonly trips developers up

These are the traps, in rough order of how often they bite:

1. **Confusing "stored" with "collected".** Developers see that their app saves user data and dutifully declare it. Apple's definition is about transmission off-device, not storage. Over-declaring is not the safe choice: it produces a misleading product page and can imply obligations you do not have. For Cultra, over-declaring would be actively wrong.
2. **Forgetting third-party SDKs.** Apple: *"You need to identify all of the data you or your third-party partners collect."* An analytics or ads SDK collects on your behalf and you are responsible for declaring it. Cultra has zero SDKs, so this trap is closed by construction, and it is worth keeping it that way. **Adding any SDK later, even a crash reporter, likely changes this answer.**
3. **Misreading the "optional disclosure" carve-out.** Apple lists four criteria and states: *"Data types must meet all criteria in order to be considered optional for disclosure. If a data type collected by your app meets some, but not all, of the above criteria, it must be disclosed."* Developers routinely satisfy two or three and assume they are covered. Irrelevant for Cultra, since nothing is collected in the first place.
4. **Thinking "Data Not Collected" removes the privacy policy requirement.** It does not. See section 1. These are two independent obligations and the nutrition label does not substitute for the policy.
5. **Not revisiting it.** The declaration is per-app, not per-version, and persists across updates. Apple: *"You're responsible for keeping your responses accurate and up to date."* Put a re-check in your release checklist.
6. **Derived data.** Apple: *"If you derive anything from that data and send it off device, the resulting data should be considered separately."* Relevant only if Cultra ever gains networking.

### One thing to double check

Because Cultra declares "Data Not Collected", the App Tracking Transparency prompt must never appear and `NSUserTrackingUsageDescription` must not be present in the Info.plist. Cultra has no checked-in Info.plist and no `AdSupport`/`AppTrackingTransparency` imports, so this is already clean. Just do not let it regress.

---

## 3. Privacy manifest (`PrivacyInfo.xcprivacy`)

### Does Cultra need one?

**On the evidence, no. Cultra uses no required-reason API and collects no data, so there is nothing for a manifest to declare.** I want to be careful about how confidently I say that, so here is the reasoning and the residual uncertainty.

Apple's framing is that the manifest records what you collect and which required-reason APIs you use:

> For each type of data your app or third-party SDK collects and category of required reasons API it uses, the app or third-party SDK needs to record the reasons in its bundled privacy manifest file.

Source: https://developer.apple.com/documentation/bundleresources/privacy-manifest-files

Note that Apple's page says apps and SDKs *"can contain"* a privacy manifest, and the explicit "you need to include" sentence is written about **third-party SDKs** (the "SDKs that require a privacy manifest and signature" list, plus SDKs that use required-reason APIs, collect data, or contact tracking domains). Apple does not publish a sentence saying "every app must ship a manifest". The obligation is conditional on having something to declare. **Cultra has nothing to declare, so no manifest is required.**

The February 12, 2025 requirement is also specifically about third-party SDKs on Apple's list, and Cultra has no SDKs at all.

Source: https://developer.apple.com/documentation/bundleresources/adding-a-privacy-manifest-to-your-app-or-third-party-sdk

### The required-reason API check, category by category

This is the part worth doing precisely. Apple lists the exact C-level APIs in each category. Cultra calls **none** of them.

**File timestamp APIs.** `NSPrivacyAccessedAPICategoryFileTimestamp`. Apple's covered APIs are:
`getattrlist(_:_:_:_:_:)`, `getattrlistbulk(_:_:_:_:_:)`, `fgetattrlist(_:_:_:_:_:)`, `fstat(_:_:)`, `fstatat(_:_:_:_:)`, `lstat(_:_:)`, `getattrlistat(_:_:_:_:_:_:)`.
Approved reasons: `DDA9.1` (display file timestamps to the person using the device), `C617.1` (timestamps, size or other metadata of files inside the app container, app group container, or CloudKit container), `3B52.1` (files or directories the user specifically granted access to, e.g. via a document picker), `0A2A.1` (third-party SDK wrapper only).

**Does Cultra trigger this?** No. Cultra calls `FileManager.url(for:in:appropriateFor:create:)`, `Data(contentsOf:)` and `Data.write(to:options:.atomic)`. None of those are on Apple's list, and Cultra never reads a timestamp, size or attribute of anything. Foundation may use `stat` internally, but that happens inside the system framework, not in your binary, and Apple's static check looks at your app binary and bundled frameworks. Cultra links no static libraries, so there is nothing to pull those symbols in.

> Worth noting for completeness: **if you were declaring one, `C617.1` is the reason that would apply**, because the file sits inside the app container. But you are not accessing timestamps at all, so declaring it would be inaccurate.

**System boot time APIs.** `NSPrivacyAccessedAPICategorySystemBootTime`. Covered API: `mach_absolute_time()`. Approved reasons: `35F9.1` (measure elapsed time between in-app events or enable timers), `8FFB.1` (absolute timestamps for in-app events), `3D61.1` (user-submitted bug report). **Cultra does not trigger this.** No `mach_absolute_time` anywhere. Cultra's streak and review scheduling use a day index derived from calendar dates, not boot time.

**Disk space APIs.** `NSPrivacyAccessedAPICategoryDiskSpace`. Covered: `statfs(_:_:)`, `statvfs(_:_:)`, `fstatfs(_:_:)`, `fstatvfs(_:_:)`, `getattrlist(_:_:_:_:_:)`, `fgetattrlist(_:_:_:_:_:)`, `getattrlistat(_:_:_:_:_:_:)`. Approved reasons: `85F4.1` (display disk space to the user), `E174.1` (check sufficient space to write, or delete files when low, with observable behaviour change), `7D9E.1` (user-submitted bug report), `B728.1` (health research apps). **Cultra does not trigger this.** It never checks free space; the write simply fails silently via `try?` if it cannot complete.

**`UserDefaults`.** `NSPrivacyAccessedAPICategoryUserDefaults`. Approved reasons: `CA92.1` (read/write information accessible only to the app itself), `1C8F.1` (App Group members), `C56D.1` (third-party SDK wrapper), `AC6B.1` (MDM managed configuration keys). **Cultra does not trigger this.** There is no `UserDefaults` and no `@AppStorage` anywhere in the app. Settings such as haptics and sound are held in the same JSON progress file, not in defaults.

> This is the single most likely place for a future regression. The moment anyone adds a `@AppStorage("hapticsEnabled")` for convenience, Cultra needs a manifest declaring `NSPrivacyAccessedAPICategoryUserDefaults` with reason `CA92.1`. Worth a comment in the code or a line in your contributing notes.

**Active keyboard APIs.** `NSPrivacyAccessedAPICategoryActiveKeyboards`, reasons `3EC4.1` (custom keyboard apps) and `54BD.1` (customise UI based on active keyboards). Not applicable.

Source for all category names, covered APIs and reason codes: https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype

### Clear answer

**None of the required-reason API categories apply to Cultra, and no `PrivacyInfo.xcprivacy` is required.**

### Where I would hedge, and what to do about it

Apple's automated check (the `ITMS-91053: Missing API declaration` email) analyses the uploaded binary, and its behaviour on edge cases is not fully documented publicly. I am confident in the analysis above, but the cheap insurance is this: **if you receive an ITMS-91053 warning after upload, do not guess.** The email names the exact category. Add a manifest declaring only that category with the matching reason from the lists above.

If you would rather pre-empt it, adding a minimal manifest is harmless and arguably good hygiene, since it documents the "we collect nothing, we track nothing" position in machine-readable form:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>NSPrivacyTracking</key>
    <false/>
    <key>NSPrivacyTrackingDomains</key>
    <array/>
    <key>NSPrivacyCollectedDataTypes</key>
    <array/>
    <key>NSPrivacyAccessedAPITypes</key>
    <array/>
</dict>
</plist>
```

Place it at the root of the app bundle (`Cultra.app/PrivacyInfo.xcprivacy`). With the file-system-synchronized project structure Cultra uses (`objectVersion = 77`, `PBXFileSystemSynchronizedRootGroup`), dropping it in `Cultra/` should be enough for Xcode to pick it up as a resource. **Caution: Apple rejects submissions containing invalid manifests** (*"App Store Connect rejects app submissions that include invalid privacy manifest files"*), so if you add one, keep it to exactly the keys above. An empty-but-valid manifest is safe; a malformed one is a rejection.

My recommendation: **ship without one**, and add the minimal version only if Apple's checker complains.

---

## 4. Account deletion, Guideline 5.1.1(v)

### Does it apply?

**No.** The obligation is conditional, and Cultra fails the condition. Apple's wording:

> **(v) Account Sign-In:** If your app doesn't include significant account-based features, let people use it without a login. **If your app supports account creation, you must also offer account deletion within the app.**

Source: https://developer.apple.com/app-store/review/guidelines/

Cultra supports no account creation, so the account-deletion requirement is not triggered. Note that the first sentence actually points the other way and Cultra already complies with it: no login, no barrier.

For background, the in-app account deletion rule took effect on 30 June 2022 and has always been framed around apps that let users create an account. Apple's developer announcement: https://developer.apple.com/news/?id=mdkbobfo

### The right thing to offer instead

Cultra already offers it, which is the correct outcome. Settings > Your data > **"Delete all my data"**, with a confirmation alert and an immediate, irreversible local wipe via `resetEverything()`.

That is the appropriate analogue: the user-facing promise of account deletion is "make my data go away", and Cultra delivers that instantly and without a support ticket. Keep it, keep it easy to find, and describe it in the privacy policy (the draft does).

Three small suggestions, none of them requirements:

- The current confirmation copy is good and specific. Do not water it down.
- Consider making the Settings row wording match the privacy policy wording exactly, so a reviewer following the policy finds the button it names.
- Do not add an account later without reading 5.1.1(v) again. If Cultra ever gains sign-in, in-app deletion becomes mandatory and must delete the server-side record, not just the local one.

---

## 5. COPPA and age rating

This section splits into two very different answers. COPPA is a clean no. The age rating is **the biggest open commercial risk in this document** and needs a decision from you.

### 5a. COPPA: does it apply?

**No, on two independent grounds. Either one alone is sufficient.**

COPPA requires both an audience trigger and a collection trigger. Cultra fails both.

**The "directed to children" test.** 16 CFR 312.2 defines a site or service directed to children (under 13) and sets out the factors the FTC weighs:

> In determining whether a website or online service, or a portion thereof, is directed to children, the Commission will consider its subject matter, visual content, use of animated characters or child-oriented activities and incentives, music or other audio content, age of models, presence of child celebrities or celebrities who appeal to children, language or other characteristics of the website or online service, as well as whether advertising promoting or appearing on the website or online service is directed to children. The Commission will also consider competent and reliable empirical evidence regarding audience composition and evidence regarding the intended audience, including marketing or promotional materials or plans, representations to consumers or to third parties, reviews by users or third parties, and the age of users on similar websites or services.

Source: https://www.ecfr.gov/current/title-16/chapter-I/subchapter-C/part-312/section-312.2

Applied to Cultra: adult travel subject matter, no animated characters, no child-oriented activities or incentives, no child models or celebrities, adult-oriented marketing, and content covering drug penalties and criminal law. This is a general-audience adult product. It is not directed to children. Note also that a service does not become child-directed merely because some children use it.

**The collection test.** COPPA regulates the collection of personal information **online**. 16 CFR 312.2 defines collection as gathering personal information from a child by requesting/prompting/encouraging online submission, enabling a child to make it publicly available, or passive online tracking. Cultra does none of these. "Personal information" is itself defined as individually identifiable information *collected online*, and the word online is load-bearing. Data that never leaves the device was never collected online.

There is a further argument that a fully offline app is not an "online service" at all. Cultra is *distributed* over the internet via the App Store, but that is Apple's service and Apple's collection, not yours. COPPA attaches to the operator who collects.

**The 2025 amendments change nothing here.** The amended Rule was approved 16 January 2025, published 22 April 2025 (90 FR 16972), effective 23 June 2025, with a full compliance deadline of 22 April 2026. It expanded "personal information" to include biometric and government identifiers, added consent requirements for third-party targeted-advertising disclosures, mandated written retention and security programs, and formalised a "mixed audience" definition. Every one of those attaches downstream of collection. If you never collect, none of them bite.

Source: https://www.federalregister.gov/documents/2025/04/22/2025-05904/childrens-online-privacy-protection-rule
FTC guidance hub: https://www.ftc.gov/business-guidance/resources/complying-coppa-frequently-asked-questions

> **Flagged uncertainty:** I could not find an FTC FAQ that squarely addresses a fully offline, zero-network app. The conclusion is derived from the text of the definitions and the FTC's description of what counts as a covered online service, not from a verbatim FTC holding on this exact fact pattern. The conclusion is well supported but is an inference.

### 5b. Age rating: the real issue

**Apple replaced the age rating system in 2025.** The tiers are no longer 4+/9+/12+/17+. They are now **4+, 9+, 13+, 16+, 18+**. The 12+ and 17+ tiers were removed and existing apps were auto-migrated. Announced 24 July 2025.

Source: https://developer.apple.com/news/?id=ks775ehf

Existing apps had to answer the expanded questionnaire by **31 January 2026** or be blocked from submitting updates. For a new app this is moot: you will answer the current questionnaire at first submission. Separately, on 9 July 2026 Apple added **social media capability questions**, required for new apps and updates **from September 2026**. Cultra answers "no" to all of those.

Source: https://developer.apple.com/news/?id=tlur8uvi

Descriptors are answered as **NONE / INFREQUENT / FREQUENT**, and each answer sets a minimum rating.

Source for descriptor definitions and the minimum-rating mapping: https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/

#### How Cultra's content maps

**Alcohol, Tobacco, or Drug Use or References.** Apple's definition:

> References to or depictions of the consumption of alcohol, tobacco products, or other licit or illicit substances. May include: drunken behavior, cigarette smoking, or the taking of illegal drugs.

The definition opens with **"References to"**. A purely factual reference counts on the face of the text. There is no published educational carve-out. The mapping is:

- **INFREQUENT → 13+**
- **FREQUENT → 18+**

**There is no 16+ rung on this descriptor.** It jumps straight from 13+ to 18+. This is the single highest-stakes answer in your questionnaire.

**I measured Cultra's actual content rather than guessing.** Across the 72 country files currently in `Research/countries/`, filtering to substantive terms only (alcohol, drunk, beer, wine, liquor, spirits, drugs, narcotics, cannabis, opium, khat, tobacco, cigarettes, vaping) and excluding generic words like "drink" and "smoking":

- **72 of 72 country files (100%) contain substantive alcohol/tobacco/drug references.**
- **604 such sentences across 72 countries, median 8 per country.**
- Extrapolated across 200 countries, roughly 1,600 to 1,700 such sentences.

Examples from the data: *"Alcohol is legal, drugs are lethal"*, *"the legal code is unforgiving about drugs, public drunkenness, indecency"*, *"No public drinking after 10.30pm"*, *"Don't buy cannabis in Maastricht and drive it back over the border"*, *"nominate a driver before drinking"*.

**Honest assessment: this is hard to characterise as INFREQUENT.** It is present in every single country, multiple times per country, as a recurring structural element of the content. A reviewer applying Apple's plain wording could reasonably call it FREQUENT, which lands Cultra at **18+**.

**Mature or Suggestive Themes.** Apple's definition explicitly covers *"topics for older audiences due to the complex, intense, or sensitive nature, which may deal with real-world issues ... real-world crimes ... moral or ethical dilemmas, or war or political strife."* Cultra's LGBTQ+ legal-status content, criminal penalties and death-penalty references map here, **not** to Sexual Content or Nudity (which requires depictions of sexual behaviour, and a statement of legal status is not that). Measured: LGBTQ+ legal terms appear in **65 of 70 country files (93%)**, and illegality/fine/jail language in **100%**. INFREQUENT → 9+, **FREQUENT → 16+**. On this data, FREQUENT is the honest answer.

**Realistic Violence: NONE.** Apple's definition requires *"aggressive physical conflict or harm involving humans in lifelike situations"*. A textual statement about a legal penalty is not a depiction of conflict. This is a judgement call but the descriptor text supports NONE.

**Gambling and Contests: NONE.** These descriptors are about what the app *does* (betting, wagering, competitions), not what it *describes*. Cultra's quizzes are self-assessment against bundled content with no competition between users, no rankings against others, and no real or virtual currency. Describing a country's gambling laws does not trigger *Gambling*.

**Medical or Treatment Information: check your content.** If Cultra says anything about vaccinations, health precautions or emergency medical care abroad, this is live. INFREQUENT → 13+, FREQUENT → 16+. Worth a targeted grep before you answer.

**All Capabilities: NONE.** No unrestricted web access, no user-generated content, no social media, no messaging, no advertising.

#### Realistic outcome, and the decision you need to make

- If you answer alcohol/drugs **INFREQUENT** and mature themes **FREQUENT**: **16+**.
- If you answer alcohol/drugs **FREQUENT**: **18+**.

**My honest read is that the data supports FREQUENT and therefore 18+, and that INFREQUENT is defensible but is the more aggressive answer.** 18+ is a meaningful commercial hit: it excludes a real slice of the travel audience, affects discoverability, and interacts with parental controls.

Guideline 2.3.6 makes this a compliance matter, not just a metadata choice:

> Answer the age rating questions in App Store Connect honestly so that your app aligns properly with parental controls. If your app is mis-rated, customers might be surprised by what they get, or it could trigger an inquiry from government regulators.

**Options, in the order I would consider them:**

1. **Answer honestly and accept the outcome.** Lowest risk, and defensible whatever happens.
2. **Restructure the content so alcohol and drug law is bounded rather than pervasive.** If that material lived in one clearly labelled section per country that the user navigates to, rather than being woven through overview, taboos, checklists and quizzes, INFREQUENT becomes a much stronger answer. This is a product decision with a real compliance payoff and is worth considering before submission.
3. **Ask Apple.** You can raise it with App Review before submitting. Given the sum of money and time involved, a direct question is cheap.

**This is the item I would most want a lawyer and/or Apple to confirm.** I have given you the measured data so the decision is informed rather than intuitive, but the INFREQUENT/FREQUENT line is genuinely a judgement call and Apple has published no guidance on where it sits.

#### Kids Category: not a concern

**The Kids Category is an explicit opt-in, not a consequence of your rating.** The "Made for Kids" option is only offered if your calculated rating is 4+ or 9+. At 13+ or 16+ the option will not even be presented. Guideline 1.3 confirms the opt-in framing (*"If you want to participate in the Kids Category..."*).

Guideline 5.1.4 is slightly broader than the Kids Category: it also reaches apps that *"collect, transmit, or have the capability to share personal information ... from a minor"*. **Cultra collects and transmits nothing, so neither limb catches it.**

One thing to watch: **Guideline 2.3.8** reserves terms like "For Kids" and "For Children" for the Kids Category, and requires that *"metadata should be appropriate for all audiences, so make sure your app and in-app purchase icons, screenshots, and previews adhere to a 4+ age rating even if your app is rated higher."* So even at 16+, keep the screenshots and description clean, and keep child-implying language out of the listing.

**Also note the override rule:** if your EULA or terms state a minimum user age above Apple's calculated rating, Apple requires you to use "Override to Higher Age Rating" to match. The drafted terms deliberately do **not** set a minimum age, which avoids triggering this. If you add one, remember the override.

---

## 6. GDPR and UK GDPR

**Bottom line: on the better view you carry out no processing of personal data at all, so no controller obligations attach. The genuinely interesting question is not the GDPR, it is the ePrivacy Directive, which bites on "information" whether or not it is personal data. Even there the answer is "no consent banner", but the EU route to that answer has a real unresolved gap and the UK route does not.**

> **A sourcing warning worth passing on.** There is a plausible-sounding "quote" circulating in secondary summaries to the effect that EDPB Guidelines 07/2020 say providers of off-the-shelf software are not controllers. **That passage does not exist in that document.** It was checked against the actual PDF. Do not let it into any document your lawyer relies on. Everything below is from primary text.

### Is data stored only on the user's own device "processing" by you?

**"Processing" plainly covers storage.** Article 4(2) includes *"storage"* in its list. **Article 4(7)** defines the controller as whoever *"determines the purposes and means of the processing"*. Your instinct that writing the code might make you a controller is the right worry, and it deserves the steelman before the answer.

**The argument against you, stated fairly.** EDPB Guidelines 07/2020 para. 45 says *"It is not necessary that the controller actually has access to the data that is being processed"*, citing *Wirtschaftsakademie* (C-210/16). Para. 40 puts "which data shall be processed" and "for how long" in the **essential means** reserved to the controller, which is exactly what your schema decides. Para. 44 adds that an actor can be a controller even if it does not deliberately target personal data. And **Recital 18** closes the obvious escape route: *"this Regulation applies to controllers or processors which provide the means for processing personal data for such personal or household activities."*

**The argument for you, which is stronger.** Para. 45's no-access point is framed around **outsourcing**: someone who outsources a processing activity and thereby has determinative influence. **You outsource nothing.** There is no processor, no recipient, no server, no second party anywhere in the chain. EDPB 07/2020 simply does not address the pure on-device case.

**And one regulator has addressed it, squarely, in your favour.** CNIL's **Recommendation on mobile applications (Deliberation No. 2025-024, published 8 April 2025)** sets out two cumulative criteria for when a provider of the means escapes Recital 18: the processing is *"initiated at the discretion of the person, carried out under their control and solely on their behalf"*, **and** it is *"carried out in a compartmentalised environment ... the third party has provided the means of processing, but it can no longer act downstream on the data."* Where both hold, CNIL concludes: *"the actor merely provides software to the user's service. The GDPR is not applicable to the software provided."*

CNIL's own worked example is essentially Cultra:

> **Health mobile application**: this is the case where the application records and stores data only locally, without an external connection and for exclusively personal purposes, without the application offering functionalities to provide a remote service to its user.

In a parallel example CNIL says the app publisher and OS provider are *"mere third parties, in so far as they determine neither the purposes nor the means of the processing"*, and it describes this architecture approvingly as data protection by design.

**CNIL is a national authority, not the EDPB, and it binds nobody outside France.** But it is the most authoritative regulator statement in existence on this exact fact pattern, and it lands in your favour.

Source: https://www.cnil.fr/sites/cnil/files/2025-05/recommendation-mobiles-app.pdf

**Is the progress data even personal data?** I would **not** lead with this argument, because XP, streaks and country choices sitting on one identified person's phone plausibly do "relate to" that person under Article 4(1). It does not matter, because identifiability is **relative**. The CJEU confirmed this at the highest level in **EDPS v SRB, C-413/23 P (4 September 2025)**: data can be personal for one actor and not another, assessed by the means reasonably likely to be used **by that specific actor**. (The earlier authority is *Breyer*, C-582/14.) In your hands, the means reasonably likely to be used is the empty set.

**On the household exemption**, Article 2(2)(c) protects **the user**, not you, and Recital 18 expressly extends the Regulation to those who provide the means. So it is not the answer, and it is worth being precise about that rather than citing it loosely. The CNIL analysis above is the answer.

### Which obligations actually remain?

| Obligation | Triggered? |
|---|---|
| **Art. 13** transparency | **No.** The trigger is collection by a controller. Moot, but you are honouring it anyway via the privacy policy, which is the right call regardless. |
| **Art. 30** records | **No**, twice over. No processing; and Art. 30(5) exempts under-250-employee organisations unless the processing is risky, non-occasional, or special category. |
| **Art. 27** EU representative | **No**, since it depends on Art. 3(2) being engaged. Note this one is binary rather than a soft landing: if the controllership analysis were wrong, Art. 27(2)(a)'s "occasional processing" escape would not obviously save you, because continuous local storage is not occasional. |
| **Art. 37** DPO | **No.** Nowhere near the public-authority, large-scale-monitoring or special-category thresholds. |
| **Art. 35** DPIA, **Art. 33** breach notification, **Chapter V** transfers | All moot. No transfers because no transmission; no breach surface because no server. |

**Article 3 territorial scope is never reached**, because it presupposes processing by you as controller.

### The ePrivacy point, which is the one that actually deserves thought

You were right to flag this, and right that it is technology neutral. **ICO puts it flatly: PECR regulation 6 is about "information", not "personal data", so the rules apply whether or not personal data is involved.** That means the "it is not personal data" argument is irrelevant here.

**Article 5(3) of Directive 2002/58/EC**, with the exemption in bold:

> Member States shall ensure that the storing of information, or the gaining of access to information already stored, in the terminal equipment of a subscriber or user is only allowed on condition that the subscriber or user concerned has given his or her consent, having been provided with clear and comprehensive information ... This shall not prevent any technical storage or access for the sole purpose of carrying out the transmission of a communication over an electronic communications network, or **as strictly necessary in order for the provider of an information society service explicitly requested by the subscriber or user to provide the service**.

**An iPhone is terminal equipment even when offline.** EDPB Guidelines 2/2023 para. 15: *"as long as a device has a network interface that makes it eligible for connection (even if such connection is not in place), Article 5(3) ePD applies."*

**On the access limb, you win outright.** Guidelines 2/2023 para. 44 describes Cultra almost literally:

> The use of such information by an application would not constitute a 'gaining of access to information already stored' in the meaning of Article 5(3) ePD **as long as the information does not leave the device**, but when this information or any derivation of this information is accessed, Article 5(3) ePD would apply.

Nothing leaves. The access limb is not engaged.

**On the storage limb there is a genuine unresolved gap, and I would rather flag it than paper over it.** Para. 30 stresses that storage and access are independent triggers. Para. 44 resolves only access. Read literally, **para. 36** cuts against you: storage by *"instructing software on the terminal equipment to generate specific information"* is *"initiated directly by the other party"*, including *"customized software, regardless of who created or installed the software"*. Your app is customised software you wrote, generating the JSON file.

Two things pull back. Para. 39 acknowledges that "stored information" includes results of storage processes outside Article 5(3), *"such as: storage on the terminal equipment by the user or subscriber themselves"*, and your file is written in direct response to user actions. And para. 45 shows how absurd the maximalist reading becomes, since distributing software is itself storage, which would put every app install on earth inside Article 5(3). That only works because the exemptions absorb it.

**Honest assessment: assume the storage limb is engaged, and rely on the exemption rather than on non-engagement.** The EDPB expressly declined to analyse the exemptions, so it does not resolve this.

**The exemption, EU route.** The closest analogue is WP29 Opinion 04/2012 (WP194) on UI customisation, which exempts storage where users explicitly requested the service to remember something. Language and display preferences are its examples; your home and destination country selections and your haptics and sound settings fit precisely. WP194's catch is that it exempts session or short-term storage absent additional information, and says visible notice would support remembering a preference for longer. **Your progress data is persistent, so in-app disclosure carries real weight here.**

**The exemption, UK route, which is much better and is current law.** PECR regulation 6 was substituted by the **Data (Use and Access) Act 2025**, inserting **Schedule A1**, **in force 5 February 2026**. Two provisions are decisive:

- **Sch. A1 para. 1(1):** *"In this Schedule, 'website' includes a mobile application."* Apps are unambiguously in scope.
- **Sch. A1 para. 4(2)(e)(ii)**, an express statutory example of strictly necessary storage: *"to enable either of the following things to be done where necessary for the provision of the service requested ... maintaining a record of selections made on a website, or information put into a website, by the subscriber or user."*

That is quiz answers, country selections and progress, described by statute. **And para. 4 imposes no notice requirement and no objection right**, in deliberate contrast to paras. 5 (statistics) and 6 (appearance), which require both. ICO also confirms the test is judged from the user's perspective, not yours. A learning app that forgot your progress on every launch is not the service the user requested.

**Conclusion: no consent banner, and please do not add one.** It would be legally unnecessary, would misdescribe the app, and would make a genuinely private product feel like a surveilling one.

> **The one wrinkle I cannot resolve.** Both limbs of the strictly-necessary exemption require an **information society service**. Under Directive (EU) 2015/1535 an ISS is normally provided for remuneration, at a distance, by electronic means, at the individual request of a recipient. An app making zero network calls arguably provides nothing "at a distance" after download. **I found no authority resolving this.** The perverse result, that being more private disqualifies you from the exemption, is a strong sign no regulator would read it that way, but I cannot point to a source that says so. Note that if Cultra is not an ISS, then Article 5(3)'s consent rule arguably has nothing to attach to either, so the argument tends to cut in your favour whichever way it lands.

**One cheap hedge, and it is the highest-value action in this section.** Put a plain-language line in-app, ideally at first run, saying progress is saved on this device and never transmitted. Under WP194 that visible notice is exactly what supports persistent rather than short-term storage; under UK Sch. A1 para. 4 you do not even need it. It costs nothing and closes the only genuinely open EU exposure. Cultra's Settings screen already says something close to this ("Everything stays on this iPhone"), so this is mostly about surfacing it earlier.

Sources:
GDPR: https://eur-lex.europa.eu/eli/reg/2016/679/oj
EDPB Guidelines 07/2020 (controller and processor): https://www.edpb.europa.eu/our-work-tools/our-documents/guidelines/guidelines-072020-concepts-controller-and-processor-gdpr_en
EDPB Guidelines 2/2023 (technical scope of Art. 5(3) ePD, v2.0, 7 Oct 2024): https://www.edpb.europa.eu/system/files/2024-10/edpb_guidelines_202302_technical_scope_art_53_eprivacydirective_v2_en_0.pdf
WP29 Opinion 04/2012 (WP194): https://ec.europa.eu/justice/article-29/documentation/opinion-recommendation/files/2012/wp194_en.pdf
CNIL Recommendation on mobile applications: https://www.cnil.fr/sites/cnil/files/2025-05/recommendation-mobiles-app.pdf
ePrivacy Directive consolidated: https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:02002L0058-20091219
PECR Schedule A1: https://www.legislation.gov.uk/uksi/2003/2426/schedule/A1
ICO guidance on storage and access technologies: https://ico.org.uk/for-organisations/direct-marketing-and-privacy-and-electronic-communications/guidance-on-the-use-of-storage-and-access-technologies/

> Context worth knowing: the Commission **withdrew the draft ePrivacy Regulation** in its 11 February 2025 work programme, calling the proposal outdated. The 2002 Directive and its national transpositions remain in force indefinitely, so this ambiguity is not about to be legislated away.

---

## 7. CCPA, CPRA and other US state privacy laws

**Bottom line: none of them apply, and the reason is structural. You fail the definitional gateway before size thresholds ever become relevant.**

### CCPA as amended by CPRA

Obligations attach only to a **"business"**. Cal. Civ. Code **1798.140(d)(1)** defines that **conjunctively**: a for-profit entity that **does business in California**, **collects consumers' personal information** (or on whose behalf it is collected), **determines the purposes and means** of processing, **and** meets at least one of:

1. Annual gross revenues over **$26,625,000**. The statute still literally reads $25,000,000, but the CPPA's CPI adjustment under 1798.199.95(d) sets the operative figure, effective 1 January 2025. **This is in force as of August 2026**, with the next adjustment due 1 January 2027.
2. Annually buys, sells, or shares the personal information of **100,000 or more** consumers or households.
3. Derives **50% or more** of annual revenues from selling or sharing personal information.

> **Citation trap worth knowing:** the California Attorney General's own CCPA page still says "$25 million" and is stale. **Cite the CPPA, not the OAG, for this figure.** https://www.cppa.ca.gov/regulations/cpi_adjustment.html

**The load-bearing point is the collection predicate, not the thresholds.** Section 1798.140(f):

> "Collects," "collected," or "collection" means buying, renting, gathering, obtaining, receiving, or accessing any personal information pertaining to a consumer by any means.

**Every verb describes an act by the business.** There is no clause making storage on the user's own device count as collection. You never buy, rent, gather, obtain, receive or access the file. **Collect nothing, and you are never a "business"**, whatever your revenue.

**Do not argue the progress data is not "personal information."** Section 1798.140(v)(1) covers information that relates to a particular consumer or household, and progress data on an identified person's phone arguably does. That is the weak argument; the collection predicate is the strong one.

**Are the notice and policy duties triggered anyway? No, and both fail for the same structural reason.**

- **Notice at collection, 1798.100(a):** *"A business that controls the collection of a consumer's personal information shall, at or before the point of collection, inform consumers ..."* Two conditions, both failing. No business, and no point of collection.
- **Privacy policy, 1798.130(a)(5):** purely derivative. It opens *"In order to comply with Sections 1798.100, 1798.105 ..., a business shall ..."* It creates no free-standing duty on a non-business.

There is also nothing to opt out of, since you neither sell nor share, so **no "Do Not Sell or Share My Personal Information" link is required**.

Statute: https://leginfo.legislature.ca.gov/faces/codes_displaySection.xhtml?lawCode=CIV&sectionNum=1798.140

### Other US state comprehensive privacy laws

Every state law gates on **controlling or processing personal data**. Zero processing clears none of them. Keeping this proportionate:

| State | Threshold | Applies? |
|---|---|---|
| Virginia VCDPA | 100,000 consumers; or 25,000 plus over 50% revenue from sale | No |
| Colorado CPA | 100,000; or 25,000 plus revenue or discount from sale | No |
| Connecticut CTDPA | **35,000 from 1 July 2026** (SB 1295, reduced from 100,000); or sensitive data; or offers personal data for sale | No |
| Utah UCPA | **Conjunctive:** $25M revenue **and** 100,000 (or 25,000 plus over 50% from sale) | No |
| Texas TDPSA | No numeric threshold; see below | No |
| Oregon OCPA | 100,000; or 25,000 plus at least 25% revenue from sale | No |
| Montana MCDPA | **25,000 from 1 October 2025** (SB 297); 15,000 if over 25% from sale | No |
| Maryland MODPA | 35,000 consumers; **no small-business exemption** | No |

**Texas is the one worth naming**, because it is the usual gotcha for small developers: the TDPSA has no revenue or volume threshold, exempting small businesses per the SBA definition instead. Section 541.002(a) is **conjunctive**, requiring that the entity *"processes or engages in the sale of personal data"* alongside the other limbs. **Cultra fails that limb outright**, independently of the small-business route. Worth noting that the SBA exemption is not absolute anyway: section 541.107 still bars a small business from selling sensitive personal data without prior consent. Moot here.

**Maryland MODPA** deserves a mention because it is the strictest US law on data minimisation, bans selling sensitive data outright, and has no small-business exemption. But its trigger is still processing the personal data of at least 35,000 consumers. MODPA is strict about what you do with data you process; it does not reach a controller processing none.

**The 2025 and 2026 wave** (Delaware, Iowa, Nebraska, New Hampshire, New Jersey, Tennessee, Minnesota, Maryland, and Indiana, Kentucky and Rhode Island from 1 January 2026) follows the same architecture. Nebraska uses the Texas model with no numeric threshold, but still requires processing or sale of personal data. **Vermont** enacted its Data Privacy and Online Surveillance Act (S.71) on 16 June 2026, effective 1 January 2028, and is standard-model.

**Direct answer to the underlying question: no US state comprehensive privacy law has a threshold that can be satisfied without processing personal data.**

**Practical upshot: nothing to do, and no US state disclosures to add.** The drafted privacy policy handles this correctly, explaining that these rights exist and that there is nothing on your side for them to operate on, rather than reciting a boilerplate rights section that would falsely imply you hold data.

> **The standing caveat for sections 2, 3, 5, 6 and 7 together, and the one worth pinning to your release process:** every conclusion is downstream of "collects nothing, transmits nothing". **Adding a single analytics SDK, a crash reporter, a newsletter signup or cloud sync reopens all of it at once**: GDPR controllership, the ePrivacy exemption, CCPA business status, the App Privacy label, the privacy manifest, and potentially COPPA. Treat "Cultra makes no network calls" as a compliance invariant, not an implementation detail, and re-run this analysis before you break it.




---

## 8. Terms of Use / EULA

### Does Apple's standard EULA suffice?

**For generic app-licensing purposes, yes. For Cultra's specific content risk, no, and that gap is why you need your own Terms of Use.**

Apple's default is the **Licensed Application End User License Agreement**, and it applies automatically:

> Your license to each App is subject to your prior acceptance of either this Licensed Application End User License Agreement ("Standard EULA"), or a custom end user license agreement between you and the Application Provider ("Custom EULA"), if one is provided.

Source: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/

If you do not supply a custom EULA, the standard one applies and no licence-agreement link is shown on your App Store product page. The standard EULA covers scope of licence, consent to technical data use, termination, external services, a warranty disclaimer, a limitation of liability (capped at $50), and export compliance. That is a reasonable baseline.

What it does **not** do is disclaim the accuracy of your content. Nothing in Apple's standard EULA says "the cultural and legal information in this app may be wrong or out of date and you must not rely on it". For an ordinary utility that gap does not matter. For Cultra, where the whole product is assertions about what is legal in a given country, it is the single most important term you could have. See section 10.

### When is a custom EULA actually required?

Apple does not generally require one. In practice you need a custom EULA when:

- You need terms Apple's standard EULA does not contain. Content disclaimers, your own IP terms, restrictions on scraping your data, a different governing law.
- You offer auto-renewable subscriptions. Guideline 3.1.2 requires a functional link to your Terms of Use (EULA) alongside the subscription information. **Not applicable to Cultra at launch, but it becomes relevant the moment you add a subscription.**
- Your legal or distribution position needs it, for example enterprise or regulated contexts.

If you do upload a custom EULA, it **replaces** the standard one and must contain Apple's minimum terms, set out in Schedule 1 to the Apple Developer Program License Agreement ("Instructions for Minimum Terms of Developer's End-User License Agreement"), available in App Store Connect under Agreements, Tax, and Banking. Those minimum terms require, among other things: acknowledgement that the agreement is between you and the user and not Apple; the limited, non-transferable licence scoped to Apple-branded products the user owns or controls; that you alone are responsible for maintenance and support; the warranty-failure refund route through Apple; that you and not Apple handle product and IP claims; the export/embargo representations; and that **Apple and its subsidiaries are third-party beneficiaries with the right to enforce**.

Custom EULA mechanics: https://developer.apple.com/help/app-store-connect/manage-app-information/provide-a-custom-license-agreement

### Recommendation for Cultra

**Option A (recommended): keep Apple's standard EULA in App Store Connect, and ship your own Terms of Use inside the app.**

Rationale: you get Apple's baseline protections for free, you avoid the risk of a custom EULA that omits a required minimum term, you avoid a plain-text formatting job in App Store Connect, and your content disclaimer still binds users through the in-app terms they accept by using the app. Cultra already has the delivery mechanism (`LegalDocumentView`, Settings > Legal).

**Option B: upload the drafted terms as a custom EULA.** More visible (a link appears on the product page) and arguably stronger contractually, but it must satisfy the minimum terms and it replaces Apple's.

**I have drafted `Research/terms-of-use.md` so it works either way.** It includes a section covering Apple's minimum terms in plain English, so if you later decide to upload it as a custom EULA the substance is already there. Have a lawyer check it against the current Schedule 1 text before you do, because Apple revises that schedule.

One practical note on Option A: "accept by use" is weaker than an explicit click-through. If you want the disclaimer to be as robust as possible, surface it once at first launch with an acknowledgement, rather than relying only on a Settings screen nobody opens. Cultra already has `LaunchIntroView` and `OnboardingView`, so there is a natural place for it. See section 10.

---

## 9. Export compliance (the encryption declaration)

### The correct answer for Cultra

**No, the app does not use non-exempt encryption.**

Apple's guidance:

> Set the value to `NO` if your app, including any third-party libraries it links against, doesn't use encryption, or if it only uses forms of encryption that are exempt from export compliance documentation requirements. Otherwise, set it to `YES`. Typically, the use of encryption that's built into the operating system, for example when your app makes HTTPS connections, is exempt from export documentation upload requirements, whereas the use of proprietary encryption is not.

Source: https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations

Cultra's position is the simplest available. It does not merely qualify for the HTTPS exemption. **It makes no network connections at all, links no third-party libraries, and implements no cryptography of any kind.** There is no `CryptoKit`, no `CommonCrypto`, no custom crypto, and nothing to declare.

Note that this question applies regardless of where you are based: uploading to App Store Connect means uploading to a server in the United States, so US export law applies if you distribute outside the US and Canada.

### What to actually do

Add the key to the Info.plist so App Store Connect stops asking on every single submission. Because Cultra uses `GENERATE_INFOPLIST_FILE = YES` with no checked-in Info.plist, set it as a build setting in `Cultra.xcodeproj`:

```
INFOPLIST_KEY_ITSAppUsesNonExemptEncryption = NO
```

Apply it to both Debug and Release configurations. That produces `ITSAppUsesNonExemptEncryption = false` in the built Info.plist and suppresses the App Store Connect prompt.

Two honest caveats:

- **iOS encrypts files at rest via Data Protection.** That is the operating system doing it, not your app, and it does not make your answer YES. This is the standard reading and I am confident in it, but it is the kind of thing worth a sentence to your lawyer if you want belt and braces.
- **Year-end self-classification reports.** Apple notes that apps using *exempt* forms of encryption may still owe an annual self-classification report to BIS. Cultra uses no encryption at all, so this should not apply. If you ever add networking, revisit both this and the declaration.

Overview of export compliance in App Store Connect: https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance

---

## 10. Content risk: the disclaimer that actually matters

**This is the section I would spend your lawyer's time on.** Everything else in this document is either a clean "not applicable" or a form to fill in. This is the one where Cultra has genuine, product-specific exposure.

### What the risk actually is

Cultra makes assertions of fact about law and consequence: *"Alcohol is legal, drugs are lethal"*, *"No public drinking after 10.30pm"*, *"the legal code is unforgiving about drugs, public drunkenness, indecency"*. A user could act on one of those, be wrong, and suffer a real consequence: a fine, detention, deportation, or in the worst case something far more serious in a jurisdiction with severe penalties.

The plausible theories of liability are negligent misstatement or negligent misrepresentation, consumer-protection claims about misleading statements, and in some jurisdictions statutory duties about information services. I am not in a position to assess how any of those would resolve, and the answer varies enormously by country. What I can say is that the exposure is real enough to be worth designing against rather than ignoring, and that the mitigations are cheap.

### What actually protects you

In rough order of effectiveness:

1. **Accurate framing throughout the product, not just in the legal document.** The strongest protection is that Cultra genuinely presents itself as educational and repeatedly tells users to verify. A disclaimer that contradicts the app's own marketing is worth much less than one that matches it. Do not describe Cultra in App Store metadata as authoritative, official, comprehensive, up to date, or a substitute for checking. Avoid "know the law before you travel" style copy.
2. **A conspicuous, specific disclaimer.** Generic "information provided as is" boilerplate is weak. A disclaimer that names the actual risks (laws change, rules vary within a country, enforcement differs from the written law, your personal circumstances change the answer) is much stronger because it shows the user was told precisely what could go wrong.
3. **An explicit no-reliance statement**, tied to the specific categories of harm: legal, safety, immigration, travel.
4. **Warranty disclaimer and limitation of liability**, with a cap.
5. **Signposting to authoritative sources**: government travel advice, embassies, official destination guidance, qualified lawyers, and for personal-safety topics, community organisations.
6. **Placement.** A disclaimer buried at the bottom of a Settings document is far weaker than one the user actually sees.

### What does not protect you

Be realistic about the limits, because overclaiming here is its own risk:

- **You cannot exclude liability for death or personal injury caused by negligence** in the UK and many other jurisdictions, and you generally cannot exclude fraud.
- **Consumer protection law overrides contract terms** in most of Cultra's markets. A term that tries to strip a consumer's statutory rights is typically unenforceable, and in some jurisdictions including an unfair term is itself a breach.
- **A disclaimer does not cure an inaccurate claim made in marketing.** If the App Store description promises reliability, the in-app disclaimer will not save it.

The drafted terms handle this by disclaiming hard but carving out what cannot lawfully be excluded, which is both more honest and more likely to survive.

### Specific recommendations for Cultra

- **The drafted `terms-of-use.md` leads with a "Read this first" disclaimer**, before anything else, naming the five specific failure modes (laws change, countries are not uniform, enforcement differs from written law, culture is not a rulebook, your circumstances change the answer). This is deliberately placed above the licensing boilerplate.
- **Surface it once at first launch.** Cultra has `LaunchIntroView` and `OnboardingView`. A single acknowledgement screen at onboarding is materially stronger than a Settings link, and it fits the product: telling a traveller "check official sources, we can be wrong" is on-brand rather than jarring. **This is my main product recommendation in this document.**
- **Consider a persistent inline note on legal-risk content.** The country detail and brief views carry the "this is illegal here" statements. A small recurring line near that content, something like "Laws change and vary locally. Check official guidance before you travel," is the single highest-value mitigation because it appears at the moment of reliance.
- **On the LGBTQ+, religion and drug-penalty content specifically:** the drafted terms state that reporting a law is not endorsing it, and direct users to community organisations as well as official sources. That matters both ethically and practically, because a user relying on Cultra for personal-safety information in a hostile jurisdiction is the highest-harm scenario in the product. Treat that content with the most care.
- **App Review angle.** Guideline 5.0 states that *"apps that solicit, promote, or encourage criminal or clearly reckless behavior will be rejected"*, and Guideline 1.4.3 prohibits apps that *"encourage consumption of tobacco and vape products, illegal drugs, or excessive amounts of alcohol"*. Cultra does the opposite: it warns. I see no exposure here, but keep the framing warning-shaped rather than permissive, and avoid anything that reads as advice on how to get away with something.

Source for guidelines 5.0 and 1.4.3: https://developer.apple.com/app-store/review/guidelines/

---

## 11. Attribution: flag artwork under MIT

### What MIT requires

One thing, and it is short:

> The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

That means you must reproduce **both** the copyright line and the full permission notice. In practice, reproducing the entire licence text is the clean way to satisfy it. Attribution in a credits line alone is **not** sufficient, because the permission notice itself must travel with the work.

MIT permits modification, so converting the SVGs to vector PDF is fine. The obligation to carry the notice survives the conversion, because the derived artwork is still a copy of a substantial portion of the Software.

Verified upstream licence: https://raw.githubusercontent.com/lipis/flag-icons/main/LICENSE
Project: https://github.com/lipis/flag-icons

The copyright line is **`Copyright (c) 2013 Panayiotis Lipiridis`**.

### Where the notice should live

The accepted convention for apps is an in-app acknowledgements or licences screen, reachable from Settings or About. Apple does not require it in your App Store listing or privacy policy, and there is no need to put it in the App Store description.

### Cultra's current state: already correct

`Cultra/Resources/acknowledgements.md` already contains a complete and accurate MIT notice. I diffed it against the upstream `LICENSE` file and the copyright line and permission notice are reproduced in full and verbatim, with the author correctly named and the project URL given. It also states that the artwork was converted from SVG to vector PDF, which is good practice for a modified work.

It is reachable in-app via Settings > Legal > Acknowledgements, rendered by `LegalDocumentView`.

**No action needed for the flag artwork.** This one is genuinely done. The Terms of Use draft references the Acknowledgements page and incorporates it, which ties it in properly.

---

## 12. Country metadata under the Open Database License (ODbL) v1.0

**Short answer: this is a real obligation, not a theoretical one, but it is much smaller than it first looks. Comply and attribute. Do not replace the dataset before this submission.** The fix is roughly thirty minutes of editing a file you already ship, and there are three specific defects in your current notice, one of which is you claiming a licence you were never granted.

I read the licence text directly from the copy in the upstream repository and from the canonical Open Data Commons page rather than relying on summaries.

Canonical text: https://opendatacommons.org/licenses/odbl/1-0/ (plain text at https://opendatacommons.org/licenses/odbl/odbl-10.txt)
As shipped by the project: https://github.com/mledoze/countries/blob/master/LICENSE

> **Numbering note.** ODbL v1.0's clauses are commonly miscited. The correct numbering is: **4.2** Notices, **4.3** Notice for using output (the Produced Work attribution clause), **4.4** Share alike, **4.5** Limits of Share Alike, **4.6** Access to Derivative Databases. There is no clause titled "Notice for incompatible databases"; the word "incompatible" appears once, in 4.4(d). ODbL 1.0 is still current; there is no 1.1.

### 12a. What Cultra actually ships

I checked the built artifact, not the intent. `Cultra/Resources/countries.json` is 1.8 MB and currently holds **45 country records of 31 fields each** (not yet 200). Cross-matching against `Research/countries_master.json`, which is a verbatim 250-record mledoze dump (`tld`, `ccn3`, `cioc`, `idd`, `altSpellings`, `translations`, `unMember`), **all 45 records match mledoze on six or more fields**. Provenance is not arguable, it is provable by anyone who unzips your IPA.

- **14 fields trace to mledoze:** `name`, `officialName`, `capital`, `region`, `subregion`, `languages`, `currencyCode`, `currencyName`, `currencySymbol`, `demonym`, `callingCode`, `latitude`, `longitude`, `emojiFlag`.
- **17 are original editorial:** `overview`, `etiquetteChecklist`, `taboos`, `gestures`, `tipping`, `phrases`, `quiz`, `funFacts`, `cultureProfile`, `greeting`, `bestPhrase`, `tagline`, `modules`, `theme`, `tier`, `id`, `languageRefs`.

Incidental but worth knowing: `Research/restcountries_raw.json` contains an API error (`"This API version has been deprecated"`), so the REST Countries fetch failed and the data came from mledoze directly. REST Countries' licence is irrelevant to you; mledoze's is the operative one.

### 12b. Derivative Database, Collective Database, or Produced Work?

The definitions that matter, verbatim:

> **"Derivative Database"** – Means a database based upon the Database, and includes any translation, adaptation, arrangement, modification, or any other alteration of the Database or of a Substantial part of the Contents. This includes, but is not limited to, Extracting or Re-utilising the whole or a Substantial part of the Contents in a new Database.

> **"Collective Database"** – Means this Database in unmodified form as part of a collection of independent databases in themselves that together are assembled into a collective whole. A work that constitutes a Collective Database will not be considered a Derivative Database.

> **"Produced Work"** – a work (such as an image, audiovisual material, text, or sounds) resulting from using the whole or a Substantial part of the Contents (via a search or other query) from this Database, a Derivative Database, or this Database as part of a Collective Database.

> **"Substantial"** – Means substantial in terms of quantity or quality or a combination of both. The repeated and systematic Extraction or Re-utilisation of insubstantial parts of the Contents may amount to the Extraction or Re-utilisation of a Substantial part of the Contents.

On the text, extracting 14 fields for every country you cover is Extraction into a new database, and clause 4.4(b) is explicit that this **is** a Derivative Database: *"For the avoidance of doubt, Extraction or Re-utilisation of the whole or a Substantial part of the Contents into a new database is a Derivative Database and must comply with Section 4.4."*

**Rendering it in the UI is separately a Produced Work**, which clause 4.5(b) puts beyond doubt.

### 12c. The important correction: share-alike does not reach your editorial content

My first reading of this was too alarmist, and the licence text corrects it. Clause 4.5(a):

> a. For the avoidance of doubt, You are not required to license Collective Databases under this License if You incorporate this Database or a Derivative Database in the collection, **but this License still applies to this Database or a Derivative Database as a part of the Collective Database**;

Read the two halves together. The Collective Database framing **protects your editorial content from share-alike**, and it simultaneously **does not launder the mledoze fields out of the ODbL**. Those 14 fields stay ODbL-licensed whichever framing wins.

So the realistic worst case is **not** "you must open-license your etiquette writing". It is **"the 14 metadata fields remain ODbL and you have to say so."** That is a completely different order of problem, and it is why the recommendation below is comply rather than replace.

The OSM Foundation's **Collective Database Guideline** (endorsed 2016-06-17) supports this directly, and it is the closest thing to authoritative interpretation that exists:

> An OSM dataset and a non-OSM dataset combined in a single database will be considered independent (and thus form a Collective Database rather than a Derivative Database) so long as the data used for a particular data type is either all OSM or all non-OSM within the same regional cut.

It also states that **"Two data sets need not be physically separated to qualify as 'independent'"**, and expressly contemplates joins by database key.

**This maps onto Cultra well.** Treat the country as the primary feature. Every ODbL-derived property is 100% mledoze; every editorial property is 100% yours. No single field mixes the two. That is the guideline's structure almost exactly. This is reasoning by analogy rather than a ruling on your facts, and "regional cut" has no clean analogue for a country dataset, so I would not call it certain. But it is a solid position.

Source: https://wiki.osmfoundation.org/wiki/Licence/Community_Guidelines/Collective_Database_Guideline_Guideline

### 12d. Does shipping inside the binary count? Genuinely unsettled, and it barely matters

The two authorities point in different directions.

**The licence text points at "yes".** "Publicly" means *"to Persons other than You or under Your control"*, and every App Store download is that. The Convey definition carves out Produced Works only *"where no transfer of a copy of the Database or a Derivative Database occurs"*. When an IPA lands on a device, `countries.json` lands with it as an extractable file, so a copy **is** transferred.

**OSMF's Produced Work Guideline points at "no"**, on an intent test: *"If the published result of your project is intended for the extraction of the original data, then it is a database and not a Produced Work. Otherwise it is a Produced Work."* Cultra is an etiquette app, not a data distribution channel.

**No court has ruled on this and I will not pretend it is settled.** Fortunately both routes converge on the same practical answer, because OSMF's guideline continues: *"However, if you publish a produced work, the underlying database has to be published as well ... according to section 4.6 of ODbL."* Either way: attribute, and offer the data. The difference between the two readings is about one sentence in a markdown file.

**Is 14 fields across 45 countries "Substantial"?** OSM's Substantial Guideline sets its insubstantial threshold at "Less than 100 Features", which taken literally would make 45 countries insubstantial. I do not think you should rely on that. OSM's numbers are calibrated to a database with billions of features; transplanted to a 250-record dataset, "100 features" would mean 40% of the whole thing is insubstantial, which is absurd. Your extraction is also systematic and repeated, both of which the guideline excludes from its safe harbour. **Assume substantial.** The argument that you are under the threshold is non-frivolous at 45 countries and evaporates at 200.

### 12e. The obligations, and what discharges them

**Attribution, clause 4.3.** The example notice that satisfies it:

> Contains information from DATABASE NAME, which is made available here under the Open Database License (ODbL).

with DATABASE NAME hyperlinked to the database and "Open Database License" hyperlinked to the licence text.

**Licence copy or URI, clause 4.2(b).** *"Include a copy of this License ... or its Uniform Resource Identifier (URI) with the Database or Derivative Database, including both in the Database or Derivative Database and in any relevant documentation."*

**Access to the derivative, clause 4.6.** You must offer recipients a machine-readable copy of **either** (a) the entire Derivative Database **or** (b) a file of the alterations. **The choice is yours**, and you are never forced to hand over the whole thing. The OSMF Legal FAQ gives the cheapest discharge: *"If you haven't made changes to the OSM data, you can simply refer users back to openstreetmap.org as the data source."* Pointing upstream to mledoze does the same job.

Source: https://osmfoundation.org/wiki/Licence/Licence_and_Legal_FAQ

**On placement**, OSMF's Attribution Guidelines (adopted 2021-06-25) accept that attribution may be behind an "(i)" button or an "About" option in a menu. **Your Settings > Legal > Acknowledgements screen already satisfies this.** No UI change is needed.

### 12f. The facts-are-not-copyrightable counter-argument, honestly assessed

It is real, but it is weaker here than the glib version suggests, and it is not a complete answer.

**United States.** *Feist Publications v. Rural Telephone Service*, 499 U.S. 340 (1991) holds that facts are not copyrightable and rejects "sweat of the brow"; compilations are protected only in original selection, coordination and arrangement, and thinly. The US has **no sui generis database right**. Nobody owns "the capital of Argentina is Buenos Aires". On a pure copyright theory in the US, the position is strong, and note that what you took is the facts, not mledoze's selection and arrangement.
https://supreme.justia.com/cases/federal/us/499/340/

**EU and UK, and here the usual argument backfires.** Directive 96/9/EC grants the sui generis right where there is substantial investment in **obtaining, verifying or presenting** contents. *British Horseracing Board v William Hill* (C-203/02) and the *Fixtures Marketing* cases held that investment in **creating** data does not count. People cite this as killing the right. But mledoze's README states its sources plainly: currency codes from currency-iso.org, region and subregion from hexorx/countries, outlines from thematicmapping.org, *"the rest comes from Wikipedia."* **Aggregating pre-existing facts is precisely "obtaining", which is the activity that BHB says does count.** BHB knocked out fixture lists because the compiler created those facts. mledoze created nothing, he collected. That cuts **in favour** of the right subsisting.

Add that mledoze's GitHub profile gives his location as **Paris, France**, so Article 11's EU-nationality requirement is satisfied. The repository is actively maintained and GitHub classifies it `ODbL-1.0`. Whether a volunteer aggregation project's investment is "substantial" is genuinely arguable, but this is not the easy no-protection case people assume.

**The contract leg, which is the strongest.** ODbL section 2.1 states the licence is *"a. A license of applicable copyright and neighbouring rights; b. A license of the Database Right; and **c. An agreement in contract between You and the Licensor**."* The preamble says the same. **Even if every underlying fact is unprotectable, the contract leg can bind.** *ProCD v. Zeidenberg* (7th Cir. 1996) upheld a shrinkwrap licence over an uncopyrightable phone-number database on exactly this reasoning. That decision is criticised and not universally followed, and there is a real argument that a bare `git clone` with no click-through forms no contract at all. **Unsettled.** But "it is just facts" is not a complete answer to the ODbL, and anyone who tells you it is has skipped 2.1(c).

**Practical risk: low, and the person with standing has already told us what he wants.** In mledoze/countries issue #442, asked what licence a downstream project should use, the maintainer answered: *"you must use the same license. You can use the example notice provided in the license ... You keep the MIT license for your project but you must add a notice regarding the data (and its license) from this repository. (Disclaimer: I am not a legal expert)."* That is the entire ask. He is a volunteer maintainer, not a litigant. Realistic escalation is a GitHub issue or a polite email. **Apple will not detect this**; App Review does not diff bundled JSON against GitHub datasets, and Apple's IP enforcement is complaint-driven.

**But note the asymmetry:** detection risk is near zero, provenance is provable from your shipped binary, and compliance costs about thirty minutes. There is no rational reason to carry even a small risk for a saving that small.

### 12g. Three defects in your current notice, and the fix

`Cultra/Resources/acknowledgements.md` is most of the way there, but it has three problems, and the first is the one that actually matters:

1. **It claims a licence you were never granted.** The file currently says *"any rights in the individual contents of the database are licensed under the Database Contents License."* I checked mledoze's LICENSE file: **"Database Contents License" appears zero times.** He applied ODbL only. That sentence is Open Data Commons' generic boilerplate for licensors who also apply DbCL, and mledoze did not. **You are currently over-claiming a downstream grant you do not have. Delete it.** It is a small thing, but over-claiming a licence in the one document whose whole purpose is accurate credit is the wrong error to make.
2. **No licence URI.** "opendatacommons.org" is not a URI to the licence, and clause 4.2(b) asks for the licence or its URI.
3. **No clause 4.6 offer, and `latitude`/`longitude` are not listed** among the attributed fields.

**Replacement text for the "Country reference data" section:**

> ## Country reference data
>
> Country names, official names, capital cities, regions and subregions, official languages, currency codes and names, demonyms, international calling codes and coordinates contain information from the countries dataset by Mohammed Le Doze (github.com/mledoze/countries), which is made available here under the Open Database License (ODbL) v1.0.
>
> Full licence text: opendatacommons.org/licenses/odbl/1-0/
>
> That reference data remains available under the ODbL. The original, unmodified dataset can be obtained from github.com/mledoze/countries. The cultural guidance, quizzes, phrases and word lists in Cultra are separate original works and are not covered by the ODbL.

Paragraph 1 tracks the clause 4.3(a) example notice. Paragraph 2 satisfies 4.2(b). Paragraph 3 discharges 4.6 by pointing upstream per the OSMF FAQ, and asserts the Collective Database boundary so your editorial content is expressly outside the ODbL.

I verified the author name against the upstream `package.json` and GitHub profile: **"Mohammed Le Doze" is correct.**

### 12h. Recommendation

**Comply and attribute. Do not replace the dataset before this submission.**

Replacing means re-deriving 14 fields across 45 records, soon 200, and re-validating each one, in a build you are about to ship. Complying is a thirty-minute edit to a file you already ship, on a screen you already built, and it satisfies the only person with standing, who has publicly said a notice is all he wants. **Trading half a day of regression risk to avoid writing one paragraph is a bad deal.**

**Optional hardening, about an hour, worth doing before you reach 200 countries.** Split the 14 ODbL fields out of `countries.json` into a separate `country-reference.json` keyed by ISO code, with a `_license` key inside the file naming mledoze and the ODbL URI, joined at runtime in `ContentStore`. This satisfies 4.2(b)'s "both in the Database and in any relevant documentation" literally rather than by argument, and turns the Collective Database position from "arguable by analogy" into structurally obvious. Note that OSMF's guideline says physical separation is **not** required, so this is belt and braces, not a fix for a defect. Your `Research/` directory already has this split (`manifest.json` plus `countries/*.json`); the merge is introduced by your build step.

**Longer term, if commercial plans change.** If you ever want to sell, sublicense or relicense the dataset, or hand it to a partner, migrate the 14 fields to CC0 sources. **Wikidata** is the strongest: *"All structured data in the main, property and lexeme namespaces is made available under the Creative Commons CC0 License (Public domain)"* (https://www.wikidata.org/wiki/Wikidata:Licensing). CC0 means no attribution, no share-alike, no ongoing duty. **countries/countries** (formerly hexorx/countries) is plain MIT and has almost everything you need including `nationality` as demonym, verified at https://raw.githubusercontent.com/countries/countries/master/LICENSE, with the nice irony that it is mledoze's own cited source for region and subregion. Its one gap is `capital`, which Wikidata property P36 covers. Do this before any commercial arrangement that assumes you own the data outright, because right now you do not.

**Two alternatives to rule out.** The **CIA World Factbook has been sunset**: as of 4 February 2026 the CIA published "Spotlighting The World Factbook as We Bid a Fond Farewell", stating the publication "has sunset". Its public-domain status under 17 U.S.C. 105 is unaffected, but recommending a frozen dataset for a travel app would be poor advice. **REST Countries** is moot: your fetch failed, and it is itself derived from mledoze, so it would have been licence laundering. **Watch for that trap generally**, since many "MIT" country packages on npm are repackaged mledoze, including `world-countries`, which is mledoze's own npm package name. An MIT badge on a repackage does not cleanse an ODbL upstream.

**ISO 3166 codes and plain country names are safe from any source.** Two-letter codes and country names are short factual designators, uncopyrightable under Feist, and used without licence in every standards-based system in the world. ISO sells the standard document and asserts rights in its published tables, but the code elements themselves are free. This is the one part of the dataset with no licensing question at all.

### 12i. One flag issue outside the brief

mledoze's README states: *"Flags are not licensed under the ODbL license."* **You are clear on this**, because your flag artwork comes from flag-icons under MIT, not from mledoze, and your acknowledgements already credit it correctly (section 11). Your `emojiFlag` field is a Unicode regional-indicator sequence mechanically derivable from the ISO code, so nothing turns on it. Worth knowing separately that national flags can carry non-copyright restrictions under national insignia laws independent of any licence, but for a travel app displaying flags as flags this is a non-issue.


---

## 13. Pre-submission checklist

### Blocking: do these before you submit

- [ ] **Fill every `[BRACKET]` placeholder** in `Research/privacy-policy.md` and `Research/terms-of-use.md`: legal entity name, address and country of registration, privacy contact email, support contact email, effective date, governing law jurisdiction, courts.
- [ ] **Host the privacy policy at a public URL** reachable without a login, and enter it in App Store Connect under App Information > Privacy Policy URL. **This field is mandatory and you cannot submit without it** (section 1).
- [ ] **Copy the final drafts over `Cultra/Resources/privacy-policy.md` and `Cultra/Resources/terms-of-use.md`**, replacing the current files, which are still marked "Interim version". They use only the markdown that `LegalDocumentView` renders.
- [ ] **Fix `Cultra/Resources/acknowledgements.md`** (section 12g). Four changes: delete the incorrect "Database Contents License" claim, which asserts a licence mledoze never granted; use the ODbL clause 4.3 example notice form; add the full licence URI; add the clause 4.6 pointer to the upstream dataset. Also add `latitude`/`longitude` to the listed fields.
- [ ] **App Privacy questionnaire: answer "Data Not Collected" for every category** (section 2). On-device-only data is not "collected" under Apple's own definition.
- [ ] **Decide the age rating answer for "Alcohol, Tobacco, or Drug Use or References"** (section 5b). This is the one genuine judgement call. INFREQUENT gives 13+ or 16+; FREQUENT gives 18+. **The measured content data supports FREQUENT.** Get a decision from your lawyer, or ask App Review directly, before you answer.
- [ ] **Add `INFOPLIST_KEY_ITSAppUsesNonExemptEncryption = NO`** to both Debug and Release build settings (section 9). The correct export compliance answer is "no non-exempt encryption", and this suppresses the prompt on every submission.
- [ ] **Leave Apple's standard EULA in place**, i.e. do not upload a custom licence agreement, unless you deliberately choose Option B in section 8. If you do upload one, check it against the current Schedule 1 minimum terms first.
- [ ] **Have a qualified lawyer review** the privacy policy, the terms of use, and the flagged open questions below.

### Strongly recommended

- [ ] **Surface the content disclaimer at first run**, in `LaunchIntroView` or `OnboardingView`, with an acknowledgement (section 10). This is the single highest-value mitigation in the whole document, because "accept by using" is materially weaker than an explicit acknowledgement.
- [ ] **State "saved on this device, never transmitted" at first run too** (section 6). It is the cheap hedge that supports the ePrivacy strictly-necessary exemption for persistent storage. Settings already says something close; this is about surfacing it earlier.
- [ ] **Add a short recurring inline note near legal-risk content** in the country detail and brief views, along the lines of "Laws change and vary locally. Check official guidance before you travel." This appears at the moment of reliance, which is where it does the most work.
- [ ] **Grep the content for medical and treatment information** before answering that age-rating descriptor (section 5b). Vaccination, health precaution or emergency care content would make it live.
- [ ] **Keep App Store metadata 4+ appropriate** per Guideline 2.3.8, even at a higher rating, and keep "For Kids"/"For Children" language out of the listing entirely.
- [ ] **Do not describe Cultra as authoritative, official, comprehensive or up to date** in App Store metadata (section 10). Marketing copy that overclaims undermines the disclaimer.

### Explicitly not required, so do not waste time on them

- [ ] **No `PrivacyInfo.xcprivacy`.** No required-reason API applies (section 3). Add a minimal one only if Apple emails an ITMS-91053 warning, and then declare only the category named.
- [ ] **No in-app account deletion feature.** Guideline 5.1.1(v) is not triggered with no accounts, and your existing "Delete all my data" is the right answer (section 4).
- [ ] **No cookie or consent banner.** It would be legally unnecessary and would misrepresent the app (section 6).
- [ ] **No CCPA disclosures and no "Do Not Sell or Share" link** (section 7).
- [ ] **No EU representative, no DPO, no records of processing** (section 6).
- [ ] **No COPPA measures, no age gate, no parental consent flow** (section 5a).

### Optional hardening, and things for later

- [ ] **Split the 14 ODbL-derived fields into a separate `country-reference.json`** joined at runtime, before you reach 200 countries (section 12h). About an hour, and it turns the Collective Database position from arguable into structural.
- [ ] **Migrate the country metadata to Wikidata (CC0)** before any commercial arrangement that assumes you own the dataset outright (section 12h).
- [ ] **Expect social media capability questions** in the age-rating questionnaire if you submit at or after September 2026 (section 5b). Cultra answers no to all of them.
- [ ] **Re-check the App Privacy answers on each release.** The declaration persists across versions and you are responsible for keeping it accurate.

### Invariants worth protecting

- [ ] **No network calls, ever, without redoing this analysis.** Adding one SDK reopens GDPR controllership, CCPA business status, the App Privacy label, the privacy manifest, COPPA and the export declaration simultaneously.
- [ ] **No `UserDefaults` or `@AppStorage`.** Adding either requires a privacy manifest declaring `NSPrivacyAccessedAPICategoryUserDefaults` with reason `CA92.1` (section 3).
- [ ] **Keep the hosted policy and the bundled policy in sync** on every release (section 1).

### Open questions I could not resolve, for your lawyer

These are the points where I found genuine ambiguity rather than a clear answer. Each is flagged in place above.

1. **The age rating alcohol/drug frequency answer** (section 5b). Apple publishes no guidance distinguishing factual or educational references from depiction or endorsement, and the descriptor jumps straight from 13+ to 18+ with no 16+ rung. **This is the highest-stakes open item.**
2. **Whether a fully offline app is an "information society service"** for the ePrivacy strictly-necessary exemption (section 6). No authority found either way.
3. **Whether the ePrivacy storage limb is engaged at all** by an app writing to its own sandbox (section 6). EDPB para. 44 resolves access in your favour and is silent on storage; para. 36 cuts the other way.
4. **Whether a developer with zero access is a GDPR controller** for on-device-only data (section 6). CNIL says no, on facts that closely match Cultra, but CNIL binds nobody outside France and the EDPB has never addressed it.
5. **Whether ODbL share-alike could reach the editorial layer** of a merged database (section 12c). Clause 4.5(a) and OSMF's Collective Database Guideline both say no, but no case law tests it.
6. **Whether COPPA's "online service" concept reaches a zero-network app** (section 5a). The conclusion is well supported by the definitions but is an inference, not an FTC holding.
