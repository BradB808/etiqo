#!/usr/bin/env python3
"""Linter for authored course files, the contract in Research/COURSES.md.

Every authoring agent runs this on its own file before handing it over. The curriculum gate
(COURSES.md section 5) is a property of the file itself, so it is checkable before the app ever
runs, and catching a dangling id here costs a second where catching it by playing costs a session.
The self-test in the app checks the same properties against the built Course: the linter catches
the content, the self-test catches the builder.

Standard library only, deliberately. An authoring agent must be able to run this with nothing
installed.

Character coverage (COURSES.md 5.4) is checked here rather than deferred to runtime, so the linter
reads Etiqo/Resources/scripts.json as well as the course file. It is found beside the course file,
or next to this script, or wherever --scripts says.

Usage:
    python3 Tools/lintcourse.py <course-file.json> [more files...]
    python3 Tools/lintcourse.py --scripts path/to/scripts.json <course-file.json>
    python3 Tools/lintcourse.py --list-checks

Exit code is 0 when no file produced an error. Warnings never fail the run, because some of them
(a creole with many circular words, a unit with no sentences yet) are judgement calls the caller
has to make rather than defects the linter can be sure about.
"""

import argparse
import difflib
import json
import os
import sys
import unicodedata

SCHEMA_VERSION = 1
DEFAULT_CAP = 25

# COURSES.md 3.4: the prologue that teaches every unstaged row runs before the first word, and a
# prologue this long is what teachesScriptRows exists to break up. Ten stops was already the number
# the owner noticed, so this warns a little above that rather than at it.
PROLOGUE_ROW_SOFT_CAP = 12

DEPTHS = ("full", "standard", "core")
DIRECTIONS = ("ltr", "rtl")
CEFR_LADDER = ("A1", "A2", "B1", "B2", "C1", "C2")

# COURSES.md 3.1.
POS_VALUES = (
    "noun", "verb", "adj", "adv", "pron", "prep", "conj", "det", "num",
    "interjection", "particle", "classifier",
)

# The original eight LexCategory cases plus the eleven COURSES.md 6.2 adds. Widening the enum is
# safe because LexCategory is decoded only from lexicons.json and is never persisted, so this list
# is the authored-course vocabulary of topics and nothing else needs to agree with it.
TOPIC_VALUES = (
    "greetings", "survival", "numbers", "directions", "food", "shopping", "time", "emergency",
    "family", "people", "home", "work", "travel", "health", "weather", "colours",
    "verbs", "describing", "smalltalk",
)

# Every check the linter can emit. Report.error and Report.warn refuse an id that is not here, so
# this dict is the authoritative list rather than a comment that drifts.
CHECKS = {
    # File level.
    "E-FILE-READ": "the file could not be opened",
    "E-FILE-JSON": "the file is not valid JSON",
    "E-FILE-SHAPE": "the top level is not a JSON object",
    "E-FILE-DUPLICATE-KEY": "an object repeats a key, so the parser silently drops the first value",

    # Course header, COURSES.md 3.
    "E-META-SCHEMA-VERSION": "schemaVersion is missing or is not 1",
    "E-META-CODE": "code is missing or empty",
    "E-META-LANGUAGE": "language is missing or empty",
    "E-META-DEPTH": "depth is not one of full, standard, core",
    "E-META-CEFR-CEILING": "cefrCeiling is missing or is not a CEFR level",
    "E-META-DIRECTION": "direction is not ltr or rtl",
    "E-META-SECTION-TYPE": "vocab, grammar, sentences or units is missing or is not an array",
    "W-META-NATIVE-NAME": "nativeName is missing or empty",
    "W-META-SCRIPT-IDS": "scriptIds is missing or is not an array",
    "W-META-LATIN-KEY": "latinKey is missing or empty",
    "W-META-PROVENANCE": "provenance is missing or empty",
    "W-META-PROVENANCE-CLAIM": "provenance claims native-reviewed, which COURSES.md 7 forbids",
    "W-META-SCRIPT-ID-UNKNOWN": "a scriptIds entry names no script in scripts.json",
    "E-META-ROMANISED-TYPE": "romanisedUntilTaught is present and is not a boolean",
    "W-CEFR-ABOVE-CEILING": "an item's cefr is above the course cefrCeiling",

    # Vocabulary, COURSES.md 3.1.
    "E-VOCAB-ENTRY-TYPE": "a vocab entry is not a JSON object",
    "E-VOCAB-ID-FORBIDDEN": "a vocab entry carries an id key, which is derived and never authored",
    "E-VOCAB-NATIVE-EMPTY": "native is missing or empty",
    "E-VOCAB-ROMAN-EMPTY": "roman is missing or empty, even repeating native is required",
    "E-VOCAB-ENGLISH-EMPTY": "english is missing or empty",
    "E-VOCAB-KEY-WHITESPACE": "native or english has edge whitespace, which is baked into the id",
    "E-VOCAB-PIPE-IN-KEY": "native or english contains a pipe, which breaks the derived id",
    "E-VOCAB-POS": "pos is missing or not in the allowed set",
    "E-VOCAB-CEFR": "cefr is missing or is not a CEFR level",
    "E-VOCAB-UNIT-MISSING": "unit is missing or empty",
    "E-VOCAB-UNIT-UNRESOLVED": "unit names no unit in units",
    "E-VOCAB-TOPIC": "topic is missing or not an allowed LexCategory",
    "E-VOCAB-GENDER-TYPE": "gender is neither a string nor null",
    "E-VOCAB-FORMS-TYPE": "forms is neither a string to string object nor null",
    "E-VOCAB-DUPLICATE": "two entries derive the same id, native|english",
    "E-VOCAB-NATIVE-DUPLICATE": "two entries in one unit share a written form, so a tile is ambiguous",
    "E-VOCAB-GLOSS-COLLIDE": "two entries in one unit share an english gloss once normalised",
    "W-VOCAB-NATIVE-DUPLICATE": "two entries share a written form in different units",
    "E-VOCAB-CIRCULAR": "english equals native after normalisation, COURSES.md 5.5",
    "E-VOCAB-UNCLAIMED": "no unit lists this word in teachesVocab",
    "E-VOCAB-MULTICLAIM": "more than one unit lists this word in teachesVocab",
    "E-VOCAB-UNIT-MISMATCH": "the claiming unit is not the unit the entry names",

    # Grammar, COURSES.md 3.2.
    "E-GRAMMAR-ENTRY-TYPE": "a grammar entry is not a JSON object",
    "E-GRAMMAR-ID-MISSING": "id is missing or empty",
    "E-GRAMMAR-ID-NOT-DOTTED": "id is not dotted, it has empty or missing segments",
    "E-GRAMMAR-ID-DUPLICATE": "two grammar points share an id",
    "W-GRAMMAR-ID-SHAPE": "id does not read as <code>.g.<cefr>.<slug>",
    "E-GRAMMAR-TITLE-EMPTY": "title is missing or empty",
    "E-GRAMMAR-TEACH-EMPTY": "teach is missing or empty",
    "E-GRAMMAR-EXAMPLES-EMPTY": "examples is missing, not an array, or has no entries",
    "E-GRAMMAR-EXAMPLE-FIELDS": "an example is not an object or has an empty native or english",
    "E-GRAMMAR-CEFR": "cefr is missing or is not a CEFR level",
    "E-GRAMMAR-UNIT-MISSING": "unit is missing or empty",
    "E-GRAMMAR-UNIT-UNRESOLVED": "unit names no unit in units",
    "E-GRAMMAR-FORMS-TYPE": "forms is neither a string to string object nor null",
    "E-GRAMMAR-CONTRASTS-TYPE": "contrasts is not an array of prompt, correct, wrong objects",
    "E-GRAMMAR-REQVOCAB-UNRESOLVED": "a requiresVocab id is malformed or names no word",
    "E-GRAMMAR-REQVOCAB-LATE": "a requiresVocab word is taught after this point's unit",
    "E-GRAMMAR-REQGRAMMAR-UNRESOLVED": "a requiresGrammar id is malformed or names no point",
    "E-GRAMMAR-REQGRAMMAR-LATE": "a requiresGrammar point is taught after this point's unit",
    "E-GRAMMAR-REQGRAMMAR-SELF": "a grammar point requires itself",
    "E-GRAMMAR-UNCLAIMED": "no unit lists this point in teachesGrammar",
    "E-GRAMMAR-MULTICLAIM": "more than one unit lists this point in teachesGrammar",
    "E-GRAMMAR-UNIT-MISMATCH": "the claiming unit is not the unit the entry names",
    "W-GRAMMAR-DIMENSION": "dimension is missing or empty",
    "W-GRAMMAR-PROVENANCE": "source or verifiedBy is missing or empty",

    # Sentences, COURSES.md 3.3.
    "E-SENT-ENTRY-TYPE": "a sentence entry is not a JSON object",
    "E-SENT-ID-MISSING": "id is missing or empty",
    "E-SENT-ID-DUPLICATE": "two sentences share an id",
    "E-SENT-NATIVE-EMPTY": "native is missing or empty",
    "E-SENT-ENGLISH-EMPTY": "english is missing or empty",
    "W-SENT-ROMAN-EMPTY": "roman is missing or empty",
    "E-SENT-TOKENS-EMPTY": "tokens is missing, not an array, or has no entries",
    "E-SENT-TOKEN-EMPTY": "a token is not a string or is blank",
    "E-SENT-TOKENS-MISMATCH": "the tokens do not reconstruct the string they came from",
    "E-SENT-TOKENS-FLAG-TYPE": "tokensAreRomanised is not a boolean",
    "W-SENT-TOKENS-FLAG-MISSING": "tokensAreRomanised is absent, read as false",
    "E-SENT-CEFR": "cefr is missing or is not a CEFR level",
    "E-SENT-UNIT-MISSING": "unit is missing or empty",
    "E-SENT-UNIT-UNRESOLVED": "unit names no unit in units",
    "E-SENT-USESVOCAB-UNRESOLVED": "a usesVocab id is malformed or names no word",
    "E-SENT-USESVOCAB-LATE": "a usesVocab word is taught after this sentence's unit",
    "E-SENT-USESGRAMMAR-UNRESOLVED": "a usesGrammar id is malformed or names no point",
    "E-SENT-USESGRAMMAR-LATE": "a usesGrammar point is taught after this sentence's unit",
    "E-SENT-CLOZE-NOT-IN-TOKENS": "a clozeTargets entry is not one of the tokens",
    "E-SENT-CIRCULAR": "english equals native after normalisation, COURSES.md 5.5",
    "E-SENT-UNCLAIMED": "no unit lists this sentence in its sentences array",
    "E-SENT-MULTICLAIM": "more than one unit lists this sentence",
    "E-SENT-UNIT-MISMATCH": "the claiming unit is not the unit the entry names",
    "W-SENT-LITERAL-REDUNDANT": "literal equals english, so it should be null",
    "W-SENT-PROVENANCE": "source or verifiedBy is missing or empty",

    # Units, COURSES.md 3.4.
    "E-UNIT-ENTRY-TYPE": "a unit entry is not a JSON object",
    "E-UNIT-ID-MISSING": "id is missing or empty",
    "E-UNIT-ID-DUPLICATE": "two units share an id",
    "E-UNIT-CEFR": "cefr is missing or is not a CEFR level",
    "E-UNIT-CEFR-DECREASING": "a unit's cefr is below the unit before it in array order",
    "E-UNIT-TOPIC": "topic is missing or not an allowed LexCategory",
    "E-UNIT-TEACHESVOCAB-UNRESOLVED": "a teachesVocab id is malformed or names no word",
    "E-UNIT-TEACHESGRAMMAR-UNRESOLVED": "a teachesGrammar id is malformed or names no point",
    "E-UNIT-SENTENCES-UNRESOLVED": "a sentences id is malformed or names no sentence",
    "E-UNIT-TEACHESSCRIPTROWS-UNRESOLVED": "a teachesScriptRows id names no row in scripts.json",
    "E-UNIT-TEACHESSCRIPTROWS-MULTICLAIM": "two units open the same script row",
    "W-UNIT-TEACHESSCRIPTROWS-FOREIGN": "a unit opens a row from a script the course does not declare",
    "W-UNIT-TITLE": "title is missing or empty",
    "W-UNIT-GOAL": "goal is missing or empty",
    "W-UNIT-EMPTY": "the unit teaches no vocab and no grammar",

    # Coverage. An untested word is a wasted word.
    "W-COVERAGE-UNIT-NO-SENTENCES": "the unit has no sentences",
    "W-COVERAGE-VOCAB-UNUSED": "no sentence in this unit or a later one uses this word",
    "W-COVERAGE-GRAMMAR-UNUSED": "no sentence in this unit or a later one uses this point",

    # Character coverage, COURSES.md 5.4. です was unshowable and nothing said so.
    "W-SCRIPT-FILE-MISSING": "scripts.json could not be read, so character coverage was not checked",
    "W-SCRIPT-FILE-SHAPE": "a scripts.json row is malformed, so its characters may read as untaught",
    "E-SCRIPT-COVERAGE-LATE": "a character is used before the unit that opens its script row",
    "W-SCRIPT-COVERAGE-LATE": "the same, downgraded because romanisedUntilTaught is true",
    "E-SCRIPT-COVERAGE-UNTAUGHT": "a character is taught by no row this course opens, ever",
    "W-SCRIPT-COVERAGE-UNTAUGHT": "the same, downgraded because romanisedUntilTaught is true",
    "W-SCRIPT-PROLOGUE-UNSTAGED": "the alphabet prologue teaches a long row list no unit stages",
    # Registering a check is what makes it reportable: `Report._add` raises on an id it does not
    # know, so an unregistered check does not degrade, it takes the whole run down. These three
    # only fire on a non Latin course that has not had `stagescript.py` run on it yet, which is
    # every non Latin course at the moment it is first assembled, so the crash landed on exactly
    # the authors who needed the linter most.
    "W-SCRIPT-PROLOGUE-IMPLICIT": "no prologueScriptRows, so character coverage cannot fail",
    "E-PROLOGUE-ROW-UNRESOLVED": "a prologueScriptRows id names no row in scripts.json",
    "E-PROLOGUE-ROW-MULTICLAIM": "a row is taught by both the prologue and a unit",
}


