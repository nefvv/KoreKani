#!/usr/bin/env python3
"""Checks the localization keys of the app against its String Catalogs.

Fails when
  * a key used in Swift is missing from the catalog of the table it resolves to,
  * a catalog key is used nowhere,
  * a catalog entry has no translated "de" value (or a plural entry lacks one/other).

A "key used in Swift" is a string literal starting with an area prefix and a dot, e.g.
"home.title" or "reminder.body \\(count)". The table is the `tableName:` / `table:` argument of
the enclosing call, else Localizable. Area prefixes: the shared ones below plus the lowercase
name of every Features/<Name>/<Name>.xcstrings. SF Symbol names, UserDefaults keys
(AppSettings.swift, Persistence/), notification ids ("reminder-0") and literals in
`systemImage:` / `systemName:` arguments are ignored. Append `// check-strings:ignore` to a line
to skip it. Keys with interpolations are written "key %lld" in the catalog.

Usage: scripts/check-strings.py   (from anywhere)
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "KoreKani"
SHARED_PREFIXES = {"tab", "common", "stage", "wordclass", "facet", "reminder", "failure", "answerfield", "word"}
SKIP_FILES = {"AppSettings.swift"}
SKIP_DIRS = {"Persistence"}
PLACEHOLDER = re.compile(r"%(?:lld|lf|ld|d|f|@|\d+\$@|\d+\$lld)")
# An interpolation is tried before a plain escape, so quotes inside "\(a.joined(separator: ", "))"
# do not end the literal.
LITERAL = re.compile(r'"((?:[^"\\\n]|\\\((?:[^()\n]|\((?:[^()\n]|\([^()\n]*\))*\))*\)|\\.)*)"')


def normalize(key: str) -> str:
    key = re.sub(r"\\\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\)", "%#", key)
    return PLACEHOLDER.sub("%#", key)


def load_catalogs():
    catalogs = {"Localizable": ROOT / "KoreKani/Resources/Localizable.xcstrings"}
    for path in sorted((APP / "Features").glob("*/*.xcstrings")):
        catalogs[path.stem] = path
    result, problems = {}, []
    for table, path in catalogs.items():
        data = json.loads(path.read_text(encoding="utf-8"))
        if data.get("sourceLanguage") != "de":
            problems.append(f"{path.name}: sourceLanguage must be de")
        keys = {}
        for key, entry in data.get("strings", {}).items():
            keys[normalize(key)] = key
            loc = entry.get("localizations", {}).get("de")
            if not loc:
                problems.append(f"{table}: '{key}' has no de localization")
                continue
            units = []
            if "stringUnit" in loc:
                units.append(loc["stringUnit"])
            for kind, cases in loc.get("variations", {}).items():
                if kind == "plural" and not {"one", "other"} <= set(cases):
                    problems.append(f"{table}: '{key}' plural needs one and other")
                units += [c["stringUnit"] for c in cases.values() if "stringUnit" in c]
            if not units or any(u.get("state") != "translated" or not u.get("value") for u in units):
                problems.append(f"{table}: '{key}' is not translated")
        result[table] = keys
    return result, problems


def table_of(text: str, end: int) -> str:
    """The table argument of the call that encloses the literal ending at `end`."""
    depth = 0
    i = end
    last = ""
    while i < len(text):
        c = text[i]
        # A newline ends the search unless the call continues on the next line ("key",⏎ tableName:).
        if c == "\n" and depth <= 0 and last not in (",", "("):
            break
        if not c.isspace():
            last = c
        if c == '"':
            m = LITERAL.match(text, i)
            i = m.end() if m else i + 1
            continue
        if c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
            if depth < 0:
                break
        elif depth == 0 and c in ";{}":
            break
        elif text.startswith("tableName:", i) or text.startswith("table:", i):
            m = re.match(r'(?:tableName|table):\s*"(\w+)"', text[i:])
            if m:
                return m.group(1)
        i += 1
    return "Localizable"


def main() -> int:
    catalogs, errors = load_catalogs()
    prefixes = SHARED_PREFIXES | {t.lower() for t in catalogs if t != "Localizable"}
    prefix_re = re.compile(r"^(?:%s)\.[a-z0-9_.]+" % "|".join(sorted(prefixes)))
    used = {t: set() for t in catalogs}
    seen_anywhere = set()
    for path in sorted(APP.rglob("*.swift")):
        if path.name in SKIP_FILES or SKIP_DIRS & set(path.relative_to(APP).parts):
            continue
        text = path.read_text(encoding="utf-8")
        lines = text.split("\n")
        for m in LITERAL.finditer(text):
            raw = m.group(1)
            if not prefix_re.match(raw):
                continue
            line_no = text.count("\n", 0, m.start()) + 1
            if "check-strings:ignore" in lines[line_no - 1]:
                continue
            before = text[max(0, m.start() - 24):m.start()]
            if re.search(r"(systemImage|systemName|symbolName|image):\s*$|\(systemName:\s*$", before):
                continue
            key = normalize(raw)
            seen_anywhere.add(key)
            table = table_of(text, m.end())
            where = f"{path.relative_to(ROOT)}:{line_no}"
            if table not in catalogs:
                errors.append(f"{where}: unknown table '{table}' for '{raw}'")
            elif key not in catalogs[table]:
                hint = ""
                if table == "Localizable":
                    others = [t for t, k in catalogs.items() if key in k]
                    if others:
                        hint = f" (it is in {others[0]}: add tableName: \"{others[0]}\")"
                errors.append(f"{where}: key '{raw}' missing in {table}.xcstrings{hint}")
            else:
                used[table].add(key)
    for table, keys in catalogs.items():
        for norm, original in keys.items():
            if norm not in used[table] and norm not in seen_anywhere:
                errors.append(f"{table}.xcstrings: key '{original}' is used nowhere")
    for e in errors:
        print(e)
    total = sum(len(k) for k in catalogs.values())
    print(f"check-strings: {len(errors)} problem(s), {total} keys in {len(catalogs)} catalogs")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
