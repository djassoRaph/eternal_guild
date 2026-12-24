"""Builds what the lines desk shows: every spoken line of the game, in reading order, with its scene.

    python tools/lines_desk/build_content.py

Reads data/dialogue/**/*.dialogue, data/dialogue/speakers.json and scenes.json (who, when, which picture), and writes
tools/lines_desk/build/data/content.json and build/data/img/*.webp. It changes nothing in the game.

A line's id is made from its file, its title and its words, so it stays the same when other lines move. When a line's
words change in the game it becomes a new line, and the suggestions made on the old words stay in the database.
It stops if a title of the game is missing from scenes.json, so no conversation can be left out by accident.
"""
import hashlib
import json
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
GAME = HERE.parent.parent
DIALOGUE = GAME / "data" / "dialogue"
SHOTS = GAME.parent / "eternal_guild_art" / "shots"
OUT = HERE / "build" / "data"

# The game's slots, as a reader sees them, with an example for the preview.
SLOTS = {
    "bridge.about": ("the one who died", "Mira"),
    "bridge.adventurers_hired": ("how many you hired", "4"),
    "bridge.companion": ("who went along", "Thara"),
    "bridge.day": ("the day", "6"),
    "bridge.disturbance_subject": ("who died", "Mira"),
    "bridge.job_said": ("the job", "the slimes"),
    "bridge.other": ("another adventurer", "Garrick"),
    "bridge.place": ("the place", "Hollow Ford"),
    "bridge.reputation_tier": ("your reputation", "Known"),
    "bridge.sent_name": ("who you sent", "Garrick"),
    "bridge.waited": ("days waited", "3"),
}

# The game's conditions, in plain words. `else` is worked out from the branch it follows.
CONDITIONS = {
    "bridge.deaths_this_run > 0": ("If one of yours has died", "If nobody has died yet"),
    "bridge.reputation_tier_index >= 1": ("If the guild is known", "If nobody knows the guild"),
    'bridge.day_phase == "evening"': ("In the evening", "By day"),
    'bridge.day_phase == "dusk"': ("At dusk", "In the evening"),
    'bridge.companion != ""': ("If someone went along", "If they went alone"),
    "bridge.went_along": ("If they were there when it happened", "If they stayed home"),
    'bridge.sent_name != ""': ("If you sent someone else", "If nobody has been sent"),
    "bridge.seamstress_visits == 0": ("The first time you meet", "When you've met before"),
    'bridge.place != ""': ("If the place has a name", "If it doesn't"),
    'bridge.other != ""': ("If someone else is in the hall", "If nobody else is"),
    'bridge.disturbance_subject != ""': ("If the game knows who died", "If it doesn't"),
    "bridge.day >= 5": ("From day 5", "Before day 5"),
    "bridge.adventurers_hired > 0": ("If you've hired someone", "If you haven't hired anyone"),
    'bridge.can_afford("pay")': ("Only if you can pay", ""),
    'bridge.can_afford("drink")': ("Only if you can pay", ""),
}


def plain(text: str) -> str:
    """The game's {{bridge.x}} slots as {words}."""
    def slot(m):
        key = m.group(1).strip()
        if key not in SLOTS:
            sys.exit(f"build_content: no words for the slot {key} (add it to SLOTS)")
        return "{%s}" % SLOTS[key][0]
    return re.sub(r"\{\{([^}]*)\}\}", slot, text)


def line_id(file: str, title: str, raw: str, seen: dict) -> str:
    base = hashlib.sha1(f"{file}|{title}|{raw}".encode("utf-8")).hexdigest()[:12]
    seen[base] = seen.get(base, 0) + 1
    return base if seen[base] == 1 else f"{base}-{seen[base]}"


def parse(path: Path) -> dict:
    """title -> its lines and replies in file order: {kind, id, speaker, text, see, when, depth, src}."""
    file = path.relative_to(GAME).as_posix()
    titles, title, seen = {}, None, {}
    stack = []   # open conditions: [indent, words, chain]
    for number, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not raw.strip() or raw.lstrip().startswith("#"):
            continue
        indent = len(raw) - len(raw.lstrip("\t"))
        body = raw.strip()
        if body.startswith("~ "):
            title, stack = body[2:].strip(), []
            titles[title] = []
            continue
        branch = re.match(r"^(if|elif|else)\b\s*(.*)$", body)
        if branch:
            while stack and stack[-1][0] > indent:
                stack.pop()
            last = stack.pop() if stack and stack[-1][0] == indent and branch.group(1) != "if" else None
            if branch.group(1) == "else":
                words = last[2] if last else ""
                stack.append([indent, words, ""])
            else:
                cond = branch.group(2).strip()
                if cond.startswith("bridge.seamstress_gift"):
                    stack.append([indent, "", ""])   # only jumps, no words of their own
                    continue
                if cond not in CONDITIONS:
                    sys.exit(f"build_content: no words for the condition {cond} ({file}:{number})")
                yes, no = CONDITIONS[cond]
                if "dusk" in cond and last and last[1] == "In the evening":
                    no = "By day"
                stack.append([indent, yes, no])
            continue
        while stack and stack[-1][0] >= indent:
            stack.pop()
        if body.startswith(("do ", "=>")):
            continue
        when = stack[-1][1] if stack else ""
        # Nested ifs never shift a line's depth: depth counts replies only.
        depth = indent - len(stack)
        if body.startswith("- "):
            text = body[2:]
            cond = re.search(r"\s*\[if ([^\]]*)\]\s*", text)
            if cond:
                when = CONDITIONS[cond.group(1).strip()][0]
                text = text[:cond.start()] + text[cond.end():]
            text = text.strip()
            titles[title].append({"kind": "reply", "id": line_id(file, title, body, seen), "speaker": "", "text": plain(text),
                                  "see": False, "when": when, "depth": depth, "src": [file, title, number, text]})
            continue
        said = re.match(r"^([A-Z][A-Za-z' ]*?): (.*)$", body)
        if not said:
            sys.exit(f"build_content: what is this line? {file}:{number}: {body}")
        text = said.group(2).strip()
        see = text.startswith("[i]") and text.endswith("[/i]")
        shown = text[3:-4] if see else text
        titles[title].append({"kind": "line", "id": line_id(file, title, body, seen), "speaker": said.group(1), "text": plain(shown),
                              "see": see, "when": when, "depth": depth, "src": [file, title, number, shown]})
    return titles


