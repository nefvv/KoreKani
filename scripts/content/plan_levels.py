#!/usr/bin/env python3
"""Builds the level plan of content v2 (specs/content.md §5): which word goes into which level.

Input:  scripts/content/source/nikl-learning-vocabulary-2003.tsv
        (국립국어원 「한국어 학습용 어휘 목록」 2003, KOGL Type 1, see scripts/content/README.md)
        the current level files (their words keep their ids and come first, in their order)
Output: scripts/content/level-plan.json

Rules:
  * One item per lexeme = headword with its homonym number ("사과05" apple, "사과08" apology).
    Rows of the same lexeme with other parts of speech are merged (오늘 noun + adverb).
    Auxiliary-verb rows (보) and proper nouns (no rank) are dropped.
  * Order: the existing curated words, then grade A, B, C, each by frequency rank.
  * Level sizes: 30 at level 1, rising evenly to 52 at level 15, then 52 up to level 100.
    Words beyond that go to "reserve".
  * ids: existing items keep theirs. New ids are "w." + a letter-by-letter Revised
    Romanization of the Korean (romanize below), with "-2", "-3", … on collisions.
    The plan is committed: once a level has shipped, its ids must never change.

Re-running only appends: entries already in the plan keep their level and id. Run from anywhere.
"""
import json
import re
from collections import OrderedDict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "scripts/content/source/nikl-learning-vocabulary-2003.tsv"
LEVELS = ROOT / "Packages/KoreanCore/Sources/KoreanCore/Resources/content/levels"
PLAN = ROOT / "scripts/content/level-plan.json"

LEVEL_COUNT = 100
FIRST_SIZE, PLATEAU_SIZE, PLATEAU_FROM = 30, 52, 15

WORD_CLASS = {"명": "noun", "의": "noun", "동": "verb", "형": "adjective", "부": "adverb",
              "대": "pronoun", "수": "number", "관": "determiner", "감": "expression", "불": "expression"}

# Existing words whose Korean form has several lexemes in the list: the one they mean.
EXISTING_LEXEME = {
    "네": "네03", "저": "저03", "사과": "사과05", "차": "차09", "술": "술01", "먹다": "먹다02",
    "형": "형01", "아이": "아이01", "열": "열03", "개": "개10", "살": "살04", "시": "시10",
    "병": "병05", "조금": "조금01", "있다": "있다01", "어제": "어제01", "일": "일05", "이": "이09",
    "오": "오04", "팔": "팔03", "구": "구01", "가다": "가다01", "오다": "오다01", "하다": "하다01",
    "보다": "보다01", "쓰다": "쓰다01", "주다": "주다01", "크다": "크다01", "적다": "적다02",
    "싸다": "싸다05", "역": "역14", "시장": "시장04", "쉬다": "쉬다03",
}

INITIALS = ["g", "kk", "n", "d", "tt", "r", "m", "b", "pp", "s", "ss", "", "j", "jj", "ch", "k", "t", "p", "h"]
MEDIALS = ["a", "ae", "ya", "yae", "eo", "e", "yeo", "ye", "o", "wa", "wae", "oe", "yo", "u", "wo", "we", "wi",
           "yu", "eu", "ui", "i"]
FINALS = ["", "k", "k", "k", "n", "n", "n", "t", "l", "k", "m", "l", "l", "l", "p", "l", "m", "p", "p", "t", "t",
          "ng", "t", "t", "k", "t", "p", "t"]


