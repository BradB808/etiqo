# Learn: what it is now, and what the owner wants it to become

Written 3 August 2026, when the deep-course rebuild was deliberately deferred. Nothing here is
built. This exists so the decision and its reasoning survive.

---

## The decision

Build the deep courses **later**. Keep the current Learn design for now, plus the bug fixes, plus
alphabet-first for every language.

## The two products, and why they must stay separate

This is the owner's own framing and it is the most important line in this document:

> "Leave the 50 words to know when someone clicks on a country card in Explore. The Learn should be
> different. Learn is learning the language."

1. **Explore, the phrasebook.** `Etiqo/Resources/lexicons.json`, 119 languages x 50 words, plus
   `scripts.json` and each country's 8 phrases. What a traveller needs on arrival. **This is
   finished and should not be touched by the course work.**
2. **Learn, the course.** Today it is *derived* from the same 50 words, which is exactly why it is
   shallow. The rebuild gives it **its own content source** and stops sharing.

## The target, in the owner's words

> "I want this for Learn: Duolingo's Spanish tree is several thousand words, hundreds of grammar
> points, and tens of thousands of authored sentences."
>
> "I really want people to be able to learn the language using the Learn via our app, use learning
> techniques like spaced repetition and everything, but make sure to follow our linear learning
> rule. And when they start a new language I want some cool animation that's fun and gets them
> excited to start the language, and then asks them where to start."

## The honest constraint, which is why this was deferred

**The bottleneck is verification, not generation.** Ten thousand Spanish sentences can be produced
quickly and cannot be vouched for. A wrong conjugation shipped to someone about to speak to a
stranger is the same failure this project has already refused twice: once for the writing systems,
once for the low-resource lexicons. The rule there was verify or omit, and it has to hold here.

So the realistic shape is **a first tranche of languages authored properly**, not 119 at once.
Everything else stays at traveller depth, clearly labelled as essentials rather than pretending to
be a course.

## What the rebuild has to contain

- **CEFR spine.** A1, A2, B1 and up, so placement has something real to place against, and so
  "finished" means something.
- **Its own schema**, `Etiqo/Resources/courses/<code>.json`: vocabulary with part of speech and
  gender or class, grammar points with explanation and examples, and **authored sentences that
  declare which words and grammar they depend on**, so the curriculum gate can verify them.
- **Real lesson types**: sentence translation both ways, word bank construction, fill the gap,
  conjugation and inflection practice, a new-grammar teaching card.
- **Spaced repetition across the whole course**, extending the existing decay model
  (`recall = exp(-days / strength)`, ladder 10 to 180 days) from words to grammar and sentences.
- **Placement that actually places.** Adaptive, converging, unlocks everything below the result.
  Today choosing "I know a few words" still serves absolute beginner content, which is what made
  the owner notice the problem.
- **The start-a-language moment**: a short exciting sequence when a course is first opened, then
  the "where to start" question. Etiqo's identity is stamps, ink, paper, travel and flags, so the
  motion comes from there rather than from confetti.

## The rules that carry over and must not be weakened

- **Linear learning.** No graded exercise may reference a word, character, grammar point or
  sentence not already taught, as answer *or* distractor. Enforced by `Course.curriculum(at:)` and
  checked by `GameSelfTest`. The owner has caught this failing twice by playing; it is the rule he
  cares about most.
- **Alphabet first**, every language, including Latin-script ones. Being done now, not deferred.
- **No circular exercises.** No prompt may equal its answer.

## Known content bugs the rebuild must clear

Measured, not guessed:

- **The English lexicon is 100% circular.** All 50 words have `native` identical to `english`, so
  every question in that course is "what does *ten* mean?" with the answer "ten". An English course
  inside an English-language app should not be offered at all.
- **Jamaican Patois 26 circular words, Belizean Creole 7, Bislama 6.** These are English-lexified
  creoles where many words genuinely are the English word, so they need a different exercise
  strategy rather than a data fix.

## Where to start when this resumes

Design the schema first and write it to `Research/COURSES.md`, then author one language at A1 end
to end and play it before scaling. The architecture is worth more than the first ten thousand
sentences, and a schema that cannot express a language's grammar is expensive to discover late.
