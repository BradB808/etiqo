# Cultra Country Content Schema — CONTRACT (follow exactly)

You are writing content for **Cultra**, an iOS app that teaches travellers the cultural rules and
norms of a country. Content must be **practical, specific, and immediately actionable** — the kind of
thing that stops a visitor from embarrassing themselves or causing offence.

## Where to write

One file per country: `/Users/bradb/Coding/Cultra/Research/countries/<id>.json` where `<id>` is the
lowercase ISO alpha-2 code (e.g. `jp.json`, `br.json`).

Country metadata (official name, capital, languages, currency) is in
`/Users/bradb/Coding/Cultra/Research/manifest.json` — read it, don't guess. Do NOT repeat those
fields in your output; they get merged in automatically. Your job is the *cultural* content only.

## Writing rules (these matter more than the schema)

1. **Specific over generic.** "Remove your shoes before stepping onto the raised wooden floor of a
   home, ryokan, or temple — the step up is the boundary" ✅.
   "Be respectful of local customs" ❌ — that is worthless filler and will be rejected.
2. **Every country gets country-specific content.** If a rule would read identically for 40
   countries, it is wrong. Find what is *distinctive* here. Even for small or less-documented
   countries there are real specifics: greeting words, meal timing, religious observance, gestures,
   dress expectations, how buses work, what offends.
3. **Respectful, never demeaning.** Describe norms as a knowledgeable local friend would — warm,
   factual, non-judgemental. Never exoticise, stereotype, or moralise about a culture. Present
   variation honestly ("in rural areas… in Casablanca…") rather than flattening a whole nation.
4. **Accuracy.** Rely on solid knowledge. If genuinely unsure about a specific claim, use WebSearch
   to check it (limit ~2 searches per country) or write a claim you *are* confident in instead.
   Never invent a phrase, a word, or a law.
5. **Native script + romanisation must be real.** If you cannot write the native script accurately,
   use the Latin-script form for both fields rather than inventing characters.
6. **Legal/safety items are flagged honestly.** Where something is actually illegal (alcohol, drugs,
   public affection, photography of military sites, LGBTQ+ status), say so plainly and factually,
   with severity `essential`. Travellers need the truth, delivered without editorialising.
7. **Tone:** second person, present tense, confident, warm, a little witty in `funFacts` and
   `tagline`. No emoji inside body text (emoji only where the schema explicitly asks).

## The 8 module categories (use these exact ids, all 8, in this order)

| id | Covers |
|---|---|
| `greetings` | Greetings, handshakes/bows/kisses, names & titles, small talk, introductions |
| `dining` | Table manners, eating utensils/hands, meal times, drinking, paying the bill, toasts |
| `giftsHospitality` | Visiting homes, shoes, gifts to bring/avoid, host/guest duties, refusing politely |
| `communication` | Directness vs indirectness, silence, volume, humour, eye contact, "no", personal questions |
| `dressAppearance` | Everyday dress codes, religious sites, beaches, business dress, grooming norms |
| `businessWork` | Meetings, punctuality, cards, hierarchy, negotiation, email/WhatsApp norms, working hours |
| `publicLife` | Queues, public transport, driving, tipping in practice, photography, noise, personal space |
| `beliefsTaboos` | Religion & observance, sensitive history/politics, gestures, laws, hard don'ts |

## JSON shape