# ---------------------------------------------------------------------------- text normalisation

def nfc(text):
    return unicodedata.normalize("NFC", text)


def without_whitespace(text):
    """NFC form with every whitespace character removed.

    Both join styles in the tokens rule differ only by whitespace, so dropping whitespace on both
    sides accepts "".join and " ".join without having to guess which the author meant.
    """
    return "".join(ch for ch in nfc(text) if not ch.isspace())


def normalised_for_circularity(text):
    """Lowercase, punctuation and whitespace stripped, per COURSES.md 5.5."""
    folded = nfc(text).casefold()
    kept = []
    for ch in folded:
        if ch.isspace():
            continue
        # P is punctuation, Z is separators, C is control and format characters.
        if unicodedata.category(ch)[0] in ("P", "Z", "C"):
            continue
        kept.append(ch)
    return "".join(kept)


def typename(value):
    return {
        type(None): "null", bool: "boolean", int: "number", float: "number",
        str: "string", list: "array", dict: "object",
    }.get(type(value), type(value).__name__)


def suggest(value, allowed):
    """A did-you-mean fragment, so a topic typo costs one run rather than two."""
    if not isinstance(value, str):
        return ""
    near = difflib.get_close_matches(value.lower(), list(allowed), n=1, cutoff=0.7)
    return ", did you mean %s" % near[0] if near else ""


# ------------------------------------------------------------------------------- script catalogue

def is_latin(ch):
    """True for ASCII and for any character Unicode names LATIN, which is what latinBase covers."""
    if ord(ch) < 0x80:
        return True
    try:
        return unicodedata.name(ch).startswith("LATIN ")
    except ValueError:
        return False


def is_gated(ch):
    """True when a character has to have been taught before it may be shown.

    Punctuation, separators, control and format characters, digits, symbols and Latin letters are
    never gated: they are not what a writing system lesson teaches, the zero width joiners inside
    Sinhala and Persian words are invisible, and the Latin alphabet is taught to every course by the
    prologue regardless. Non spacing marks (Mn) are transparent too, because Arabic harakat and
    Hebrew nikud sit on a letter that is itself gated and are stripped by AnswerChecker.normalise
    before grading. Spacing marks (Mc), which change what a Brahmic syllable says, are gated.
    """
    if ch.isspace():
        return False
    category = unicodedata.category(ch)
    if category[0] in ("P", "Z", "C", "N", "S"):
        return False
    if category == "Mn":
        return False
    return not is_latin(ch)


def forms_of(cell):
    """The teachable forms in one scripts.json char cell.

    A cell displays every form of one letter at once, "Α α" and "Σ σ ς" and "Ու ու", so each
    whitespace separated piece is a string the learner has been taught to read.
    """
    return [piece for piece in nfc(cell).split() if piece]


class ScriptCatalog:
    """scripts.json, indexed the two ways the coverage check reads it."""

    def __init__(self, path):
        self.path = path
        self.rows = {}          # row id -> {"script", "label", "forms", "components"}
        self.script_rows = {}   # script id -> [row id] in file order
        self.all_forms = {}     # every form in the file -> [row id], for the diagnostic half
        self.problems = []      # malformed rows, reported once per course

    @property
    def scripts(self):
        return list(self.script_rows)


