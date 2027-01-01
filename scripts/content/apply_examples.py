#!/usr/bin/env python3
"""Puts the example sentences of examples/*.txt into the level drafts.

usage: apply_examples.py [--check]     (--check: only report, write nothing)

A file has "# <level>" lines and, below each, one line per word in the order of the draft:
    word|Korean sentence|German sentence|word by word (optional; levels 1–6 have it, shown as "Wörtlich: …")
Levels without a block keep their sentences. Afterwards run build_levels.py build <version> and
`swift test --filter ExampleSentenceTests`, which finds the word in every sentence.
"""
import collections, glob, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))


def blocks():
    level, result = None, collections.OrderedDict()
    for path in sorted(glob.glob(os.path.join(HERE, "examples", "*.txt"))):
        for number, line in enumerate(open(path, encoding="utf-8"), 1):
            line = line.rstrip("\n")
            if not line.strip():
                continue
            if line.startswith("# "):
                level = int(line[2:])
                assert level not in result, f"level {level} twice"
                result[level] = []
                continue
            parts = line.split("|")
            assert len(parts) in (3, 4) and all(p.strip() for p in parts), f"{os.path.basename(path)}:{number}: {line}"
            result[level].append(tuple(p.strip() for p in parts))
    return result


def main():
    check, problems, seen = "--check" in sys.argv, [], {}
    for level, lines in blocks().items():
        path = os.path.join(HERE, "drafts", f"level-{level:02d}.json")
        raw = open(path, encoding="utf-8").read()
        draft = json.loads(raw)
        words = [i["korean"] for i in draft["items"]]
        if [l[0] for l in lines] != words:
            missing = [w for w in words if w not in [l[0] for l in lines]]
            problems.append(f"level {level}: words differ from the draft (missing {missing}, {len(lines)} of {len(words)} lines)")
            continue
        for item, (word, ko, de, *gloss) in zip(draft["items"], lines):
            if re.search(r"[A-Za-z]", ko):
                problems.append(f"{level} {word}: Latin letters in {ko}")
            if ko in seen:
                problems.append(f"{level} {word}: same sentence as {seen[ko]}")
            seen[ko] = word
            if len(ko.split()) > 10:
                problems.append(f"{level} {word}: {len(ko.split())} words: {ko}")
            item["examples"] = [{"ko": ko, "translation": {"de": de}} | ({"literal": {"de": gloss[0]}} if gloss else {})]
        if not check:
            text = json.dumps(draft, ensure_ascii=False, indent=2)
            open(path, "w", encoding="utf-8").write(text + ("\n" if raw.endswith("\n") else ""))
    print("\n".join(problems) or "ok")
    print(f"{len(seen)} sentences in {len(blocks())} levels")
    return 1 if problems else 0


sys.exit(main())