def background(name: str, spec: dict) -> None:
    """One picture, 1920 x 1080 in, 1600 wide out. A shorter shot is filled at the top: the box is measured from below."""
    im = Image.open(SHOTS / spec["shot"]).convert("RGB")
    if im.size[0] != 1920:
        sys.exit(f"build_content: {spec['shot']} is {im.size}, not 1920 wide")
    if im.size[1] < 1080:
        full = Image.new("RGB", (1920, 1080))
        gap = 1080 - im.size[1]
        full.paste(im.crop((0, 0, 1920, 1)).resize((1920, gap)), (0, 0))
        full.paste(im, (0, gap))
        im = full
    # The HUD's bar stays, its words go: only scraps of them would show on each side of the window.
    ImageDraw.Draw(im).rectangle((22, 1014, 1898, 1060), fill=im.getpixel((284, 1018)))
    im.resize((1600, 900), Image.LANCZOS).save(OUT / "img" / f"scene_{name}.webp", quality=82, method=6)


def face(name: str, spec: dict) -> bool:
    """A face: the game's own portrait, or the one drawn in a shot (the hired, whose faces the game picks)."""
    if "portrait" in spec:
        im = Image.open(GAME / spec["portrait"]).convert("RGBA")
        flat = Image.new("RGBA", im.size, (20, 19, 18, 255))
        flat.alpha_composite(im)
        im = flat.convert("RGB")
    elif "face_in" in spec:
        im = Image.open(SHOTS / spec["face_in"]).convert("RGB").crop((314, 774, 570, 1030))
    else:
        return False
    im.resize((256, 256), Image.NEAREST if im.size[0] < 256 else Image.LANCZOS).save(OUT / "img" / f"face_{name}.webp", quality=90, method=6)
    return True


def main() -> None:
    scenes = json.loads((HERE / "scenes.json").read_text(encoding="utf-8"))
    speakers = json.loads((DIALOGUE / "speakers.json").read_text(encoding="utf-8"))["speakers"]
    (OUT / "img").mkdir(parents=True, exist_ok=True)
    for old in (OUT / "img").glob("*.webp"):
        old.unlink()

    files = {p.relative_to(DIALOGUE).as_posix(): parse(p) for p in sorted(DIALOGUE.rglob("*.dialogue"))}
    left = {(f, t) for f, titles in files.items() for t in titles}

    for name, spec in scenes["backgrounds"].items():
        background(name, spec)

    people, count, lines_total = [], 0, 0
    for person in scenes["people"]:
        speaker = speakers.get(person.get("speaker", ""), {})
        spec = dict(person)
        if "face_in" not in spec and speaker.get("portrait"):
            art = speaker["portrait"].replace("res://", "")
            if (GAME / art).exists():
                spec["portrait"] = art
        name = person.get("name") or speaker.get("name", person["id"])
        talks = []
        for talk in person["talks"]:
            parts = []
            for entry in talk["titles"]:
                title, label = (entry, "") if isinstance(entry, str) else entry
                key = (person["file"], title)
                if key not in left:
                    sys.exit(f"build_content: {key} is named twice in scenes.json, or is not in the game")
                left.discard(key)
                rows = files[person["file"]][title]
                lines_total += len(rows)
                parts.append({"label": label, "rows": rows})
            talks.append({"id": talk["id"], "name": talk["name"], "when": talk["when"], "scene": talk.get("scene", person["scene"]),
                          "shown_as": talk.get("shown_as", ""), "parts": parts})
            count += 1
        people.append({"id": person["id"], "name": name, "about": person["about"], "colour": speaker.get("colour", person.get("colour", "#4b4f3a")),
                       "initials": "".join(w[0] for w in name.split()[:2]).upper(), "face": face(person["id"], spec), "talks": talks})
    if left:
        sys.exit("build_content: not in scenes.json: " + ", ".join(f"{f} ~ {t}" for f, t in sorted(left)))

    ids = [r["id"] for p in people for t in p["talks"] for part in t["parts"] for r in part["rows"]]
    if len(ids) != len(set(ids)):
        sys.exit("build_content: two lines share an id")
    content = {"people": people, "slots": {v[0]: v[1] for v in SLOTS.values()}, "limit": 150}
    (OUT / "content.json").write_text(json.dumps(content, ensure_ascii=False, separators=(",", ":")), encoding="utf-8", newline="\n")
    # The door is seen before anybody has come in, so its two pictures sit with the page.
    (HERE / "site" / "gate.webp").write_bytes((OUT / "img" / "scene_fire.webp").read_bytes())
    Image.open(GAME / "assets/characters/portraits/npc/bartender.png").convert("RGB").save(HERE / "site" / "gate_face.webp", quality=90, method=6)
    size = sum(f.stat().st_size for f in (OUT / "img").glob("*.webp")) / 1e6
    print(f"{len(people)} people, {count} conversations, {lines_total} lines and replies; {size:.1f} MB of pictures")


if __name__ == "__main__":
    main()