def read_catalog(path):
    """Returns (catalog, error message). Exactly one of the two is None."""
    try:
        with open(path, "r", encoding="utf-8") as handle:
            data = json.load(handle)
    except (OSError, json.JSONDecodeError) as err:
        return None, "%s could not be read: %s" % (path, err)

    if not isinstance(data, dict) or not isinstance(data.get("scripts"), dict):
        return None, "%s has no scripts object" % path

    catalog = ScriptCatalog(path)
    for script_id, script in data["scripts"].items():
        rows = script.get("rows") if isinstance(script, dict) else None
        catalog.script_rows[script_id] = []
        if not isinstance(rows, list):
            catalog.problems.append("%s has no rows array" % script_id)
            continue
        for i, row in enumerate(rows):
            if not isinstance(row, dict) or not isinstance(row.get("chars"), list):
                catalog.problems.append("%s rows[%d] is not a row object" % (script_id, i))
                continue
            row_id = row.get("id")
            if not isinstance(row_id, str) or not row_id.strip():
                # Minted so the characters still count as taught. A row with no id cannot be
                # staged by a unit, which is the defect, so it is reported rather than swallowed.
                row_id = "%s.#%d" % (script_id, i)
                catalog.problems.append("%s rows[%d] has no id, so no unit can stage it"
                                        % (script_id, i))
            if row_id in catalog.rows:
                catalog.problems.append("row id %r appears twice" % row_id)
                continue

            forms = []
            components = []
            for cell in row["chars"]:
                value = cell.get("c") if isinstance(cell, dict) else None
                if not isinstance(value, str) or not value.strip():
                    catalog.problems.append("%s has a char cell with no c" % row_id)
                    continue
                for form in forms_of(value):
                    forms.append(form)
                    for ch in form:
                        if unicodedata.category(ch) in ("Mn", "Mc"):
                            components.append(ch)

            catalog.rows[row_id] = {
                "script": script_id,
                "label": row.get("label") if isinstance(row.get("label"), str) else "",
                "forms": forms,
                "components": components,
            }
            catalog.script_rows[script_id].append(row_id)
            for form in forms:
                catalog.all_forms.setdefault(form, []).append(row_id)

    return catalog, None


_CATALOG_CACHE = {}


def catalog_for(course_path, override):
    """Find and load scripts.json once per path, so a multi file run reads it once."""
    if override:
        candidates = [override]
    else:
        beside = os.path.join(os.path.dirname(os.path.abspath(course_path)), "scripts.json")
        near_linter = os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir,
                                   "Etiqo", "Resources", "scripts.json")
        candidates = [beside, os.path.normpath(near_linter)]

    for path in candidates:
        if os.path.exists(path):
            if path not in _CATALOG_CACHE:
                _CATALOG_CACHE[path] = read_catalog(path)
            return _CATALOG_CACHE[path]
    return None, "scripts.json was not found at %s" % " or ".join(candidates)


def course_index(catalog, declared):
    """The forms and mark components the declared scripts teach, and the longest form.

    Matching is longest first over strings, not per character, because rows teach strings: きゃ is
    one lesson and ゃ is not a lesson at all, 出口 is taught as a word, and every Brahmic vowel sign
    is shown sitting on a carrier consonant.
    """
    forms = {}
    components = {}
    for script_id in declared:
        for row_id in catalog.script_rows.get(script_id, []):
            row = catalog.rows[row_id]
            for form in row["forms"]:
                forms.setdefault(form, []).append(row_id)
            for ch in row["components"]:
                components.setdefault(ch, []).append(row_id)
    longest = max((len(form) for form in forms), default=1)
    return forms, components, longest


def segment(text, forms, longest):
    """Walk a native string, consuming the longest taught form at each position.

    Yields (piece, row ids) for a taught form and (character, None) for anything unmatched.
    """
    out = []
    i = 0
    size = len(text)
    while i < size:
        matched = False
        for length in range(min(longest, size - i), 0, -1):
            piece = text[i:i + length]
            rows = forms.get(piece)
            if rows:
                out.append((piece, rows))
                i += length
                matched = True
                break
        if not matched:
            out.append((text[i], None))
            i += 1
    return out


# ------------------------------------------------------------------------------------- reporting

class Report:
    def __init__(self, path):
        self.path = path
        self.issues = []          # (severity, check, where, message, sequence)
        self.counts = {}
        self.coverage = []        # per unit rows for the readable report
        self.circular_vocab = 0
        self.circular_sentences = 0
        self.header = ""

    def _add(self, severity, check, where, message):
        if check not in CHECKS:
            # A linter bug, surfaced rather than swallowed.
            raise KeyError("unregistered check id %r" % check)
        self.issues.append((severity, check, where, message, len(self.issues)))

    def error(self, check, where, message):
        self._add("error", check, where, message)

    def warn(self, check, where, message):
        self._add("warning", check, where, message)

    @property
    def error_count(self):
        return sum(1 for issue in self.issues if issue[0] == "error")

    @property
    def warning_count(self):
        return sum(1 for issue in self.issues if issue[0] == "warning")


# ------------------------------------------------------------------------------ small validators

def text_of(container, key):
    """The trimmed string at container[key], or None when it is absent, blank or not a string."""
    value = container.get(key)
    if isinstance(value, str) and value.strip():
        return value
    return None


def check_cefr(rep, container, where, check, required=True):
    """Return the ladder index of container['cefr'], or None."""
    value = container.get("cefr")
    if value is None:
        if required:
            rep.error(check, where, "cefr is missing")
        return None
    if not isinstance(value, str) or value not in CEFR_LADDER:
        rep.error(check, where, "cefr is %r, expected one of %s" % (value, " ".join(CEFR_LADDER)))
        return None
    return CEFR_LADDER.index(value)


def id_list(rep, container, key, where, check):
    """The non empty string ids at container[key]. Anything else is reported under check."""
    raw = container.get(key)
    if raw is None:
        return []
    if not isinstance(raw, list):
        rep.error(check, "%s.%s" % (where, key), "must be an array, found %s" % typename(raw))
        return []
    out = []
    for i, value in enumerate(raw):
        if isinstance(value, str) and value.strip():
            out.append((i, value))
        else:
            rep.error(check, "%s.%s[%d]" % (where, key, i),
                      "must be a non empty id string, found %s" % json.dumps(value, ensure_ascii=False))
    return out


def check_forms(rep, container, where, check):
    forms = container.get("forms")
    if forms is None:
        return
    if not isinstance(forms, dict):
        rep.error(check, where, "forms must be an object or null, found %s" % typename(forms))
        return
    for key, value in forms.items():
        if not isinstance(value, str) or not value.strip():
            rep.error(check, "%s.forms[%s]" % (where, key),
                      "a paradigm cell must be a non empty string, found %s" % typename(value))


# -------------------------------------------------------------------------------- the linter

def lint_file(path, scripts_path=None):
    rep = Report(path)

    try:
        with open(path, "r", encoding="utf-8") as handle:
            raw = handle.read()
    except OSError as err:
        rep.error("E-FILE-READ", path, str(err))
        return rep

    duplicate_keys = []

    def pairs_hook(pairs):
        seen = {}
        repeated = []
        for key, value in pairs:
            if key in seen:
                repeated.append(key)
            seen[key] = value
        if repeated:
            label = seen.get("id") or seen.get("native") or seen.get("code") or "?"
            duplicate_keys.append((repeated, str(label)))
        return seen

    try:
        data = json.loads(raw, object_pairs_hook=pairs_hook)
    except json.JSONDecodeError as err:
        rep.error("E-FILE-JSON", path, "line %d column %d: %s" % (err.lineno, err.colno, err.msg))
        return rep

    for repeated, label in duplicate_keys:
        rep.error("E-FILE-DUPLICATE-KEY", "object near %r" % label,
                  "repeats %s, so the earlier value is lost" % ", ".join(sorted(set(repeated))))

    if not isinstance(data, dict):
        rep.error("E-FILE-SHAPE", path, "found %s" % typename(data))
        return rep

    ceiling = lint_header(rep, data)
    units, unit_index = read_units(rep, data)
    vocab = read_vocab(rep, data, unit_index, ceiling)
    grammar = read_grammar(rep, data, unit_index, ceiling)
    sentences = read_sentences(rep, data, unit_index, ceiling)

    claims = lint_units(rep, units, unit_index, vocab, grammar, sentences)
    lint_gate(rep, grammar, sentences, vocab, claims)
    lint_coverage(rep, units, unit_index, vocab, grammar, sentences, claims)

    catalog, catalog_error = catalog_for(path, scripts_path)
    lint_script_coverage(rep, data, units, vocab, sentences, claims, catalog, catalog_error)

    # Authored counts, not table counts, so a dropped duplicate does not quietly shrink the total.
    rep.counts = {
        key: len(data[key]) if isinstance(data.get(key), list) else 0
        for key in ("vocab", "grammar", "sentences", "units")
    }
    return rep


