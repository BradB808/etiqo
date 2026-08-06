# Etiqo launch: what is done, what is left, and who has to do it

Written 5 August 2026, after a working session that filled most of the version page. Everything
marked DONE was verified on screen or on device, not assumed. Assets are staged in
`~/Desktop/Etiqo-Launch/`.

---

## DONE — nothing further needed

| # | Thing | Evidence |
|---|---|---|
| 1 | **Privacy policy hosted** | `https://bradb808.github.io/etiqo-legal/privacy.html` returns 200 anonymously, no redirect, no login |
| 2 | **Support page hosted** | `https://bradb808.github.io/etiqo-legal/support.html`, same |
| 3 | **Legal documents made true** | Terms said "no purchases and no subscriptions" while the app sells a 10.99 unlock. Both documents rewritten and dated 5 August 2026, hosted copies generated from the same markdown that ships in the binary so they cannot drift |
| 4 | **Description, keywords, subtitle, promo text, copyright** | Typed into the version page and saved. Full text in `Research/STORE-COPY.md` |
| 5 | **Support URL and Marketing URL** | Saved on the version page |
| 6 | **App Review contact** | Bradley / Brunton / 403 471 5410 / sakaclothing.customerservice@gmail.com |
| 7 | **"Sign-in required" unticked** | It was ticked with blank credentials, which is Metadata Rejected on its own. Now unticked and saved |
| 8 | **App Review notes written** | 2,154 characters, pre-empting 4.2 (minimum functionality) and 1.1.1/1.1.6 (the content) |
| 9 | **Release set to Manual** | So approval and publication stay two events you control |
| 10 | **Screenshots produced** | 6 marketing panels at BOTH accepted sizes, opaque RGB, verified byte-level. `~/Desktop/Etiqo-Launch/` |
| 11 | **Content safety pass** | 133 edits applied of 543 proposed, after two adversarial verifiers found most of the sweep was over-correction. Structure, quiz answer indices and option counts all verified unchanged |
| 12 | **Paywall gate verified on device** | Japanese: units 01–03 open, 04+ padlocked "IN THE FULL COURSE". Zulu (phrasebook): no padlock on any of 9 legs |
| 13 | **`Paywall.unlockedForTesting` set to false** | The wall is live |
| 14 | **Paywall no-price state** | With no product loaded the buy button is disabled rather than showing a fabricated price, which would be guideline 2.3.1 |
| 15 | **Build 5 archived** | `/tmp/etiqo-archive.xcarchive`, `CFBundleVersion 5`, builds clean |

---

## ONLY YOU CAN DO — and one of them is blocking

### 1. Upload build 5. **This is the blocker.**

The archive is built and valid. The export failed:

```
error: exportArchive Cloud signing permission error
error: exportArchive No signing certificate "iOS Distribution" found
```

I queried the App Store Connect API directly. The account has **two** certificates and neither is
a distribution certificate:

- `DEVELOPER_ID_APPLICATION` — for Mac apps distributed outside the App Store
- `DEVELOPMENT` — for running on your own devices

There is no `IOS_DISTRIBUTION` / `DISTRIBUTION` certificate, and the API key was refused permission
to create one. Creating it needs your Apple ID, so it cannot be delegated.

**What to do — about two minutes:**

1. Open Xcode.
2. Window > Organizer. The **Etiqo 1.0 (5)** archive from today is already there.
3. Select it, click **Distribute App**, choose **App Store Connect**, then **Upload**.
4. Leave "Automatically manage signing" ticked. Xcode creates the distribution certificate for you
   at this point, which is exactly the step that failed headlessly.
5. Wait for "Upload Successful", then give App Store Connect 5 to 30 minutes to finish processing.

If Organizer does not show the archive: Product > Scheme > Etiqo, Product > Destination > Any iOS
Device, then Product > Archive, and it will rebuild in a few minutes.

### 2. Upload the screenshots

The browser automation could not reach the file input, so this is a drag and drop.

Go to the version page > Previews and Screenshots > **View All Sizes in Media Manager**.

**Expand the "iPhone 6.9" Display" row — it is COLLAPSED by default, and this is the trap.** The
6.5" row sits open below it and rejects the larger files, which is the "dimensions are wrong" error.
Drag the six files from `~/Desktop/Etiqo-Launch/screenshots-6.9-inch/` into the **6.9"** row.

One 6.9" upload serves the 6.5", 6.7" and 6.9" slots, and Apple scales every smaller iPhone size
down from it, so you only have to do this once. If you would rather use the 6.5" row, the same six
panels are in `screenshots-6.5-inch/` at 1284 × 2778.

Order matters: **only the first three appear on the install sheet.**

### 3. Age rating questionnaire

Distribution > Age Ratings. Seven steps. Target result is **13+**.

**Step 1, Features — all NO:** Parental Controls, Age Assurance, Unrestricted Web Access,
User-Generated Content, Social Media, Social Media Disabled Under 13, Messaging and Chat,
Advertising.

