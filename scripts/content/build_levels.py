#!/usr/bin/env python3
"""Builds the shipped content from the level plan and the drafts (specs/content.md §6).

    scripts/content/build_levels.py seed            one-off: drafts for the curated words of v1
    scripts/content/build_levels.py build <version> writes levels/*.json + manifest.json
    scripts/content/build_levels.py status          which levels are drafted, what is missing
    scripts/content/build_levels.py slice <level>   the plan entries of one level, for drafting

A draft is scripts/content/drafts/level-NN.json:

    { "level": N, "title": { "de": "…" },
      "items": [ <ContentItem>, … ],                 ids and Korean exactly as in the plan
      "dropped": [ { "id": "…", "reason": "…" } ] } plan words that are not teachable as a word

`build` ships levels 1…k, where k is the last level such that every level up to it has a draft
covering all its plan words (as an item or as dropped). Items come out in plan order. Run the
validator afterwards: cd Packages/KoreanCore && swift test --filter ContentValidatorTests
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PLAN = ROOT / "scripts/content/level-plan.json"
DRAFTS = ROOT / "scripts/content/drafts"
CONTENT = ROOT / "Packages/KoreanCore/Sources/KoreanCore/Resources/content"
LEVELS = CONTENT / "levels"

ITEM_KEYS = ["id", "kind", "korean", "acceptedKorean", "wordClass", "meanings", "examples", "requires", "tags"]
MEANING_KEYS = ["primary", "accepted", "rejected", "recallHint", "note"]


def load_plan():
    return json.loads(PLAN.read_text(encoding="utf-8"))


def draft_path(level):
    return DRAFTS / f"level-{level:02d}.json"


def load_draft(level):
    """The draft, or None when it is missing or unreadable (e.g. being written by a drafter)."""
    path = draft_path(level)
    try:
        return json.loads(path.read_text(encoding="utf-8")) if path.exists() else None
    except (json.JSONDecodeError, UnicodeDecodeError):
        return None


def ordered_item(item):
    out = {key: item[key] for key in ITEM_KEYS if item.get(key) not in (None, [], {})}
    out["kind"] = item.get("kind", "word")
    out["meanings"] = {loc: {k: m[k] for k in MEANING_KEYS if m.get(k) not in (None, [], "")}
                       for loc, m in item["meanings"].items()}
    return {key: out[key] for key in ITEM_KEYS if key in out}


def check_draft(plan_level, draft):
    """Problems of a draft against its plan level; empty when it can ship."""
    problems = []
    planned = {e["id"]: e for e in plan_level["items"]}
    items = {i.get("id"): i for i in draft.get("items", [])}
    dropped = {d.get("id") for d in draft.get("dropped", [])}
    for pid in planned:
        if pid not in items and pid not in dropped:
            problems.append(f"missing {pid} ({planned[pid]['korean']})")
    for iid, item in items.items():
        if iid not in planned:
            problems.append(f"{iid} is not planned for this level")
        elif item.get("korean") != planned[iid]["korean"]:
            problems.append(f"{iid}: korean {item.get('korean')} != plan {planned[iid]['korean']}")
        if "de" not in item.get("meanings", {}):
            problems.append(f"{iid}: no German meaning")
    if not draft.get("title", {}).get("de"):
        problems.append("no title")
    return problems


def seed():
    """Writes drafts for the plan levels that consist of curated v1 words, keeping their text."""
    plan = load_plan()
    curated = {}
    for path in sorted(LEVELS.glob("level-*.json")):
        for item in json.loads(path.read_text(encoding="utf-8"))["items"]:
            curated[item["id"]] = item
    DRAFTS.mkdir(parents=True, exist_ok=True)
    for plan_level in plan["levels"]:
        entries = plan_level["items"]
        if not any(e["existing"] for e in entries):
            break
        path = draft_path(plan_level["level"])
        if path.exists():
            continue
        draft = {"level": plan_level["level"], "title": {"de": ""},
                 "items": [curated[e["id"]] for e in entries if e["existing"]], "dropped": []}
        path.write_text(json.dumps(draft, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"seeded {path.name}: {len(draft['items'])} curated words, {sum(not e['existing'] for e in entries)} to draft")


def status():
    plan = load_plan()
    shippable = True
    for plan_level in plan["levels"]:
        draft = load_draft(plan_level["level"])
        if draft is None:
            continue
        problems = check_draft(plan_level, draft)
        mark = "ok" if not problems else f"{len(problems)} problem(s): " + "; ".join(problems[:4])
        print(f"level {plan_level['level']:3d}: {len(draft.get('items', []))} items, {len(draft.get('dropped', []))} dropped – {mark}")
    print("drafted:", sum(1 for l in plan["levels"] if load_draft(l["level"])), "of", len(plan["levels"]))


def slice_level(level):
    plan_level = load_plan()["levels"][level - 1]
    others = {}
    for l in load_plan()["levels"]:
        for e in l["items"]:
            others.setdefault(e["korean"], []).append(f"{e['id']} (level {l['level']})")
    for e in plan_level["items"]:
        homonyms = [o for o in others[e["korean"]] if not o.startswith(e["id"] + " ")]
        print(json.dumps({k: e[k] for k in ("id", "korean", "wordClass", "hints", "existing") if k in e}
                         | ({"partsOfSpeech": e["partsOfSpeech"]} if "partsOfSpeech" in e else {})
                         | ({"homonyms": homonyms} if homonyms else {}), ensure_ascii=False))


def build(version):
    plan = load_plan()
    shipped = []
    for plan_level in plan["levels"]:
        draft = load_draft(plan_level["level"])
        if draft is None or check_draft(plan_level, draft):
            break
        by_id = {i["id"]: i for i in draft["items"]}
        items = [ordered_item(by_id[e["id"]]) for e in plan_level["items"] if e["id"] in by_id]
        shipped.append({"level": plan_level["level"], "title": draft["title"], "items": items})
    if not shipped:
        raise SystemExit("no level is complete; run status")
    for path in LEVELS.glob("level-*.json"):
        path.unlink()
    for level in shipped:
        (LEVELS / f"level-{level['level']:02d}.json").write_text(
            json.dumps(level, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    manifest = json.loads((CONTENT / "manifest.json").read_text(encoding="utf-8"))
    manifest["contentVersion"] = version
    manifest["levels"] = [{"number": l["level"], "file": f"levels/level-{l['level']:02d}.json"} for l in shipped]
    (CONTENT / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"built {len(shipped)} levels, {sum(len(l['items']) for l in shipped)} words, contentVersion {version}")


if __name__ == "__main__":
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    if command == "seed":
        seed()
    elif command == "status":
        status()
    elif command == "slice" and len(sys.argv) == 3:
        slice_level(int(sys.argv[2]))
    elif command == "build" and len(sys.argv) == 3:
        build(sys.argv[2])
    else:
        raise SystemExit(__doc__)