def lint_header(rep, data):
    """COURSES.md 3. Returns the cefrCeiling ladder index, or None."""
    version = data.get("schemaVersion")
    if version != SCHEMA_VERSION:
        rep.error("E-META-SCHEMA-VERSION", "schemaVersion",
                  "is %s, expected %d" % (json.dumps(version, ensure_ascii=False), SCHEMA_VERSION))

    code = text_of(data, "code")
    if code is None:
        rep.error("E-META-CODE", "code", "is missing or empty")
    if text_of(data, "language") is None:
        rep.error("E-META-LANGUAGE", "language", "is missing or empty")

    depth = data.get("depth")
    if depth not in DEPTHS:
        rep.error("E-META-DEPTH", "depth",
                  "is %s, expected one of %s" % (json.dumps(depth, ensure_ascii=False), " ".join(DEPTHS)))

    ceiling = None
    value = data.get("cefrCeiling")
    if not isinstance(value, str) or value not in CEFR_LADDER:
        rep.error("E-META-CEFR-CEILING", "cefrCeiling",
                  "is %s, expected one of %s" % (json.dumps(value, ensure_ascii=False), " ".join(CEFR_LADDER)))
    else:
        ceiling = CEFR_LADDER.index(value)

    direction = data.get("direction")
    if direction not in DIRECTIONS:
        rep.error("E-META-DIRECTION", "direction",
                  "is %s, expected ltr or rtl" % json.dumps(direction, ensure_ascii=False))

    for key in ("vocab", "grammar", "sentences", "units"):
        if not isinstance(data.get(key), list):
            rep.error("E-META-SECTION-TYPE", key,
                      "must be an array, found %s" % typename(data.get(key)))

    if text_of(data, "nativeName") is None:
        rep.warn("W-META-NATIVE-NAME", "nativeName", "is missing or empty")
    if not isinstance(data.get("scriptIds"), list):
        rep.warn("W-META-SCRIPT-IDS", "scriptIds",
                 "must be an array so the loader can assert it matches countries.json")
    romanised = data.get("romanisedUntilTaught")
    if romanised is not None and not isinstance(romanised, bool):
        rep.error("E-META-ROMANISED-TYPE", "romanisedUntilTaught",
                  "is %s, expected true or false" % json.dumps(romanised, ensure_ascii=False))
    # Only a Latin script language has a Latin variant to name. countries.json gives Japanese a
    # null latinKey and is right to, so warning about it here was inventing a problem.
    scripts_declared = data.get("scriptIds")
    if text_of(data, "latinKey") is None and not (isinstance(scripts_declared, list) and scripts_declared):
        rep.warn("W-META-LATIN-KEY", "latinKey",
                 "is missing, and this course declares no script, so it should name its Latin variant")

    provenance = data.get("provenance")
    if not isinstance(provenance, dict) or not provenance:
        rep.warn("W-META-PROVENANCE", "provenance", "is missing or empty")
    elif "native-reviewed" in json.dumps(provenance, ensure_ascii=False):
        rep.warn("W-META-PROVENANCE-CLAIM", "provenance",
                 "claims native-reviewed, which holds only after a native speaker has reviewed it")

    rep.header = "code=%s language=%s depth=%s ceiling=%s direction=%s" % (
        code or "?", data.get("language") or "?", depth or "?",
        data.get("cefrCeiling") or "?", direction or "?")
    return ceiling


def read_units(rep, data):
    """Returns the unit rows in array order and an id to array position map."""
    raw = data.get("units")
    if not isinstance(raw, list):
        return [], {}

    units = []
    unit_index = {}
    previous_rank = None
    previous_id = None

    for i, entry in enumerate(raw):
        where = "units[%d]" % i
        if not isinstance(entry, dict):
            rep.error("E-UNIT-ENTRY-TYPE", where, "found %s" % typename(entry))
            continue

        uid = text_of(entry, "id")
        if uid is None:
            rep.error("E-UNIT-ID-MISSING", where, "id is missing or empty")
        elif uid in unit_index:
            rep.error("E-UNIT-ID-DUPLICATE", where,
                      "id %r is already used by units[%d]" % (uid, unit_index[uid]))
            uid = None
        else:
            unit_index[uid] = i

        rank = check_cefr(rep, entry, where, "E-UNIT-CEFR")
        if rank is not None and previous_rank is not None and rank < previous_rank:
            rep.error("E-UNIT-CEFR-DECREASING", where,
                      "cefr %s sits after %s in %s, units may not go backwards"
                      % (entry.get("cefr"), CEFR_LADDER[previous_rank], previous_id))
        if rank is not None:
            previous_rank = rank
            previous_id = uid or where

        topic = entry.get("topic")
        if not isinstance(topic, str) or topic not in TOPIC_VALUES:
            rep.error("E-UNIT-TOPIC", where, "topic is %s%s"
                      % (json.dumps(topic, ensure_ascii=False), suggest(topic, TOPIC_VALUES)))

        if text_of(entry, "title") is None:
            rep.warn("W-UNIT-TITLE", where, "title is missing or empty")
        if text_of(entry, "goal") is None:
            rep.warn("W-UNIT-GOAL", where, "goal is missing or empty")

        units.append({"index": i, "id": uid, "where": where, "raw": entry,
                      "cefr": entry.get("cefr") if rank is not None else None})

    return units, unit_index


def read_vocab(rep, data, unit_index, ceiling):
    """Returns an ordered dict of derived id to vocab row."""
    raw = data.get("vocab")
    if not isinstance(raw, list):
        return {}

    vocab = {}
    for i, entry in enumerate(raw):
        where = "vocab[%d]" % i
        if not isinstance(entry, dict):
            rep.error("E-VOCAB-ENTRY-TYPE", where, "found %s" % typename(entry))
            continue

        if "id" in entry:
            rep.error("E-VOCAB-ID-FORBIDDEN", where,
                      "ids are derived as native|english, so authoring one lets it drift")

        native = text_of(entry, "native")
        english = text_of(entry, "english")
        roman = text_of(entry, "roman")
        if native is None:
            rep.error("E-VOCAB-NATIVE-EMPTY", where, "native is missing or empty")
        if english is None:
            rep.error("E-VOCAB-ENGLISH-EMPTY", where, "english is missing or empty")
        if roman is None:
            rep.error("E-VOCAB-ROMAN-EMPTY", where,
                      "roman is missing or empty, repeat native when it is read as spelled")

        label = "%s|%s" % (native or "?", english or "?")

        for field, value in (("native", native), ("english", english)):
            if value is None:
                continue
            if value != value.strip():
                rep.error("E-VOCAB-KEY-WHITESPACE", where,
                          "%s %r has edge whitespace and the id is immutable once shipped"
                          % (field, value))
            if "|" in value:
                rep.error("E-VOCAB-PIPE-IN-KEY", where,
                          "%s %r contains a pipe, which is the id separator" % (field, value))

        pos = entry.get("pos")
        if not isinstance(pos, str) or pos not in POS_VALUES:
            rep.error("E-VOCAB-POS", "%s %s" % (where, label), "pos is %s%s"
                      % (json.dumps(pos, ensure_ascii=False), suggest(pos, POS_VALUES)))

        topic = entry.get("topic")
        if not isinstance(topic, str) or topic not in TOPIC_VALUES:
            rep.error("E-VOCAB-TOPIC", "%s %s" % (where, label), "topic is %s%s"
                      % (json.dumps(topic, ensure_ascii=False), suggest(topic, TOPIC_VALUES)))

        rank = check_cefr(rep, entry, "%s %s" % (where, label), "E-VOCAB-CEFR")
        if rank is not None and ceiling is not None and rank > ceiling:
            rep.warn("W-CEFR-ABOVE-CEILING", "%s %s" % (where, label),
                     "cefr %s is above the course ceiling %s" % (entry.get("cefr"), CEFR_LADDER[ceiling]))

        unit_ref = text_of(entry, "unit")
        if unit_ref is None:
            rep.error("E-VOCAB-UNIT-MISSING", "%s %s" % (where, label), "unit is missing or empty")
        elif unit_ref not in unit_index:
            rep.error("E-VOCAB-UNIT-UNRESOLVED", "%s %s" % (where, label),
                      "unit %r names no unit" % unit_ref)
            unit_ref = None

        gender = entry.get("gender")
        if gender is not None and not isinstance(gender, str):
            rep.error("E-VOCAB-GENDER-TYPE", "%s %s" % (where, label),
                      "gender must be a string or null, found %s" % typename(gender))
        check_forms(rep, entry, "%s %s" % (where, label), "E-VOCAB-FORMS-TYPE")

        if native is not None and english is not None:
            if normalised_for_circularity(native) == normalised_for_circularity(english):
                rep.circular_vocab += 1
                rep.error("E-VOCAB-CIRCULAR", "%s %s" % (where, label),
                          "english equals native after normalisation, the question answers itself")

            derived = "%s|%s" % (native, english)
            if derived in vocab:
                rep.error("E-VOCAB-DUPLICATE", where,
                          "id %r is already derived by %s" % (derived, vocab[derived]["where"]))
            else:
                vocab[derived] = {"where": where, "unit": unit_ref, "label": derived,
                                  "index": i, "raw": entry}

    check_native_collisions(rep, vocab)
    check_gloss_collisions(rep, vocab)
    return vocab


