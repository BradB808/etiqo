# Etiqo: every text field on the App Store listing

Written 5 August 2026. Every figure here was counted from the shipped bundle, not estimated:
200 countries, 5,520 rules, 2,270 quiz questions, 1,290 phrases, 21 authored language courses,
119 languages with traveller essentials.

Character limits marked **(console)** were read off the live field. Counts below each block are
exact and include spaces.

Two rules the copy obeys throughout, both of which are rejection grounds:
- **No legal or safety promise.** Guideline 1.1.6 says outright that "for entertainment purposes"
  does not save an app from a false claim, so the description never says Etiqo will keep anyone
  out of trouble.
- **Metadata is held to 4+ even though the app is rated 13+** (guideline 2.3.8). Nothing here
  mentions drugs, arrest, executions or LGBTQ+ criminalisation, though the app itself covers all
  four, carefully.

Attribution for the flag set (MIT) and the country metadata (ODbL) belongs in Settings >
Acknowledgements, which already carries it, and must **not** go in the description.

---

## Subtitle — limit 30 (console)

```
Travel etiquette and language
```
**29 characters.** Carries the two search terms the name cannot ("etiquette", "language") and
implies no child audience, which 2.3.8 reserves.

---

## Promotional text — limit 170 (console)

The only field editable without shipping a new version, so it is where "21 courses" lives. A count
in the description would go stale and need a release to fix.

```
Twenty-one full language courses, traveller essentials in 119 languages, and the etiquette of 200 countries. New courses arrive free for anyone who has unlocked Etiqo.
```
**166 characters.**

---

## Description — limit 4,000 (console)

```
Etiqo teaches you how to behave somewhere you have never been.

Two hundred countries, each one covering the greetings, the table, dress, gestures, money and the
local rules worth knowing before you arrive. Written as what to expect and what will be expected
of you, never as a claim about a people.

AND THE LANGUAGE TO GO WITH IT

Language courses that build rather than list. Vocabulary, sentences, a grammar pack, and a route
you work through stop by stop. Nothing is ever tested before it has been taught, which sounds
obvious and is the thing most language apps get wrong.

Non-Latin writing systems are taught properly. Start Japanese and hiragana arrives a few characters
at a time, exactly when the words need them, rather than as a wall on day one. The same is true of
Greek, Cyrillic, Arabic, Thai, Hindi, Korean and Chinese.

Twenty-one languages have a full course. All 119 carry traveller essentials, and those are free.

WHAT IS IN IT

- 200 countries, 5,520 rules
- 2,270 quiz questions
- 1,290 phrases, spoken out loud
- 21 language courses, 119 languages in total
- Cultural profiles: formality, punctuality, directness, personal space
- Badges, ranks and a streak, for the days you need a reason

IT WORKS WITH NO SIGNAL

Everything is inside the app. No account, no sign-in, no server, no ads, no tracking, and no
network request of Etiqo's own. It opens on the plane, in the taxi from the airport, and in a
country where your phone has no data. What it knows about your learning stays on your iPhone, and
deleting the app deletes all of it.

HONEST ABOUT WHAT IT IS

Etiqo is educational. It is not legal, safety, immigration or travel advice. Laws and customs
change, they vary within a country, and we can be wrong. Before you rely on anything here for a
real trip, check your government's official guidance and the destination's own sources. The app
says so on the way in, and says it again where it matters.

Cultures are not rulebooks either. Etiqo describes what is commonly expected in a place. It does
not tell you what any individual will do or believe.

PRICING

Free to download. Every country, every rule, every quiz and the traveller essentials in all 119
languages are free, with no purchase of any kind.

The first three units of every language course are free. Unlocking the rest is a single purchase,
made once. Not a subscription, nothing to cancel, nothing to expire, and every course added later
is included.

Made by one person in British Columbia. If something here is out of date or simply wrong, and you
know the place well, please write in. Corrections from people who live somewhere are the most
useful mail we get.
```
**2,388 characters.** Well inside 4,000, and deliberately: the fold on a phone falls after the
first two paragraphs, and nobody taps "more" for padding.

---

## Keywords — limit 100 **bytes** (console)

Comma separated, **no spaces after commas** (a space costs a byte and buys nothing). Never repeat
the app name or the developer name; both are already indexed, and stuffing is a 2.3.7 violation.
"Etiquette" and "language" are in the subtitle, which is also indexed, so they are omitted here.