def romanize(korean: str) -> str:
    """Letter-by-letter Revised Romanization of Hangul syllables (no sound changes), a–z only."""
    out = []
    for ch in korean:
        code = ord(ch) - 0xAC00
        if not 0 <= code < 11172:
            continue
        out.append(INITIALS[code // 588] + MEDIALS[(code % 588) // 28] + FINALS[code % 28])
    return "".join(out)


def level_size(level: int) -> int:
    if level >= PLATEAU_FROM:
        return PLATEAU_SIZE
    return round(FIRST_SIZE + (PLATEAU_SIZE - FIRST_SIZE) * (level - 1) / (PLATEAU_FROM - 1))


def read_lexemes():
    lexemes = OrderedDict()
    for line in SOURCE.read_text(encoding="utf-8").splitlines():
        parts = line.split("\t")
        if len(parts) < 5 or not parts[0].strip().isdigit():
            continue  # header, blank lines, proper nouns without rank
        rank, word, pos, gloss, grade = int(parts[0]), parts[1], parts[2], parts[3], parts[4].strip()
        if pos == "보":
            continue
        entry = lexemes.setdefault(word, {"nikl": word, "korean": re.sub(r"\d+$", "", word),
                                          "rows": [], "glosses": [], "grade": "C", "rank": rank})
        entry["rows"].append((rank, pos))
        if gloss and gloss not in entry["glosses"]:
            entry["glosses"].append(gloss)
        entry["grade"] = min(entry["grade"], grade)
        entry["rank"] = min(entry["rank"], rank)
    return list(lexemes.values())


def existing_items():
    items = []
    for path in sorted(LEVELS.glob("level-*.json")):
        items += json.loads(path.read_text(encoding="utf-8"))["items"]
    return items


def main():
    lexemes = read_lexemes()
    by_korean = {}
    for lex in lexemes:
        by_korean.setdefault(lex["korean"], []).append(lex)

    old_plan = json.loads(PLAN.read_text(encoding="utf-8")) if PLAN.exists() else None
    if old_plan:
        raise SystemExit("level-plan.json exists; appending to a shipped plan is not implemented yet")

    queue, used = [], set()
    for item in existing_items():
        candidates = by_korean.get(item["korean"], [])
        if item["korean"] in EXISTING_LEXEME:
            match = next(c for c in candidates if c["nikl"] == EXISTING_LEXEME[item["korean"]])
        elif len(candidates) == 1:
            match = candidates[0]
        elif not candidates:
            match = None
        else:
            raise SystemExit(f"{item['korean']} has several lexemes; add it to EXISTING_LEXEME")
        if match:
            used.add(match["nikl"])
        queue.append({"id": item["id"], "korean": item["korean"], "nikl": match and match["nikl"],
                      "wordClass": item["wordClass"], "grade": match and match["grade"],
                      "rank": match and match["rank"], "hints": match["glosses"] if match else [],
                      "existing": True})

    ids = {entry["id"] for entry in queue}
    grade_order = {"A": 0, "B": 1, "C": 2}
    for lex in sorted((l for l in lexemes if l["nikl"] not in used), key=lambda l: (grade_order[l["grade"]], l["rank"])):
        base = "w." + romanize(lex["korean"])
        new_id, n = base, 1
        while new_id in ids:
            n += 1
            new_id = f"{base}-{n}"
        ids.add(new_id)
        main_pos = min(lex["rows"])[1]
        queue.append({"id": new_id, "korean": lex["korean"], "nikl": lex["nikl"],
                      "wordClass": WORD_CLASS[main_pos], "partsOfSpeech": sorted({p for _, p in lex["rows"]}),
                      "grade": lex["grade"], "rank": lex["rank"], "hints": lex["glosses"], "existing": False})

    levels, position = [], 0
    for level in range(1, LEVEL_COUNT + 1):
        size = level_size(level)
        levels.append({"level": level, "items": queue[position:position + size]})
        position += size
    plan = {
        "source": "국립국어원, 한국어 학습용 어휘 목록 (2003), KOGL Type 1",
        "levels": levels,
        "reserve": queue[position:],
    }
    PLAN.write_text(json.dumps(plan, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    sizes = [len(l["items"]) for l in levels]
    print(f"{len(queue)} words: {sum(sizes)} in {len(levels)} levels ({sizes[:16]}…), {len(queue) - position} in reserve")
    print("grades per level band:", [
        "".join(sorted({e["grade"] or "-" for l in levels[i:i + 10] for e in l["items"]})) for i in range(0, 100, 10)])


if __name__ == "__main__":
    main()