def check_gloss_collisions(rep, vocab):
    """Two entries in one unit whose glosses are the same answer to the grader.

    Third appearance of this bug class, so it gets a check. Spanish shipped it, Thai shipped it,
    and the harness caught both only after a build: `matchPairs two pairs share a gloss` means an
    exercise put two rows on screen that are both right, which a learner cannot win.

    The comparison has to be the engine's, not a human's, and that is the part worth writing down.
    `AnswerChecker.normalise` folds case and accents, strips punctuation and whitespace, and drops
    a LEADING "the ", "a ", "an " or "to ". So "the (masculine)" and "a (masculine)" both come out
    as "(masculine)": genuinely distinct to a reader, identical to the grader. Every collision
    found on the first run was that exact shape, in five languages, and no author would have
    spotted it by eye.
    """
    LEADING = ("the ", "a ", "an ", "to ")
    DROPPED = set("-'\u2019\u2018`.,!?/")

    def engine_normalise(raw):
        s = unicodedata.normalize("NFD", raw)
        s = "".join(c for c in s if unicodedata.category(c) != "Mn").lower().strip()
        for article in LEADING:
            if s.startswith(article):
                s = s[len(article):]
                break
        return "".join(c for c in s if not c.isspace() and c not in DROPPED)

    by_unit = {}
    for derived, info in vocab.items():
        english = info["raw"].get("english")
        if not isinstance(english, str) or not english.strip():
            continue
        key = engine_normalise(english)
        if key:
            by_unit.setdefault((info["unit"], key), []).append(info)

    for (unit, key), group in sorted(by_unit.items(), key=lambda kv: (str(kv[0][0]), kv[0][1])):
        if len(group) < 2:
            continue
        rep.error("E-VOCAB-GLOSS-COLLIDE", group[0]["where"],
                  "in unit %s, %s all normalise to %r, so a match up can offer two correct rows. "
                  "Note that a leading the, a, an or to is stripped before comparing"
                  % (unit, ", ".join(repr(g["label"]) for g in group), key))


def check_native_collisions(rep, vocab):
    """Two entries that look identical on a tile, whatever their ids say.

    Found by the Arabic author, who paid content for it rather than ship the bug. Arabic is
    written without short vowels, so من is both min "from" and man "who". The ids differ because
    the gloss differs, so every id check passes, and then a match up puts two byte identical tiles
    on screen with different correct answers and no way for the learner to win. That is the same
    defect as the duplicate gloss bug in the Spanish pilot, wearing the other half of the pair.

    Inside one unit it is an error, because that is where a single exercise draws from. Across the
    course it is only a warning: homographs are a real property of real languages and a course is
    allowed to teach both, as long as they never come up together.
    """
    by_native = {}
    for derived, info in vocab.items():
        native = info["raw"].get("native")
        if isinstance(native, str) and native.strip():
            by_native.setdefault(native.strip(), []).append(info)

    for native, entries in sorted(by_native.items()):
        if len(entries) < 2:
            continue
        by_unit = {}
        for e in entries:
            by_unit.setdefault(e["unit"], []).append(e)
        clashed = False
        for unit, group in sorted(by_unit.items(), key=lambda kv: str(kv[0])):
            if len(group) > 1:
                clashed = True
                rep.error("E-VOCAB-NATIVE-DUPLICATE", group[0]["where"],
                          "%r is the written form of %s, all in unit %s, so one exercise can show "
                          "two identical tiles with different right answers"
                          % (native, ", ".join(repr(g["label"]) for g in group), unit))
        if not clashed:
            rep.warn("W-VOCAB-NATIVE-DUPLICATE", entries[0]["where"],
                     "%r is written the same for %s. Different units, so no single exercise can "
                     "hold both, but a review session ranges over the whole course"
                     % (native, ", ".join(repr(e["label"]) for e in entries)))


def read_grammar(rep, data, unit_index, ceiling):
    raw = data.get("grammar")
    if not isinstance(raw, list):
        return {}

    grammar = {}
    for i, entry in enumerate(raw):
        where = "grammar[%d]" % i
        if not isinstance(entry, dict):
            rep.error("E-GRAMMAR-ENTRY-TYPE", where, "found %s" % typename(entry))
            continue

        gid = text_of(entry, "id")
        if gid is None:
            rep.error("E-GRAMMAR-ID-MISSING", where, "id is missing or empty")
        else:
            segments = gid.split(".")
            if len(segments) < 3 or any(not seg.strip() for seg in segments):
                rep.error("E-GRAMMAR-ID-NOT-DOTTED", where,
                          "id %r is not a dotted <code>.g.<cefr>.<slug> id" % gid)
            elif segments[1] != "g" or segments[2].upper() not in CEFR_LADDER:
                rep.warn("W-GRAMMAR-ID-SHAPE", where,
                         "id %r does not read as <code>.g.<cefr>.<slug>" % gid)
            if gid in grammar:
                rep.error("E-GRAMMAR-ID-DUPLICATE", where,
                          "id %r is already used by %s" % (gid, grammar[gid]["where"]))
                gid = None

        label = gid or where

        if text_of(entry, "title") is None:
            rep.error("E-GRAMMAR-TITLE-EMPTY", label, "title is missing or empty")
        if text_of(entry, "teach") is None:
            rep.error("E-GRAMMAR-TEACH-EMPTY", label,
                      "teach is shown verbatim and is the whole lesson, it cannot be empty")

        examples = entry.get("examples")
        if not isinstance(examples, list):
            rep.error("E-GRAMMAR-EXAMPLES-EMPTY", label,
                      "examples must be an array, found %s" % typename(examples))
        elif not examples:
            rep.error("E-GRAMMAR-EXAMPLES-EMPTY", label,
                      "examples is empty, a grammar point needs at least one")
        else:
            for j, example in enumerate(examples):
                spot = "%s.examples[%d]" % (label, j)
                if not isinstance(example, dict):
                    rep.error("E-GRAMMAR-EXAMPLE-FIELDS", spot, "found %s" % typename(example))
                    continue
                for field in ("native", "english"):
                    if text_of(example, field) is None:
                        rep.error("E-GRAMMAR-EXAMPLE-FIELDS", spot,
                                  "%s is missing or empty" % field)

        rank = check_cefr(rep, entry, label, "E-GRAMMAR-CEFR")
        if rank is not None and ceiling is not None and rank > ceiling:
            rep.warn("W-CEFR-ABOVE-CEILING", label,
                     "cefr %s is above the course ceiling %s"
                     % (entry.get("cefr"), CEFR_LADDER[ceiling]))

        unit_ref = text_of(entry, "unit")
        if unit_ref is None:
            rep.error("E-GRAMMAR-UNIT-MISSING", label, "unit is missing or empty")
        elif unit_ref not in unit_index:
            rep.error("E-GRAMMAR-UNIT-UNRESOLVED", label, "unit %r names no unit" % unit_ref)
            unit_ref = None

        check_forms(rep, entry, label, "E-GRAMMAR-FORMS-TYPE")

        contrasts = entry.get("contrasts")
        if contrasts is not None:
            if not isinstance(contrasts, list):
                rep.error("E-GRAMMAR-CONTRASTS-TYPE", label,
                          "contrasts must be an array or null, found %s" % typename(contrasts))
            else:
                for j, pair in enumerate(contrasts):
                    spot = "%s.contrasts[%d]" % (label, j)
                    if not isinstance(pair, dict):
                        rep.error("E-GRAMMAR-CONTRASTS-TYPE", spot, "found %s" % typename(pair))
                        continue
                    if text_of(pair, "prompt") is None or text_of(pair, "correct") is None:
                        rep.error("E-GRAMMAR-CONTRASTS-TYPE", spot,
                                  "prompt and correct must both be non empty")
                    wrong = pair.get("wrong")
                    if not isinstance(wrong, list) or not wrong:
                        rep.error("E-GRAMMAR-CONTRASTS-TYPE", spot,
                                  "wrong must be a non empty array of forms")

        if text_of(entry, "dimension") is None:
            rep.warn("W-GRAMMAR-DIMENSION", label, "dimension is missing or empty")
        if text_of(entry, "source") is None or text_of(entry, "verifiedBy") is None:
            rep.warn("W-GRAMMAR-PROVENANCE", label, "source or verifiedBy is missing or empty")

        if gid is not None:
            grammar[gid] = {
                "where": where, "unit": unit_ref, "label": gid, "index": i, "raw": entry,
                "requiresVocab": id_list(rep, entry, "requiresVocab", label,
                                         "E-GRAMMAR-REQVOCAB-UNRESOLVED"),
                "requiresGrammar": id_list(rep, entry, "requiresGrammar", label,
                                           "E-GRAMMAR-REQGRAMMAR-UNRESOLVED"),
            }
        else:
            id_list(rep, entry, "requiresVocab", label, "E-GRAMMAR-REQVOCAB-UNRESOLVED")
            id_list(rep, entry, "requiresGrammar", label, "E-GRAMMAR-REQGRAMMAR-UNRESOLVED")

    return grammar


