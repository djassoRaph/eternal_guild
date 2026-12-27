# The contract scroll's pictures (asset row N12): cuts each picked 16:9 mission picture to the scroll's wide strip.
#   python tools/ui/make_mission_pictures.py            writes assets/ui/missions/mission_<id>.jpg (28)
#   python tools/ui/make_mission_pictures.py sheet.jpg  also writes one sheet of them all, to look at
# Then import them: Godot --headless --path . --import
# The strip is twice the scroll's 576 x 210, so it stays sharp. TOP: how far down the strip starts, 0 = the picture's top,
# 1 = its bottom. The scroll trims the strip from both sides on a small window, so the subject sits near its middle.
import json, os, sys
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
PICKED = os.path.join(os.path.dirname(GAME), "eternal_guild_art", "picked")
OUT = os.path.join(GAME, "assets", "ui", "missions")
SIZE = (1152, 420)
TOP = {
    "slime_extermination": 0.18, "herb_collection": 0.75, "urgent_message": 0.55, "goblin_patrol": 0.45,
    "merchant_escort_short": 0.48, "missing_caravan": 0.60, "diplomatic_package": 0.38, "bridge_repair": 0.45,
    "noble_caravan": 0.60, "refugee_escort": 0.70, "spy_network": 0.50, "supply_run": 0.36,
    "rare_ore_mining": 0.25, "watchtower_construction": 0.15, "bandit_camp": 0.60, "ancient_artifact": 0.30,
    "fortress_reinforcement": 0.45, "dragon_reconnaissance": 0.55, "demon_cult_investigation": 0.60,
}
# The strange places' nine quests (2026-12-27): three views cut from each place's one wide picture.
# mission: (picked picture, left, top, width), as parts of the picture's width.
VIEWS = {
    "roofs_to_carry": ("place_stone_mushrooms", 0.275, 0.350, 0.500), "twelve_roofs": ("place_stone_mushrooms", 0.250, 0.205, 0.690),
    "house_on_mushroom": ("place_stone_mushrooms", 0.0, 0.0, 1.0), "salt_raking": ("place_purple_lake", 0.120, 0.270, 0.545),
    "cart_in_salt": ("place_purple_lake", 0.480, 0.257, 0.480), "cracking_pillar": ("place_purple_lake", 0.290, 0.004, 0.655),
    "water_carrying": ("place_fallen_colossus", 0.110, 0.325, 0.510), "pond_quarrel": ("place_fallen_colossus", 0.300, 0.080, 0.600),
    "under_the_hand": ("place_fallen_colossus", 0.055, 0.040, 0.500),
}


def main():
    with open(os.path.join(GAME, "data", "missions", "mission_types.json"), encoding="utf-8") as f:
        ids = [t["id"] for t in json.load(f)["mission_templates"]]
    assert sorted(ids) == sorted([*TOP, *VIEWS]), "one framing per mission template: %s" % (set(ids) ^ {*TOP, *VIEWS})
    os.makedirs(OUT, exist_ok=True)
    strips = []
    for mission in ids:
        name, left, down, part = VIEWS.get(mission, ("mission_%s" % mission, 0.0, 0.0, 1.0))
        art = Image.open(os.path.join(PICKED, name + ".png")).convert("RGB")   # JPEGs named .png
        wide = round(art.width * part)
        high = round(wide * SIZE[1] / SIZE[0])
        x = round(art.width * left)
        top = round(art.width * down) if mission in VIEWS else round((art.height - high) * TOP[mission])
        strip = art.crop((x, top, x + wide, top + high)).resize(SIZE, Image.LANCZOS)
        strip.save(os.path.join(OUT, "mission_%s.jpg" % mission), quality=92, subsampling=0)
        strips.append((mission, strip))
    print(len(strips), "pictures,", sum(os.path.getsize(os.path.join(OUT, n)) for n in os.listdir(OUT) if n.endswith(".jpg")) // 1024, "KB")
    if len(sys.argv) > 1:
        w, h = SIZE[0] // 2, SIZE[1] // 2
        sheet = Image.new("RGB", (3 * (w + 12) + 12, ((len(strips) + 2) // 3) * (h + 34) + 12), (222, 204, 160))
        draw = ImageDraw.Draw(sheet)
        for i, (mission, strip) in enumerate(strips):
            x, y = 12 + (i % 3) * (w + 12), 12 + (i // 3) * (h + 34)
            sheet.paste(strip.resize((w, h), Image.LANCZOS), (x, y))
            draw.text((x + 2, y + h + 4), mission, fill=(40, 26, 14))
        sheet.save(sys.argv[1], quality=88)


main()
