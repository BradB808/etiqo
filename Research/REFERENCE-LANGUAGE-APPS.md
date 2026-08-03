# Reference: how a mature language app structures its exercises

Observed directly from Duolingo's iOS screens on Mobbin (547 screens, accessed 2 August 2026
through a logged-in session). These are **patterns to learn from, not artwork to copy**. Etiqo has
its own identity: stamps, ink, paper, travel. Nothing here should arrive as a cartoon mascot or a
green owl, and none of Duolingo's motion should be reproduced literally.

Read this alongside `GAME-V2.md`. Where the two disagree, `GAME-V2.md` wins.

---

## 1. The exercise anatomy that repeats across every type

Every graded screen has the same four bands, top to bottom:

1. **Header.** Close X on the left, then a single progress bar for the lesson. Above the bar, when
   a run is going, a small caps label: `3 IN A ROW`, `17 IN A ROW`. The combo lives in the header,
   not in a floating badge.
2. **The prompt**, with a task title above it in plain sentence case: "Fill in the blank",
   "Complete the sentence", "Translate this sentence".
3. **The answer surface**: option rows, a word bank, or a tile tray.
4. **A single primary action pinned to the bottom**: `CHECK`, disabled and grey until an answer
   exists, then filled and bright. It becomes `CONTINUE` after grading.

**The lesson from this for Etiqo:** the layout is identical between exercise types, so only the
middle band changes. That is why it never feels like a different screen each question. Etiqo's
player already does this; keep it.

### Difficulty is labelled, not hidden

Chips above the prompt mark the stakes: `NEW WORD` (purple), `HARD EXERCISE` (red). The progress
bar itself turns orange for a harder run.

**Worth stealing:** telling the learner *why* a question is harder makes a hard question feel
earned rather than unfair. Etiqo has strength data per word, so it can label honestly:
"you've held this three weeks", "first time".

---

## 2. The two grammar exercises, in three states each

These are the closest match to what Etiqo is being asked to add, and both are buildable from data
Etiqo already ships.

### Fill in the blank

- Sentence shown with a blank rule where the word goes: *Il prend une bouteille de ______ .*
- **Every word in the prompt carries a dotted underline**, meaning tap it for its meaning. That is
  a hint system built into the prompt itself rather than a separate button.
- Three full-width option rows below, in a plain list rather than a 2x2 grid.
- **State 1, untouched:** options plain, `CHECK` grey and disabled.
- **State 2, selected:** the chosen row gets a tinted fill and a coloured border, `CHECK` goes live.
- **State 3, graded:** the row turns solid green, and a banner rises from the bottom reading
  **"Great job!"** with **"Meaning:"** and the full translation of the sentence.

**The detail that matters most:** the full meaning is revealed *after* answering, not before. The
question is answerable from grammar alone; the translation is the reward and the teaching moment.
Etiqo should do exactly this with a phrase's `context` line.

### Complete the sentence

- The blank sits **inline in the sentence**, on a short underline: *Tu veux un verre d' ____ ?*
- A word bank of four chips below.
- Tapping a chip **moves it up into the blank** and leaves a grey ghost of its shape behind in the
  bank, so the tray never reflows and you can see what you have used.
- An illustration gives a semantic cue (a glass of water for *eau*).

**Worth stealing:** the ghost placeholder. Etiqo's tile assembly currently removes the tile, which
makes the tray jump. Leaving a hole is calmer and makes undo obvious.

### Translate this sentence, two variants

- **Easy variant:** answer area is a set of plain ruled lines, tiles are tapped from a bank below.
- **Hard variant:** answer area is a set of **empty rounded slots**, which reads as more demanding
  because the shape of the answer is visible before you start.

Same exercise, two difficulty presentations. Cheap to build, and it makes escalating demand
*visible*, which is exactly the gap the owner identified in Etiqo.

---

## 3. Placement, which Etiqo currently under-uses

The flow is five screens and it is worth matching the shape of:

1. **Pick a language**, flags in a list.
2. **"How much French do you know?"** with a five-rung ladder, each rung a plain sentence with a
   signal-bar icon:
   - I'm new to French
   - I know some common words
   - I can have basic conversations
   - I can talk about various topics
   - I can discuss most topics in detail
3. **"Why are you learning French?"** multi-select: just for fun, boost my career, spend time
   productively, connect with people, **prepare for travel**, support my education.
4. **"Where would you like to start?"** Start from scratch, or **Find my level** (marked
   RECOMMENDED), which runs a placement test.
5. **"Course building…"** interstitial, then "Since you know a few words, let's start at Score 10!"

**For Etiqo:** three buttons is thin next to a five-rung ladder written in plain language.
And note that "prepare for travel" is one of Duolingo's six motivations. It is Etiqo's *entire*
premise, which is worth saying out loud on that screen rather than burying.

---

## 4. Motion and reward, described rather than copied

- Correct answer: a banner rises from the bottom edge, green, with a check glyph, a short praise
  word, and the meaning. The primary button changes colour in place rather than moving.
- The `N IN A ROW` label appears in the header only once a run exists, and disappears when broken.
- Lesson end: a full-bleed celebration screen, big two-line headline ("Perfect lesson!"), confetti
  behind, then a stats screen.
- Speaking exercises reveal the answer with a coloured underline drawn under each word.

**Etiqo's translation of all this should be ink, not confetti.** The obvious language: a stamp
pressing down and lifting, ink soaking into paper, a nib underlining a correct word, a page
turning between exercises, the route drawing itself like a line inked onto a map. The passport
already established that vocabulary and the game should inherit it, not invent a second one.

Every one of these needs a Reduce Motion path.

---

## 5. What to deliberately not take

- **The character cast.** Duolingo's illustrations carry enormous brand weight and are the single
  most imitated thing about it. Copying them would make Etiqo look derivative and would clash with
  the passport, which is the actual brand.
- **The heart economy.** Hearts exist to sell heart refills. Etiqo has no IAP and no reason for an
  artificial fail state that punishes practice.
- **Streak panic.** The loss-aversion pressure, the "don't lose your streak" copy, the guilt push
  notifications. Etiqo's notification rules already refuse this deliberately.
- **The upsell interleaved into onboarding.** Two of the five onboarding screens observed were
  subscription pitches.

---

## 6. The single most useful takeaway

Duolingo's exercises are not individually clever. Almost every one is four options and a tap. What
makes it work is **the same skeleton every time, with the middle band swapped, and difficulty made
visible in the chrome**: a chip that says HARD, a bar that turns orange, an answer area that
changes from ruled lines to empty slots.

Etiqo's problem is not that its exercises are too simple. It is that a learner cannot tell when a
question is meant to be hard, and the generator hands them a free one straight after teaching the
answer. Fix the escalation and make it visible, and the existing exercise kinds carry far more
weight than they do now.

---

## 7. The pedagogy underneath the fun, which is the easy thing to miss

Looking back over the observed screens with the owner's "it has to actually teach, in the right
order" requirement in mind, the thing worth copying is not any single exercise. It is how
**conservative** the teaching order is:

- A word appears first inside a **prompt you are not being graded on**, with its meaning visible,
  before it is ever the thing you have to produce.
- The word bank in a sentence exercise contains **only words the course has already introduced**.
  You are choosing between known things, which is why the question is about grammar rather than
  vocabulary.
- The full sentence meaning is revealed **after** the answer, as the teaching payoff, so the
  question stays answerable without it.
- Difficulty escalates by changing the *presentation* of a known item, ruled lines becoming empty
  slots, not by introducing an unknown one.

The fun lives entirely in pace, motion, feedback and visible progress. **None of it comes from
asking a question the learner was never prepared for.** That is the model to follow: Etiqo's route
should be defensible as a curriculum first, and then made to feel quick and rewarding on top.