def read_sentences(rep, data, unit_index, ceiling):
    raw = data.get("sentences")
    if not isinstance(raw, list):
        return {}

    sentences = {}
    for i, entry in enumerate(raw):
        where = "sentences[%d]" % i
        if not isinstance(entry, dict):
            rep.error("E-SENT-ENTRY-TYPE", where, "found %s" % typename(entry))
            continue

        sid = text_of(entry, "id")
        if sid is None:
            rep.error("E-SENT-ID-MISSING", where, "id is missing or empty")
        elif sid in sentences:
            rep.error("E-SENT-ID-DUPLICATE", where,
                      "id %r is already used by %s" % (sid, sentences[sid]["where"]))
            sid = None
        label = sid or where

        native = text_of(entry, "native")
        english = text_of(entry, "english")
        roman = text_of(entry, "roman")
        if native is None:
            rep.error("E-SENT-NATIVE-EMPTY", label, "native is missing or empty")
        if english is None:
            rep.error("E-SENT-ENGLISH-EMPTY", label, "english is missing or empty")
        if roman is None:
            rep.warn("W-SENT-ROMAN-EMPTY", label, "roman is missing or empty")

        romanised = entry.get("tokensAreRomanised")
        if romanised is None:
            rep.warn("W-SENT-TOKENS-FLAG-MISSING", label,
                     "tokensAreRomanised is absent, reading it as false")
            romanised = False
        elif not isinstance(romanised, bool):
            rep.error("E-SENT-TOKENS-FLAG-TYPE", label,
                      "tokensAreRomanised must be a boolean, found %s" % typename(romanised))
            romanised = False

        tokens = entry.get("tokens")
        good_tokens = []
        if not isinstance(tokens, list) or not tokens:
            rep.error("E-SENT-TOKENS-EMPTY", label,
                      "tokens is authored, never split at runtime, and must be a non empty array")
            tokens = []
        else:
            for j, token in enumerate(tokens):
                if isinstance(token, str) and token.strip():
                    good_tokens.append(token)
                else:
                    rep.error("E-SENT-TOKEN-EMPTY", "%s.tokens[%d]" % (label, j),
                              "found %s" % json.dumps(token, ensure_ascii=False))

        source_field = "roman" if romanised else "native"
        source_text = roman if romanised else native
        if good_tokens and len(good_tokens) == len(tokens) and source_text is not None:
            joined = without_whitespace("".join(good_tokens))
            target = without_whitespace(source_text)
            if joined != target:
                rep.error("E-SENT-TOKENS-MISMATCH", label,
                          "tokens join to %r but %s is %r" % (joined, source_field, target))
        elif good_tokens and romanised and source_text is None:
            # An empty native already errors on its own, an empty roman does not.
            rep.error("E-SENT-TOKENS-MISMATCH", label,
                      "tokensAreRomanised is true so tokens must reconstruct roman, which is empty")

        rank = check_cefr(rep, entry, label, "E-SENT-CEFR")
        if rank is not None and ceiling is not None and rank > ceiling:
            rep.warn("W-CEFR-ABOVE-CEILING", label,
                     "cefr %s is above the course ceiling %s"
                     % (entry.get("cefr"), CEFR_LADDER[ceiling]))

        unit_ref = text_of(entry, "unit")
        if unit_ref is None:
            rep.error("E-SENT-UNIT-MISSING", label, "unit is missing or empty")
        elif unit_ref not in unit_index:
            rep.error("E-SENT-UNIT-UNRESOLVED", label, "unit %r names no unit" % unit_ref)
            unit_ref = None

        cloze = entry.get("clozeTargets")
        if cloze is not None and not isinstance(cloze, list):
            rep.error("E-SENT-CLOZE-NOT-IN-TOKENS", label,
                      "clozeTargets must be an array or null, found %s" % typename(cloze))
        elif isinstance(cloze, list):
            for index, target_token in enumerate(cloze):
                if not isinstance(target_token, str) or target_token not in good_tokens:
                    rep.error("E-SENT-CLOZE-NOT-IN-TOKENS",
                              "%s.clozeTargets[%d]" % (label, index),
                              "%s is not one of the tokens"
                              % json.dumps(target_token, ensure_ascii=False))

        if native is not None and english is not None:
            if normalised_for_circularity(native) == normalised_for_circularity(english):
                rep.circular_sentences += 1
                rep.error("E-SENT-CIRCULAR", label,
                          "english %r equals native after normalisation" % english)

        literal = text_of(entry, "literal")
        if literal is not None and english is not None and literal.strip() == english.strip():
            rep.warn("W-SENT-LITERAL-REDUNDANT", label,
                     "literal repeats english, so it should be null")
        if text_of(entry, "source") is None or text_of(entry, "verifiedBy") is None:
            rep.warn("W-SENT-PROVENANCE", label, "source or verifiedBy is missing or empty")

        uses_vocab = id_list(rep, entry, "usesVocab", label, "E-SENT-USESVOCAB-UNRESOLVED")
        uses_grammar = id_list(rep, entry, "usesGrammar", label, "E-SENT-USESGRAMMAR-UNRESOLVED")

        if sid is not None:
            sentences[sid] = {"where": where, "unit": unit_ref, "label": sid, "index": i,
                              "usesVocab": uses_vocab, "usesGrammar": uses_grammar, "raw": entry}

    return sentences


def lint_units(rep, units, unit_index, vocab, grammar, sentences):
    """Resolve every unit's claims and return who claims what.

    A unit's array position is the curriculum position, so the claim is what the gate measures
    against, and an item claimed by nobody would never be taught at all.
    """
    claimed_vocab = {}
    claimed_grammar = {}
    claimed_sentences = {}

    for unit in units:
        entry = unit["raw"]
        label = unit["id"] or unit["where"]

        taught_vocab = id_list(rep, entry, "teachesVocab", label, "E-UNIT-TEACHESVOCAB-UNRESOLVED")
        taught_grammar = id_list(rep, entry, "teachesGrammar", label,
                                 "E-UNIT-TEACHESGRAMMAR-UNRESOLVED")
        listed_sentences = id_list(rep, entry, "sentences", label, "E-UNIT-SENTENCES-UNRESOLVED")

        if not taught_vocab and not taught_grammar:
            rep.warn("W-UNIT-EMPTY", label, "teaches no vocab and no grammar")

        for table, listed, claims, check, noun in (
            (vocab, taught_vocab, claimed_vocab, "E-UNIT-TEACHESVOCAB-UNRESOLVED", "word"),
            (grammar, taught_grammar, claimed_grammar, "E-UNIT-TEACHESGRAMMAR-UNRESOLVED", "grammar point"),
            (sentences, listed_sentences, claimed_sentences, "E-UNIT-SENTENCES-UNRESOLVED", "sentence"),
        ):
            for _, item_id in listed:
                if item_id not in table:
                    rep.error(check, label, "%s %r does not resolve" % (noun, item_id))
                    continue
                claims.setdefault(item_id, []).append(unit)

    check_claims(rep, vocab, claimed_vocab, "E-VOCAB-UNCLAIMED", "E-VOCAB-MULTICLAIM",
                 "E-VOCAB-UNIT-MISMATCH", "teachesVocab")
    check_claims(rep, grammar, claimed_grammar, "E-GRAMMAR-UNCLAIMED", "E-GRAMMAR-MULTICLAIM",
                 "E-GRAMMAR-UNIT-MISMATCH", "teachesGrammar")
    check_claims(rep, sentences, claimed_sentences, "E-SENT-UNCLAIMED", "E-SENT-MULTICLAIM",
                 "E-SENT-UNIT-MISMATCH", "sentences")

    # The taught position of every item, which is what the gate compares.
    positions = {}
    for table, claims in ((vocab, claimed_vocab), (grammar, claimed_grammar),
                          (sentences, claimed_sentences)):
        for item_id, row in table.items():
            owners = claims.get(item_id, [])
            if len(owners) == 1:
                positions[item_id] = owners[0]["index"]
            elif row["unit"] is not None:
                positions[item_id] = unit_index[row["unit"]]

    return {"vocab": claimed_vocab, "grammar": claimed_grammar,
            "sentences": claimed_sentences, "positions": positions}


