# What has to happen before the paywall build goes to TestFlight

Written 4 August 2026. Everything here was read from the live App Store Connect account, not
recalled. Anything unverified is marked `[UNVERIFIED]` rather than stated as fact.

The product itself already exists: **`com.etiqo.app.unlock.all`**, Apple ID `6798006159`,
Non-Consumable, status Prepare for Submission. It matches the app's code byte for byte.

---

## The one correction worth reading first

**TestFlight is not blocked. Buying on TestFlight is.**

A build can be uploaded today and would install and run. The paywall would appear, and the buy
button would be dead with no price, because the product has no price and the agreement is not
Active. That is why the decision was to wait: so the first build installed is one where the
purchase and the restore can actually be exercised.

So the real goal below is not "unblock TestFlight", it is **"unblock sandbox"**, and TestFlight
purchases run against sandbox.

---

## Stage 1: the money chain

Strictly sequential. Each step gates the next. Nobody else can do these.
**All of it lives at appstoreconnect.apple.com > Business > Agreements, Tax, and Banking.**

### 1. U.S. Tax Questionnaire
Tax > U.S. Tax Forms. Currently **Missing Tax Info**.

A Canadian individual is on the **W-8BEN** path: you are certifying you are not a US person, so
Apple withholds nothing on US sales. It asks for a foreign TIN, which for an individual is normally
the **SIN**. An ITIN from the IRS takes weeks, so try the SIN first rather than assuming.

30 to 60 minutes. Apple validates in hours to a few days.

### 2. Canadian GST/HST Form 506
Same page. Currently **Missing Tax Info**.

Wants your GST/HST registration number, or a declaration that you are not registered. Under the
CAD 30,000 small supplier threshold, not registered is usually the answer.

**Ask an accountant.** This is the one step where a specific fact about your situation beats any
general answer, and thirty minutes of their time is cheap against getting it wrong.

15 to 30 minutes.

### 3. Add a bank account
Bank Accounts. Currently shows only an "Add Bank Account" button.

Canadian institution number, transit number, account number. **Blocked until 1 and 2 are approved.**

15 minutes, then 1 to 3 business days.

### 4. Paid Apps Agreement flips to Active
Currently **Pending User Info**, dated 31 Jul 2026 to 29 Jul 2027. That status means Apple is
waiting on you, specifically on the two forms and the bank account.

There is no button. Watch the page. **This is the moment sandbox and TestFlight purchases work.**

---

## Stage 2: what the product still needs, and what it gates

These are on the product page: Distribution > In-App Purchases > Etiqo Full Unlock.

| # | Thing | Needed for sandbox? | Needed to sell? |
|---|---|---|---|
| 5 | **Price.** Add Pricing. The page says outright a Paid Application agreement is required, so this is blocked until step 4 | **Yes** | Yes |
| 6 | **Availability.** Set Up Availability, choose territories. This is where the EU decision lands | `[UNVERIFIED]` probably | Yes |
| 7 | **Tax Category.** Currently "Match to parent app", which is likely right. Another accountant question if unsure | No | Yes |
| 8 | **App Store Localization.** The display name and description a customer sees. Suggested: `Etiqo Full Course` and `Every unit in every language, forever` | `[UNVERIFIED]` | Yes |
| 9 | **Review Screenshot.** Must show the real paywall with the real price, so it cannot be captured until 5 is done | No | Yes |
| 10 | **Family Sharing.** Decided: leave OFF. It can be turned on later and never off | No | No |

**The uncertainty worth naming:** whether the product must reach "Ready to Submit" before it will
load in sandbox, or whether a price alone is enough. Community reports say Ready to Submit is
needed; Apple does not state it plainly. Plan for Ready to Submit, and if it works earlier, good.
`[UNVERIFIED]`

**Do NOT press "Add for Review" yet.** A first in-app purchase must be submitted in the same
submission as an app build, and there is no build attached.

---

## Stage 3: decisions that block nothing but are hard to undo

### 11. Base currency, USD or CAD
Chosen when the price is set. 10.99 sits exactly on a price point rung, but only the base storefront
sees exactly 10.99; Apple derives the other 174. **USD is the recommendation.** Nothing in the app
changes either way, because the price is never hardcoded.

### 12. The EU declaration
The banner sits on the **Business** page: *"To make your content available on the App Store in the
European Union, you need to let us know whether or not you are a trader."*

The Digital Services Act requires app stores to publish verified contact details for anyone
**selling** to EU consumers, so a European buyer can identify who took their money.

The earlier answer, "not a trader", rested on Etiqo being free with no revenue. **A 10.99 unlock
ends that.** Two routes remain:

- **Declare trader.** Your verified name, address, email and phone are published on the App Store
  listing. For a solo developer that means a home address unless you get a **P.O. Box** in Trail,
  which is the usual answer and costs roughly 100 dollars a year. Apple verifies by email, phone
  and a document upload.
- **Drop the EU.** Exclude all 27 EU storefronts under Availability. Home address stays private,
  27 countries are gone. **You still have to make the declaration.** The banner does not go away.

You have said you want to ignore the EU, which is Route C. It is a legitimate choice and it costs
27 countries.

### 13. Small Business Program
Once the agreement is Active: Business > Agreements > App Store Small Business Program.
`[UNVERIFIED]` exact link position.

**The name is misleading and it costs money to misread.** It is not for registered businesses. It
is for any developer under 1 million USD a year, and solo individuals are the main audience. You
enrol as yourself, no company needed.

15 percent instead of 30. On a 10.99 sale that is **9.34 to you instead of 7.69**, about 21 percent
more per sale, permanently. Apple does not enrol you automatically.

---

## What I do, once stage 1 and step 5 are done

Nothing here needs the owner.

- Bump `CURRENT_PROJECT_VERSION` from 3 to 4 in both configurations.
- Confirm the archive does not carry the StoreKit test configuration. `EtiqoProducts.storekit` is a
  Run scheme setting and must not influence a release build; verify rather than assume.
- Archive, export, verify the IPA: build number, light mode forced, `get-task-allow` false, Store
  provisioning profile.
- Upload, and confirm it reaches TestFlight processing.
- Then, on device: buy it, confirm units 4 and up open, delete the app, reinstall, and press
  **Restore**. That last one is the important one. With no account and no server, restore is the
  only recovery path a customer has, and it is the one thing a local `.storekit` file cannot prove.

---

## What does NOT need doing, despite looking like it might

- **App Privacy** does not change. StoreKit purchases are processed by Apple; Etiqo still collects
  nothing, makes no network call of its own, and has no account. The answer stays "Data Not
  Collected".
- **Age rating** does not change because the app now sells something.
- **Export compliance** is already handled: `ITSAppUsesNonExemptEncryption = NO` is in both build
  configurations.
- **A sandbox tester account** is not needed for TestFlight. TestFlight purchases are automatically
  sandbox and free, using the tester's own Apple Account. A sandbox account under Users and Access
  is only needed for debug builds run directly from Xcode.

---

## The order, as a single list

1. U.S. Tax Questionnaire
2. GST/HST Form 506, with an accountant
3. Bank account
4. Wait for Paid Apps Agreement to read Active
5. Enrol in the Small Business Program
6. Decide USD or CAD, then set the price on the product
7. Decide the EU route, then set Availability and make the declaration
8. Tax category, localization, and the review screenshot
9. Tell me, and I build 4, archive, and upload
10. On device: buy, then delete and restore
