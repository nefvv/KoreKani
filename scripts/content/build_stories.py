#!/usr/bin/env python3
"""Builds content/stories.json (game "Lückentext", R31.9) from stories.txt.

stories.txt: "# id | German title", then one line per sentence: "Korean|German". A word that can become a
gap stands in braces: {우유} as in the word list, {마셨어요:마시다} when it is inflected. For a word that
exists more than once, name the level: {배:배@13}, and the place within the level if needed: {반:반@13.2}.
"""
import json, re, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
CONTENT = HERE.parents[1] / "Packages/KoreanCore/Sources/KoreanCore/Resources/content"

words = {}  # korean -> [(level, id)]
for path in sorted((CONTENT / "levels").glob("*.json")):
    level = json.loads(path.read_text(encoding="utf-8"))
    for item in level["items"]:
        words.setdefault(item["korean"], []).append((level["level"], item["id"]))

problems, stories = [], []


def find(reference, where):
    word, _, place = reference.partition("@")
    hits = words.get(word, [])
    if place:
        level, _, nth = place.partition(".")
        hits = [h for h in hits if h[0] == int(level)]
        if nth:
            hits = hits[int(nth) - 1:int(nth)]
    if len(hits) != 1:
        problems.append(f"{where}: {reference} is {'unknown' if not hits else 'ambiguous ' + str(hits)}")
        return None
    return hits[0]


for number, line in enumerate((HERE / "stories.txt").read_text(encoding="utf-8").split("\n"), 1):
    if not line.strip():
        continue
    if line.startswith("# "):
        ident, title = (p.strip() for p in line[2:].split("|"))
        stories.append({"id": ident, "title": {"de": title}, "lines": []})
        continue
    ko, de = (p.strip() for p in line.split("|"))
    parts = []
    for piece in re.split(r"(\{[^}]*\})", ko):
        if piece.startswith("{"):
            text, _, reference = piece[1:-1].partition(":")
            hit = find(reference or text, f"stories.txt:{number}")
            if hit:
                parts.append({"text": text, "item": hit[1]})
        elif piece:
            parts.append({"text": piece})
    if re.search(r"[A-Za-z]", ko):
        problems.append(f"stories.txt:{number}: Latin letters")
    stories[-1]["lines"].append({"ko": parts, "translation": {"de": de}})

level_of = {ident: level for hits in words.values() for level, ident in hits}
for story in stories:
    gaps = [p for l in story["lines"] for p in l["ko"] if "item" in p]
    plain = "\n".join("".join("＿" if "item" in p else p["text"] for p in l["ko"]) for l in story["lines"])
    for gap in gaps:
        if gap["text"] in plain:
            problems.append(f"{story['id']}: {gap['text']} also stands outside its gap")
    for key in ("text", "item"):
        values = [g[key] for g in gaps]
        problems += [f"{story['id']}: {v} twice" for v in sorted({v for v in values if values.count(v) > 1})]
    if len(gaps) < 8:
        problems.append(f"{story['id']}: only {len(gaps)} gap words")
    levels = sorted(level_of[g["item"]] for g in gaps)
    print(f"{story['id']:14} {len(story['lines'])} lines, {len(gaps)} gap words, levels {levels}")
if problems:
    sys.exit("\n".join(problems))
(CONTENT / "stories.json").write_text(
    json.dumps({"stories": stories}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
print(f"{len(stories)} stories written")