```
culture,customs,manners,phrasebook,abroad,travel,country,guide,tourist,expat,offline,vocabulary
```
**94 bytes.**

---

## Copyright — limit 200 (console)

Apple adds the © symbol itself, so it must not be typed.

```
2026 Bradley Brunton
```
**20 characters.** The App Store Connect account entity is BRADLEY DOUGLAS BRUNTON; the copyright
string does not have to match the seller name, and this one is the more readable of the two.

---

## Support URL (required)

```
https://bradb808.github.io/etiqo-legal/support.html
```

## Marketing URL (optional)

```
https://bradb808.github.io/etiqo-legal/
```

## Privacy Policy URL (required, on the App Privacy page)

```
https://bradb808.github.io/etiqo-legal/privacy.html
```

All three verified to return HTTP 200 anonymously, with no redirect, no login and no interstitial.

---

## App Review Information

**Sign-in required: UNTICK IT.** It is ticked by default with blank credentials, and leaving it
ticked means Metadata Rejected while a reviewer waits for a login that does not exist. This is the
single most missed item on the list.

| Field | Value |
|---|---|
| First name | Bradley |
| Last name | Brunton |
| Phone | 403 471 5410 |
| Email | sakaclothing.customerservice@gmail.com |

### Notes — limit 4,000 (console)

This is the one chance to pre-empt a 4.2 or a 1.1.6 question before it costs a review cycle.

```
Etiqo is a travel etiquette and language app. It works entirely offline: there is no account, no
server, no analytics and no third-party SDK, and the app makes no network request of its own. The
only network activity is the in-app purchase, which StoreKit handles.

ON MINIMUM FUNCTIONALITY (4.2)
Etiqo is not a wrapper around a document. Alongside the 200 country references there are 2,270
quiz questions, 21 authored language courses with spaced repetition and a curriculum gate that
prevents any item being tested before it has been taught, adaptive placement, 38 badges, 10
traveller ranks, streaks, and full-text search. The Learn tab is a complete language-learning
engine, not a phrasebook viewer.

ON THE CONTENT (1.1.1 and 1.1.6)
The cultural material is written as expectations about behaviour in a place, not as claims about
what a people are like. The app opens with an acknowledgement step stating that these are patterns
rather than people, and that the legal information is educational rather than advice; skipping
onboarding lands on that step rather than past it. Where the app describes laws on alcohol, dress,
religion or relationships, it reports the position and never endorses it, because travellers
genuinely need to know. It repeats "laws change and vary locally, check official guidance" at the
point of reliance, not only on day one.

ON THE IN-APP PURCHASE
One non-consumable, com.etiqo.app.unlock.all. Free to download; every country, rule and quiz is
free, as are traveller essentials in all 119 languages. The first three units of each of the 21
authored language courses are free, and the purchase unlocks the rest permanently. There is no
subscription. Restore is available from the paywall and from Settings, and because the app holds
no account it is the only recovery path, so it has been deliberately made prominent.

ON PRIVACY
App Privacy is declared as Data Not Collected. PrivacyInfo.xcprivacy declares no tracking and no
collected data. Whether the unlock has been purchased is not even stored on the device; the app
reads StoreKit's own records at launch.

No sign-in is required. There is nothing to log in to.
```
**1,973 characters.**

---

## Fields with no text

| Field | Value |
|---|---|
| What's New | Does not exist on a first version |
| Attachment | None |
| Routing App Coverage File | None |
| User Privacy Choices URL | Leave empty, marked optional on screen |

---

## In-App Purchase: App Store Localization

Shown to a customer at the point of purchase, so it must match the paywall word for word. The app's
paywall says "Unlock every course" and "Every course, start to finish".

| Field | Value |
|---|---|
| Display Name | `Etiqo Full Course` |
| Description | `Every unit of every language course, including courses added later.` |

**67 characters** on the description. It says "course", not "language", and that distinction is
load-bearing: the picker lists 119 languages and only 21 are authored courses. Promising "every
language" would promise 119 courses that do not exist, which is guideline 2.3.1.

### IAP review notes

```
One non-consumable unlock, com.etiqo.app.unlock.all. The first three units of each authored
language course are free; this unlocks the remaining units of every course, and every course added
in future. Traveller essentials in all 119 languages are free and are not gated by this purchase.

To reach the paywall: Learn tab, choose any language showing a STANDARD COURSE or CORE COURSE
chip, then tap any unit from 04 onwards on the route. Restore is on the same screen and in
Settings. No account is needed at any point.
```