**Steps 2 to 7, content descriptors:**

| Descriptor | Answer | Why |
|---|---|---|
| Alcohol, Tobacco, or Drug Use or References | **Infrequent** | 197 of 200 country files carry cautionary or legal references. Never depiction or encouragement. **Never answer Frequent — there is no 16+ rung on this one, Frequent is 18+** |
| Medical or Treatment Information | **Infrequent** | 41 of 200 files carry medication or vaccination guidance. **Never Frequent**: that is 16+ *and* triggers Apple's Regulated Medical Device declaration |
| Mature or Suggestive Themes | **Infrequent** | 185 of 200 carry LGBTQ+ legal-status language. Free, since 9+ is below the 13+ already forced |
| Contests | **Infrequent** | Apple's own definition names "trivia quizzes". Free either way |
| Health or Wellness Topics | **Present** | Tap water, heat, altitude. Honest and costs nothing |
| Gambling | **Not Present** | The descriptor is about what the app *does* |
| Everything else | **None / Not Present** | Profanity, horror, sexual content, violence, weapons, simulated gambling, loot boxes |

### 4. App Privacy

Distribution > App Privacy. One answer: **"No, we do not collect data from this app."** That ends
the questionnaire. Paste the privacy policy URL. Then press **Publish** — it is a separate step and
an unpublished label blocks submission.

### 5. App Information

Distribution > App Information.

- **Primary Category** — undecided, and it affects discovery more than anything else you will type.
  My recommendation is **Travel**, with **Education** secondary: people looking for this app are
  planning a trip, and Travel is a less crowded chart than Education.
- **Content Rights** — answer **Yes**, third-party content with rights held. The 201 flag PDFs are
  MIT and the country metadata is ODbL, and `Settings > Legal > Acknowledgements` already discharges
  both. Do not put that attribution in the description.

### 6. Pricing and Availability

- **Price: Free.** A free app still needs a price schedule set explicitly.
- **Availability: keep all 175 storefronts, EU included.** DECIDED 6 Aug 2026.

  The DSA declaration went in as **"I'm a trader under the DSA"**, which is the correct answer once
  the app sells something, and it verified to **Active** on 6 August. Being a trader means the
  contact details on file are published on the App Store product page in all 27 EU countries, and
  the address on file is the home address at 1357 Third Ave, Trail.

  Brad's call, made knowingly: leave it. The alternatives were a P.O. Box in Trail at roughly
  100 to 200 dollars a year plus a re-verification cycle, or dropping 27 storefronts including
  Germany, France, Italy, Spain and the Netherlands. Neither is worth it for this app.

  Not a one-way door: the DSA contact details can be edited later, at the cost of another
  verification cycle. Revisit only if the address genuinely becomes a problem.
- Untick **Apple Vision Pro** — App Store Connect already says version 1.0 is not compatible.
- Decide on **Apple Silicon Mac**, currently ticked.

### 7. The in-app purchase

Distribution > In-App Purchases > Etiqo Full Unlock. Blocked on the Paid Apps Agreement for the
price, but these can be done now:

- **App Store Localization** — Display Name `Etiqo Full Course`, Description
  `Every unit of every language course, including courses added later.`
  It says "course", not "language", deliberately: the picker lists 119 languages and only 21 are
  authored courses, so "every language" would promise 119 courses that do not exist (2.3.1).
- **Review notes** — text in `Research/STORE-COPY.md`.
- **Tax Category** — leave as "Match to parent app".
- **Family Sharing** — leave OFF, as decided. It can be turned on later and never off again.
- **Price** — blocked. The page says outright that a Paid Application agreement is required.
- **Review screenshot** — needs the paywall with a real price, so it follows the price.

---

## STILL BLOCKED ON APPLE

| Thing | Status as of 5 Aug 2026 |
|---|---|
| Paid Apps Agreement | **Pending User Info** |
| Bank account | Bank of Nova Scotia (9785), **Processing** |
| Canadian GST/HST Form 506 | **Missing Tax Info** |
| Royalty currency USD → CAD | Banking locked while updates process |
| Digital Services Act | **In Review** |
| U.S. W-8BEN | **Active** |

Once the agreement flips to Active: enrol in the **Small Business Program** (15% instead of 30%, so
9.34 per sale instead of 7.69 — Apple does not enrol you automatically), set the price, capture the
IAP review screenshot, then buy and restore once in sandbox on TestFlight.

---

## The one thing still unproven

A real purchase and a real restore against Apple's servers. The gate, the lock states, the copy and
the no-price fallback are all verified on device, and the local StoreKit configuration is now wired
to a checked-in scheme so it can be exercised. But a live transaction cannot happen until the
agreement is Active, and **restore is the only recovery path a customer has**, because the app holds
no account and no server. It is the single most important thing to test before release, and it must
be tested on a device, after deleting and reinstalling.
