# App Store Connect submission sheet

Everything you have to type into App Store Connect, with the answer already decided. Values here
match what ships inside the app in `Etiqo/Resources/privacy-policy.md` and `terms-of-use.md`.

Not legal advice. A qualified lawyer should read the two documents before you submit.

---

## Identity

| Field | Value |
|---|---|
| Developer / legal entity | Brad Brunton (individual, sole proprietor) |
| Contact address | Trail, British Columbia, Canada |
| Support and privacy email | sakaclothing.customerservice@gmail.com |
| Effective date on both documents | 1 August 2026 |
| Governing law | Province of British Columbia, and the federal laws of Canada applicable in it |
| Courts | British Columbia |
| Bundle ID | com.etiqo.app |

---

## Age rating: target 13+

### Answers to give in the questionnaire

Answer **None** to everything except the row below.

| Question | Answer |
|---|---|
| Cartoon or Fantasy Violence | None |
| Realistic Violence | None |
| Prolonged Graphic or Sadistic Realistic Violence | None |
| Profanity or Crude Humor | None |
| Mature/Suggestive Themes | None |
| Horror/Fear Themes | None |
| Sexual Content or Nudity | None |
| Graphic Sexual Content and Nudity | None |
| Medical/Treatment Information | None |
| Gambling | None |
| Contests | None |
| **Alcohol, Tobacco, or Drug Use or References** | **Infrequent/Mild** |
| Unrestricted Web Access | No |
| Made for Kids / Kids Category | **No** |

Also answer **No** to the in-app-purchase, advertising and user-generated-content questions.
Etiqo has none of them.

### The one answer that carries risk, stated plainly

The "Alcohol, Tobacco, or Drug Use or References" descriptor has **no 16+ rung**. Infrequent/Mild
produces 13+; Frequent/Intense produces 18+. There is nothing in between.

Measured against the actual content: substantive alcohol, tobacco or drug references appear in
**100% of country files, median 8 sentences each**, roughly 1,600 across the library. On raw
frequency that is closer to Frequent than Infrequent, and mis-rating is a **Guideline 2.3.6**
matter, so a reviewer could push back.

**The position to take if challenged**, and it is a real one: the descriptor is aimed at *use and
depiction*. Etiqo never depicts, glamorises or encourages use. Every reference is cautionary and
legal in nature, of the form "possession carries up to five years here" or "drinking in public is
an offence in this emirate". Removing it would make the app less safe for a traveller, which is
the opposite of what an age rating is for.

**If a reviewer rejects on this, do not argue twice.** Either accept 18+ or ask App Review
directly, through Contact Us in App Store Connect, before resubmitting. An 18+ rating would badly
hurt a travel app, so it is worth one polite pre-submission question rather than a rejection on
the record.

### Why 13+ does not create COPPA exposure

COPPA attaches to an operator of an online service that is **directed to children under 13**, or
that has **actual knowledge** it is collecting personal information from a child under 13, and
that **collects personal information**. Etiqo fails the collection limb outright:

- No network code. No requests, ever.
- No server, account, sign-in, email address or password.
- No analytics, no crash reporting, no advertising, no third-party SDKs.
- No IDFA, no tracking, no App Tracking Transparency prompt.
- No location, camera, microphone, contacts, photos, health data or notifications.

With nothing collected from anyone, there is nothing to collect from a child. Rating 13+ and
staying out of the Kids Category also settles the "directed to children" limb. The privacy policy
now says all of this explicitly under **Children**, which is where a regulator or reviewer looks
first.

The exposure to actually avoid is not the rating. It is adding an SDK later. The moment an
analytics or ads SDK goes in, this whole section stops being true.

---

## App Privacy "nutrition label"

**Data Not Collected**, every category. Apple defines "collect" as transmitting data off the
device. Etiqo transmits nothing, so nothing is collected under Apple's own definition.

`Etiqo/PrivacyInfo.xcprivacy` ships with the app declaring no tracking and no collected data.

---

## Privacy policy URL

Guideline 5.1.1(i) needs the policy at a **publicly reachable URL**, not only inside the app.
GitHub Pages off this repository is free and sufficient. Publish
`Etiqo/Resources/privacy-policy.md` and keep the hosted copy in sync with each release, since the
in-app copy travels with the binary and the two can drift.

---

## Territory availability

If you do not want to deal with EU obligations, the way to do that is to **deselect the EU
countries in App Store Connect availability**. Removing sentences from the privacy policy does not
change which law applies; distribution does.

Worth knowing before you decide: with zero data collection there is very little EU burden to avoid
in the first place. The Digital Services Act trader-identity requirement is the main one, and it
wants a full street address rather than a city, which is the actual reason to exclude the EU while
you are working from a home address.

---

## Before you tap Submit

- [ ] A qualified lawyer has read `privacy-policy.md` and `terms-of-use.md`
- [ ] Privacy policy is live at a public URL, and that URL is in App Store Connect
- [ ] Age rating questionnaire answered as above, Kids Category off
- [ ] App Privacy set to Data Not Collected across the board
- [ ] Territory availability chosen
- [ ] Export compliance: already declared in the project, `ITSAppUsesNonExemptEncryption = NO`
- [ ] Screenshots and description do not promise legal or safety advice