```jsonc
{
  "id": "jp",
  "tagline": "Harmony first — read the room before you speak",   // <= 60 chars, memorable, no period
  "overview": "...",              // 2–3 sentences orienting a first-time visitor to the core cultural logic
  "cultureProfile": {             // integers 1–5, calibrated honestly against a global average of 3
    "formality": 5,               // 1 = very casual, 5 = highly formal
    "punctuality": 5,             // 1 = time is fluid, 5 = to the minute
    "directness": 2,              // 1 = highly indirect, 5 = very blunt
    "personalSpace": 4,           // 1 = close contact normal, 5 = large bubble expected
    "hierarchy": 5,               // 1 = flat/egalitarian, 5 = strongly age/rank based
    "expressiveness": 2           // 1 = reserved, 5 = highly animated
  },
  "greeting": {
    "native": "こんにちは", "roman": "Konnichiwa", "english": "Hello",
    "note": "..."                 // 1 sentence on the physical greeting that goes with it
  },
  "modules": [                    // exactly 8, in the table order above
    {
      "category": "greetings",
      "intro": "...",             // 1–2 sentences framing this area for this country
      "rules": [
        {
          "title": "...",         // <= 48 chars, punchy, imperative or noun phrase
          "body": "...",          // 2–3 sentences. Concrete. Says what to actually DO and why it matters here.
          "severity": "essential",// "essential" = causes real offence/legal trouble | "important" = clearly marks you as rude/clueless | "good-to-know" = polish
          "do": "...",            // <= 90 chars, one concrete action
          "dont": "..."           // <= 90 chars, one concrete mistake to avoid
        }
        // DEEP tier: 5 rules per module. CORE tier: 3 rules per module.
      ]
    }
    // ... 8 modules total
  ],
  "quiz": [
    {
      "q": "...",                 // scenario-style where possible: "You're handed a business card in Tokyo. What do you do?"
      "options": ["...", "...", "...", "..."],   // exactly 4, all plausible, similar length, only one right
      "answer": 0,                // index 0–3 of the correct option
      "explain": "...",           // 1–2 sentences, teaches the why — shown after answering
      "difficulty": 1,            // 1 easy, 2 medium, 3 hard
      "category": "greetings"     // must be one of the 8 module ids
    }
    // DEEP tier: 16 questions. CORE tier: 10 questions.
    // Spread across all 8 categories and across difficulties. Vary the correct-answer index.
  ],
  "phrases": [
    { "native": "ありがとうございます", "roman": "Arigatou gozaimasu", "english": "Thank you (polite)",
      "context": "..." }          // <= 70 chars: when/why you'd say it
    // DEEP: 8. CORE: 6. Must include hello, thank you, please/excuse me, sorry, goodbye at minimum.
  ],
  "etiquetteChecklist": [         // DEEP: 8. CORE: 6. Single-line packable takeaways, <= 80 chars each.
    "Carry cash — many great restaurants still don't take cards"
  ],
  "taboos": [
    { "title": "...",             // <= 48 chars
      "why": "..." }              // 1–2 sentences on the real consequence
    // DEEP: 6. CORE: 4.
  ],
  "gestures": [
    { "gesture": "...",           // e.g. "Thumbs up"
      "meaning": "...",           // what it reads as HERE
      "warning": true }           // true if it's offensive/risky, false if it's just useful to know
    // DEEP: 5. CORE: 3.
  ],
  "funFacts": [                   // DEEP: 6. CORE: 4. Genuinely surprising, one sentence, delightful not trivia-dump.
    "Japan has more vending machines per person than any country on earth — about one for every 30 people."
  ],
  "tipping": {
    "summary": "...",             // <= 100 chars, the headline rule
    "restaurant": "...", "taxi": "...", "hotel": "...", "cafeBar": "..."   // <= 60 chars each, concrete ("10% if no service charge")
  },
  "bestPhrase": "..."             // the single most useful thing to memorise, in the local language, with meaning in parens
}
```

## Hard requirements — output is validated and rejected on failure

- Valid JSON. UTF-8. No trailing commas. No comments. No markdown fences around it.
- `id` matches the filename.
- Exactly 8 modules, exact category ids, exact order.
- Rule/quiz/phrase counts match the tier (`tier` field is in manifest.json).
- `answer` is a valid index into a 4-item `options` array.
- Every quiz `category` is one of the 8 module ids.
- Every `severity` is exactly `essential`, `important`, or `good-to-know`.
- No two rules in the same country repeat the same advice.

Do NOT include `id` fields on rules/quizzes — they are generated automatically.