def check_claims(rep, table, claims, unclaimed_check, multi_check, mismatch_check, field):
    for item_id, row in table.items():
        owners = claims.get(item_id, [])
        if not owners:
            rep.error(unclaimed_check, row["label"],
                      "no unit lists it in %s, so it is never taught" % field)
            continue
        if len(owners) > 1:
            rep.error(multi_check, row["label"], "claimed by %s"
                      % ", ".join(owner["id"] or owner["where"] for owner in owners))
            continue
        owner = owners[0]
        if row["unit"] is not None and owner["id"] is not None and row["unit"] != owner["id"]:
            rep.error(mismatch_check, row["label"],
                      "the entry says unit %r but %s claims it in %s"
                      % (row["unit"], owner["id"], field))


def lint_gate(rep, grammar, sentences, vocab, claims):
    """COURSES.md 5.1 to 5.3. Nothing may be referenced before it is taught."""
    positions = claims["positions"]

    for gid, row in grammar.items():
        here = positions.get(gid)
        for field, table, unresolved_check, late_check, noun in (
            ("requiresVocab", vocab, "E-GRAMMAR-REQVOCAB-UNRESOLVED", "E-GRAMMAR-REQVOCAB-LATE", "word"),
            ("requiresGrammar", grammar, "E-GRAMMAR-REQGRAMMAR-UNRESOLVED",
             "E-GRAMMAR-REQGRAMMAR-LATE", "grammar point"),
        ):
            for _, ref in row[field]:
                if field == "requiresGrammar" and ref == gid:
                    rep.error("E-GRAMMAR-REQGRAMMAR-SELF", row["label"], "requires itself")
                    continue
                if ref not in table:
                    rep.error(unresolved_check, row["label"],
                              "%s %s %r does not resolve" % (field, noun, ref))
                    continue
                there = positions.get(ref)
                if here is None or there is None:
                    continue
                if there > here:
                    rep.error(late_check, row["label"],
                              "%s %r is taught in unit position %d, this point sits at %d"
                              % (field, ref, there + 1, here + 1))

    for sid, row in sentences.items():
        here = positions.get(sid)
        for field, table, unresolved_check, late_check, noun in (
            ("usesVocab", vocab, "E-SENT-USESVOCAB-UNRESOLVED", "E-SENT-USESVOCAB-LATE", "word"),
            ("usesGrammar", grammar, "E-SENT-USESGRAMMAR-UNRESOLVED", "E-SENT-USESGRAMMAR-LATE",
             "grammar point"),
        ):
            for _, ref in row[field]:
                if ref not in table:
                    rep.error(unresolved_check, row["label"],
                              "%s %s %r does not resolve" % (field, noun, ref))
                    continue
                there = positions.get(ref)
                if here is None or there is None:
                    continue
                if there > here:
                    rep.error(late_check, row["label"],
                              "%s %r is taught in unit position %d, this sentence sits at %d"
                              % (field, ref, there + 1, here + 1))


def lint_coverage(rep, units, unit_index, vocab, grammar, sentences, claims):
    """Per unit counts, and the untested word warning."""
    positions = claims["positions"]

    last_vocab_use = {}
    last_grammar_use = {}
    for sid, row in sentences.items():
        here = positions.get(sid)
        if here is None:
            continue
        for _, ref in row["usesVocab"]:
            last_vocab_use[ref] = max(last_vocab_use.get(ref, -1), here)
        for _, ref in row["usesGrammar"]:
            last_grammar_use[ref] = max(last_grammar_use.get(ref, -1), here)

    # What each unit actually claims, which is the curriculum. An item nobody claims is an error
    # already, and counting it here would hide the unit that has nothing to practise on.
    claimed_by = {"vocab": {}, "grammar": {}, "sentences": {}}
    for kind in claimed_by:
        for item_id, owners in claims[kind].items():
            for owner in owners:
                claimed_by[kind].setdefault(owner["index"], []).append(item_id)

    for unit in units:
        label = unit["id"] or unit["where"]
        taught_vocab = claimed_by["vocab"].get(unit["index"], [])
        taught_grammar = claimed_by["grammar"].get(unit["index"], [])
        count = len(claimed_by["sentences"].get(unit["index"], []))

        rep.coverage.append({
            "id": label,
            "title": unit["raw"].get("title") if isinstance(unit["raw"].get("title"), str) else "",
            "cefr": unit["cefr"] or "?",
            "vocab": len(taught_vocab),
            "grammar": len(taught_grammar),
            "sentences": count,
        })

        if count == 0:
            rep.warn("W-COVERAGE-UNIT-NO-SENTENCES", label,
                     "teaches %d words and %d grammar points with nothing to practise them on"
                     % (len(taught_vocab), len(taught_grammar)))

        for vid in sorted(taught_vocab, key=lambda key: vocab[key]["index"]):
            if last_vocab_use.get(vid, -1) < unit["index"]:
                rep.warn("W-COVERAGE-VOCAB-UNUSED", "%s %s" % (label, vid),
                         "no sentence here or later uses it, an untested word is a wasted word")
        for gid in sorted(taught_grammar, key=lambda key: grammar[key]["index"]):
            if last_grammar_use.get(gid, -1) < unit["index"]:
                rep.warn("W-COVERAGE-GRAMMAR-UNUSED", "%s %s" % (label, gid),
                         "no sentence here or later declares it in usesGrammar")


