#!/usr/bin/env python3
"""Fast checks of drafts, mirroring ContentValidator (content.md §3) without building Swift.

    scripts/content/lint_draft.py 12 13        check these drafts
    scripts/content/lint_draft.py all          check every draft
    scripts/content/lint_draft.py --overlaps   list every V7 conflict across all drafts

Per draft: plan coverage (ids, Korean), item fields (V3–V6, V8–V10), exactly one example per
word with a German translation, Hangul-only Korean, and V7 against **all** drafts: when two items
share a meaning key, both need a recallHint and the hints must differ. Meaning keys follow
GermanNormalizer (design §7.1): expand parentheses, then normalize. Exit code 1 on any problem.
The Swift validator stays the final check (swift test --filter ContentValidatorTests).
"""
import json
import re
import sys
import unicodedata
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_levels import check_draft, load_draft, load_plan  # noqa: E402

WORD_CLASSES = {"noun", "pronoun", "verb", "adjective", "adverb", "number", "determiner", "expression"}
PUNCTUATION = set('.,!?;:"\'()')
LEADING = {"der", "die", "das", "den", "dem", "des", "ein", "eine", "einen", "einem", "einer", "zu"}
HANGUL = re.compile(r"^[가-힣 ]+$")


def normalize(text):
    text = unicodedata.normalize("NFC", text).lower()
    text = "".join(c for c in text if c not in PUNCTUATION)
    for a, b in (("ß", "ss"), ("ä", "ae"), ("ö", "oe"), ("ü", "ue")):
        text = text.replace(a, b)
    words = text.split()
    if len(words) >= 2 and words[0] in LEADING:
        words = words[1:]
    return " ".join(words)


def balanced(text):
    depth = 0
    for c in text:
        depth += (c == "(") - (c == ")")
        if depth < 0:
            return False
    return depth == 0


def expand(answer):
    if balanced(answer):
        depth, without = 0, ""
        for c in answer:
            if c == "(":
                depth += 1
            elif c == ")":
                depth -= 1
            elif depth == 0:
                without += c
        candidates = [without, answer.replace("(", "").replace(")", "")]
    else:
        candidates = [answer]
    out = []
    for c in candidates:
        v = " ".join(c.split())
        if v and v not in out:
            out.append(v)
    return out


def meaning_keys(item):
    m = item["meanings"]["de"]
    keys = set()
    for answer in [m.get("primary", "")] + m.get("accepted", []):
        keys |= {k for k in map(normalize, expand(answer)) if k}
    return keys


def all_items():
    """(level, item) of every draft."""
    out = []
    for plan_level in load_plan()["levels"]:
        draft = load_draft(plan_level["level"])
        if draft:
            out += [(plan_level["level"], item) for item in draft.get("items", [])]
    return out


def overlap_index(entries):
    index = {}
    for n, (_, item) in enumerate(entries):
        for key in meaning_keys(item):
            index.setdefault(key, []).append(n)
    return index


def v7_problems(entries, index, n):
    level, item = entries[n]
    hint = item["meanings"]["de"].get("recallHint")
    problems = []
    others = sorted({o for k in meaning_keys(item) for o in index.get(k, []) if o != n})
    for o in others:
        olevel, other = entries[o]
        ohint = other["meanings"]["de"].get("recallHint")
        shared = sorted(meaning_keys(item) & meaning_keys(other))
        if hint is None:
            problems.append(f"V7 {item['id']}: shares {shared} with {other['id']} (level {olevel}, hint {ohint!r}) but has no recallHint")
            break
        if hint == ohint:
            problems.append(f"V7 {item['id']}: same recallHint {hint!r} as {other['id']} (level {olevel}), which shares {shared}")
    return problems


def item_problems(item, existing):
    p = []
    iid = item.get("id", "?")
    if item.get("kind", "word") != "word":
        p.append(f"V10 {iid}: kind must be word")
    if item.get("wordClass") not in WORD_CLASSES:
        p.append(f"{iid}: wordClass {item.get('wordClass')!r} not allowed")
    for form in [item.get("korean", "")] + item.get("acceptedKorean", []):
        if not HANGUL.match(form) or unicodedata.normalize("NFC", form) != form:
            p.append(f"V4 {iid}: {form!r} must be Hangul syllables and spaces")
    m = item.get("meanings", {}).get("de", {})
    if not m.get("primary", "").strip():
        p.append(f"V6 {iid}: primary is empty")
    if not m.get("accepted"):
        p.append(f"V6 {iid}: accepted is empty")
    seen = set()
    for a in m.get("accepted", []):
        k = normalize(a)
        if k in seen:
            p.append(f"V6 {iid}: accepted {a!r} duplicates another entry after normalization ({k!r})")
        seen.add(k)
    keys = meaning_keys(item) if m else set()
    for r in m.get("rejected", []):
        if normalize(r) in keys:
            p.append(f"V8 {iid}: rejected {r!r} is one of its own meaning keys")
    examples = item.get("examples", [])
    if not existing and len(examples) != 1:
        p.append(f"{iid}: needs exactly one example (has {len(examples)})")
    for e in examples:
        if not e.get("ko") or re.search(r"[A-Za-z]", e.get("ko", "")):
            p.append(f"{iid}: example ko {e.get('ko')!r} must be Korean without Latin letters")
        if not e.get("translation", {}).get("de"):
            p.append(f"V9 {iid}: example has no German translation")
    return p


def lint(levels):
    plan = load_plan()
    entries = all_items()
    index = overlap_index(entries)
    position = {item["id"]: n for n, (_, item) in enumerate(entries)}
    failed = False
    for level in levels:
        plan_level = plan["levels"][level - 1]
        draft = load_draft(level)
        if draft is None:
            print(f"level {level}: no draft")
            failed = True
            continue
        existing = {e["id"] for e in plan_level["items"] if e["existing"]}
        problems = check_draft(plan_level, draft)
        for item in draft.get("items", []):
            problems += item_problems(item, item.get("id") in existing)
            if item.get("id") in position:
                problems += v7_problems(entries, index, position[item["id"]])
        dropped = len(draft.get("dropped", []))
        print(f"level {level}: {len(draft.get('items', []))} items, {dropped} dropped, {len(problems)} problem(s)")
        for problem in problems:
            print("  " + problem)
        failed |= bool(problems)
    return failed


def main():
    args = sys.argv[1:]
    if args == ["--overlaps"]:
        entries = all_items()
        index = overlap_index(entries)
        problems = [p for n in range(len(entries)) for p in v7_problems(entries, index, n)]
        print("\n".join(problems) or "no V7 conflicts")
        print(f"{len(problems)} conflict(s)")
        sys.exit(1 if problems else 0)
    if args == ["all"]:
        levels = [l["level"] for l in load_plan()["levels"] if load_draft(l["level"])]
    else:
        levels = [int(a) for a in args]
    if not levels:
        raise SystemExit(__doc__)
    sys.exit(1 if lint(levels) else 0)


if __name__ == "__main__":
    main()