def lint_script_coverage(rep, data, units, vocab, sentences, claims, catalog, catalog_error):
    """COURSES.md 5.4. Every character of a native form must already be taught.

    A row is opened by the alphabet prologue, which teaches every row no unit claims, or by the
    teachesScriptRows list of a unit at or before the item's own unit. Only the native form is
    gated: the roman field is the fallback and is never checked against the script.
    """
    declared_raw = data.get("scriptIds")
    if not isinstance(declared_raw, list):
        return                                   # W-META-SCRIPT-IDS already said so.
    declared = [value for value in declared_raw if isinstance(value, str) and value.strip()]
    if not declared:
        return                                   # A Latin course. The prologue teaches latinBase.

    if catalog is None:
        rep.warn("W-SCRIPT-FILE-MISSING", "scriptIds",
                 "%s, so no character was checked against a script row" % catalog_error)
        return
    for problem in catalog.problems:
        rep.warn("W-SCRIPT-FILE-SHAPE", os.path.basename(catalog.path), problem)

    known = []
    for script_id in declared:
        if script_id in catalog.script_rows:
            known.append(script_id)
        else:
            rep.warn("W-META-SCRIPT-ID-UNKNOWN", "scriptIds",
                     "%r names no script in %s%s"
                     % (script_id, os.path.basename(catalog.path),
                        suggest(script_id, catalog.scripts)))
    if not known:
        return

    # Which unit opens which row. A row nobody claims is taught by the prologue, position -1.
    owners = {}
    for unit in units:
        label = unit["id"] or unit["where"]
        for _, row_id in id_list(rep, unit["raw"], "teachesScriptRows", label,
                                 "E-UNIT-TEACHESSCRIPTROWS-UNRESOLVED"):
            if row_id not in catalog.rows:
                rep.error("E-UNIT-TEACHESSCRIPTROWS-UNRESOLVED", label,
                          "script row %r names no row in %s%s"
                          % (row_id, os.path.basename(catalog.path),
                             suggest(row_id, catalog.rows)))
                continue
            if catalog.rows[row_id]["script"] not in known:
                rep.warn("W-UNIT-TEACHESSCRIPTROWS-FOREIGN", label,
                         "row %r belongs to script %r, which scriptIds does not declare"
                         % (row_id, catalog.rows[row_id]["script"]))
            owners.setdefault(row_id, []).append(unit)

    opened = {}
    for row_id, claimants in owners.items():
        if len(claimants) > 1:
            rep.error("E-UNIT-TEACHESSCRIPTROWS-MULTICLAIM", row_id,
                      "opened by %s, a row may be taught once"
                      % ", ".join(unit["id"] or unit["where"] for unit in claimants))
        opened[row_id] = min(unit["index"] for unit in claimants)

    # An explicit prologueScriptRows is what Tools/stagescript.py writes, and when it is present it
    # is the whole truth: a row in neither the prologue nor a unit is not taught by this course at
    # all. Without it the fallback has to be "everything unclaimed is in the prologue", which is
    # safe in the sense that nothing reads as untaught, and useless in the sense that the coverage
    # check below can then never fail. Japanese passed that way with 229 characters in front of its
    # first word, which is the outcome staging exists to prevent.
    declared = data.get("prologueScriptRows")
    if isinstance(declared, list):
        prologue = []
        for row_id in declared:
            if not isinstance(row_id, str) or row_id not in catalog.rows:
                rep.error("E-PROLOGUE-ROW-UNRESOLVED", "prologueScriptRows",
                          "row %r names no row in %s%s"
                          % (row_id, os.path.basename(catalog.path),
                             suggest(row_id if isinstance(row_id, str) else "", catalog.rows)))
                continue
            if row_id in opened:
                rep.error("E-PROLOGUE-ROW-MULTICLAIM", row_id,
                          "taught by the prologue and opened by a unit, a row may be taught once")
                continue
            prologue.append(row_id)
    else:
        prologue = [row_id for script_id in known
                    for row_id in catalog.script_rows[script_id] if row_id not in opened]
        rep.warn("W-SCRIPT-PROLOGUE-IMPLICIT", "prologueScriptRows",
                 "no prologueScriptRows, so every one of the %d unstaged rows counts as taught "
                 "before the first word and the coverage check below cannot fail. "
                 "Run Tools/stagescript.py on this file" % len(prologue))

    if len(prologue) > PROLOGUE_ROW_SOFT_CAP:
        rep.warn("W-SCRIPT-PROLOGUE-UNSTAGED", "scriptIds",
                 "the alphabet prologue teaches %d rows before the first word and units stage %d, "
                 "COURSES.md 3.4 asks for teachesScriptRows so characters arrive with the words "
                 "that need them" % (len(prologue), len(opened)))

    prologue_rows = set(prologue)

    def position_of(row_id):
        """Where a row is taught. -1 is the prologue, an int is that unit, None is not at all."""
        if row_id in opened:
            return opened[row_id]
        return -1 if row_id in prologue_rows else None

    forms, components, longest = course_index(catalog, known)
    if not forms:
        return

    romanised = data.get("romanisedUntilTaught") is True
    positions = claims["positions"]
    unit_label = {unit["index"]: (unit["id"] or unit["where"]) for unit in units}

    # (unit index, piece) -> the finding, so a character used by forty sentences is reported once
    # per unit with a count, which is the form the fix is applied in.
    findings = {}

    def note(here, piece, kind, row_id, item_label):
        key = (here, piece)
        row = findings.get(key)
        if row is None:
            row = findings[key] = {"kind": kind, "row": row_id, "count": 0, "examples": []}
        row["count"] += 1
        if len(row["examples"]) < 3:
            row["examples"].append(item_label)

    for table in (vocab, sentences):
        for item_id, entry in table.items():
            here = positions.get(item_id)
            if here is None:
                continue                         # Unclaimed or multiclaimed, already an error.
            native = text_of(entry["raw"], "native")
            if native is None:
                continue
            for piece, rows in segment(nfc(native), forms, longest):
                if rows is None:
                    if not is_gated(piece):
                        continue
                    # A spacing mark cannot stand alone, so a row that teaches it on a carrier
                    # does teach it. Anything else has to be taught as itself.
                    rows = components.get(piece)
                    if rows is None:
                        note(here, piece, "untaught", None, entry["label"])
                        continue
                # -1 is the alphabet prologue, a unit index is that unit, and None is nowhere at
                # all. That third case only exists once a course declares its prologue: before
                # that, every unstaged row counted as taught up front and a character could never
                # be missing.
                placed = [(position_of(row_id), row_id) for row_id in rows]
                placed = [(at, row_id) for at, row_id in placed if at is not None]
                if not placed:
                    note(here, piece, "untaught", None, entry["label"])
                    continue
                at, first = min(placed, key=lambda pair: pair[0])
                if at > here:
                    note(here, piece, "late", first, entry["label"])

    late_check = "W-SCRIPT-COVERAGE-LATE" if romanised else "E-SCRIPT-COVERAGE-LATE"
    untaught_check = "W-SCRIPT-COVERAGE-UNTAUGHT" if romanised else "E-SCRIPT-COVERAGE-UNTAUGHT"
    emit = rep.warn if romanised else rep.error
    tail = ", shown romanised because romanisedUntilTaught is true" if romanised else ""

    for (here, piece), row in sorted(findings.items(),
                                     key=lambda item: (item[0][0], -item[1]["count"], item[0][1])):
        where = unit_label.get(here, "units[%d]" % here)
        used = "uses %s in %d %s (%s)" % (
            json.dumps(piece, ensure_ascii=False), row["count"],
            "item" if row["count"] == 1 else "items", ", ".join(row["examples"]))
        if row["kind"] == "late":
            emit(late_check, where, "%s, taught by %s, which %s opens%s"
                 % (used, row["row"], unit_label.get(opened[row["row"]], "?"), tail))
            continue
        elsewhere = catalog.all_forms.get(piece)
        if elsewhere:
            emit(untaught_check, where, "%s, taught only by %s in script %r, which scriptIds does "
                 "not declare%s" % (used, elsewhere[0], catalog.rows[elsewhere[0]]["script"], tail))
        else:
            emit(untaught_check, where, "%s, and no row in %s teaches it, so no unit can open it%s"
                 % (used, os.path.basename(catalog.path), tail))


# ----------------------------------------------------------------------------------- presentation

def print_report(rep, cap, quiet):
    name = os.path.basename(rep.path)
    print("=" * 78)
    print(name)
    print("=" * 78)

    if rep.header:
        print("  %s" % rep.header)
    if rep.counts:
        print("  %d vocab, %d grammar, %d sentences, %d units"
              % (rep.counts["vocab"], rep.counts["grammar"],
                 rep.counts["sentences"], rep.counts["units"]))
    print("")

    if not quiet:
        by_check = {}
        order = []
        for severity, check, where, message, seq in rep.issues:
            key = (0 if severity == "error" else 1, check)
            if key not in by_check:
                by_check[key] = []
                order.append(key)
            by_check[key].append((where, message, seq))

        for key in sorted(order):
            severity_rank, check = key
            rows = by_check[key]
            severity = "ERROR" if severity_rank == 0 else "WARN "
            print("%s %s  (%d)  %s" % (severity, check, len(rows), CHECKS[check]))
            shown = rows if cap <= 0 else rows[:cap]
            for where, message, _ in shown:
                print("        %s: %s" % (where, message))
            if len(rows) > len(shown):
                print("        ... and %d more, rerun with --all" % (len(rows) - len(shown)))
            print("")

        if rep.coverage:
            width = max(len(row["id"]) for row in rep.coverage)
            print("Coverage by unit")
            for row in rep.coverage:
                title = row["title"][:28]
                print("  %-*s  %-3s  %-28s  vocab %4d  grammar %3d  sentences %4d"
                      % (width, row["id"], row["cefr"], title,
                         row["vocab"], row["grammar"], row["sentences"]))
            print("")

    # Reported on its own line and always, even at zero, as long as the file parsed. English
    # lexified creoles legitimately produce a lot of these, so the caller needs the number itself
    # rather than a pass or a fail.
    if rep.counts:
        print("Circularity (english equals native after normalisation): vocab %d, sentences %d"
              % (rep.circular_vocab, rep.circular_sentences))
    print("%s: %d errors, %d warnings" % (name, rep.error_count, rep.warning_count))
    print("")


def main(argv):
    parser = argparse.ArgumentParser(
        prog="lintcourse.py",
        description="Check an authored course file against Research/COURSES.md.")
    parser.add_argument("files", nargs="*", help="course JSON files")
    parser.add_argument("--all", action="store_true",
                        help="print every issue rather than the first %d per check" % DEFAULT_CAP)
    parser.add_argument("--max", type=int, default=DEFAULT_CAP, metavar="N",
                        help="issues printed per check, 0 for no limit (default %d)" % DEFAULT_CAP)
    parser.add_argument("--quiet", action="store_true", help="counts and verdict only")
    parser.add_argument("--scripts", metavar="PATH",
                        help="scripts.json to check character coverage against "
                             "(default: beside the course file, then Etiqo/Resources)")
    parser.add_argument("--list-checks", action="store_true",
                        help="print every check id this linter implements, then exit")
    args = parser.parse_args(argv)

    if args.list_checks:
        for check in sorted(CHECKS):
            print("%-34s %s" % (check, CHECKS[check]))
        print("")
        print("%d checks, %d errors and %d warnings"
              % (len(CHECKS),
                 sum(1 for c in CHECKS if c.startswith("E-")),
                 sum(1 for c in CHECKS if c.startswith("W-"))))
        return 0

    if not args.files:
        parser.print_usage()
        print("lintcourse.py: at least one course file is required")
        return 2

    cap = 0 if args.all else args.max
    total_errors = 0
    total_warnings = 0

    for path in args.files:
        rep = lint_file(path, args.scripts)
        print_report(rep, cap, args.quiet)
        total_errors += rep.error_count
        total_warnings += rep.warning_count

    if len(args.files) > 1:
        print("%d files: %d errors, %d warnings" % (len(args.files), total_errors, total_warnings))

    if total_errors:
        print("FAIL: %d errors, %d warnings" % (total_errors, total_warnings))
        return 1
    print("PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
