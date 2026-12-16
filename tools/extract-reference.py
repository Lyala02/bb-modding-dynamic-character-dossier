"""Extract local test references into this repository; game inputs are read-only."""
import argparse
import os
from pathlib import Path
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[1]
UI_ART = {
    "ui/extern/iCheck/icheck.min.js",
    "ui/extern/iCheck/skins/flat/orange.css", "ui/extern/iCheck/skins/flat/orange.png",
    "ui/extern/iCheck/skins/flat/orange@2x.png",
    "ui/keys.js", "ui/globals.js", "ui/assets.js",
    "ui/controls/input.js", "ui/controls/input.css",
    "ui/controls/popup_dialog.js", "ui/controls/popup_dialog.css",
    "ui/fonts.css", "gfx/ui/skin/popup_background_600x300.png",
    "gfx/ui/skin/button_02_default.png", "gfx/ui/skin/button_02_hovered.png",
    "gfx/ui/skin/button_02_pressed.png", "gfx/ui/skin/button_02_inactive.png.png",
    "gfx/ui/skin/button_01_inactive.png",
    "gfx/ui/skin/button_01_default.png", "gfx/ui/skin/button_01_hovered.png",
    "gfx/ui/skin/button_01_pressed.png",
    "gfx/ui/skin/button_tab_default.png", "gfx/ui/skin/button_tab_hovered.png",
    "gfx/ui/skin/button_tab_inactive.png",
    "gfx/ui/perks/selection_frame.png",
    "gfx/ui/skin/icon_cross.png",
    "gfx/ui/icons/obituary.png",
    "gfx/ui/icons/contract_scroll.png",
    "gfx/ui/tooltips/money.png",
    "ui/helper.js", "gfx/ui/icons/asset_daily_money.png", "gfx/ui/icons/asset_daily_food.png",
    "gfx/ui/icons/icon_contract_swords.png", "gfx/ui/icons/ambition.png",
    "gfx/ui/icons/kills.png", "gfx/ui/icons/days_wounded.png",
    "gfx/ui/skin/icon_retreat.png", "gfx/ui/icons/melee_skill.png", "gfx/ui/icons/ranged_skill.png",
    "gfx/ui/icons/melee_defense.png", "gfx/ui/icons/ranged_defense.png", "gfx/ui/icons/bravery.png",
    "gfx/ui/icons/fatigue.png", "gfx/ui/icons/initiative.png", "gfx/ui/icons/special.png", "gfx/ui/icons/perks.png",
    "gfx/ui/skin/dialog_background_01.png", "gfx/ui/skin/line_gold.png",
}
SCRIPTS = {
    "scripts/states/world/asset_manager", "scripts/skills/backgrounds/character_background",
    "scripts/skills/backgrounds/hedge_knight_background", "scripts/ui/screens/world/world_game_finish_screen",
    "scripts/items/special/fountain_of_youth_item",
    "scripts/entity/tactical/entity", "scripts/entity/tactical/actor", "scripts/entity/tactical/player",
    "scripts/states/tactical_state", "scripts/states/world_state", "scripts/skills/skill_container",
    "scripts/skills/injury/injury", "scripts/skills/injury_permanent/missing_eye_injury", "scripts/skills/injury_permanent/permanent_injury", "scripts/skills/special/stats_collector",
    "scripts/ui/screens/character/character_screen", "scripts/ui/global/data_helper", "scripts/ui/global/menu_stack",
    "scripts/tools/tag_collection", "scripts/tools/weak_table_ref",
    "scripts/config/global", "scripts/config/factions", "scripts/config/character", "scripts/config/perks", "scripts/skills/skill",
    "scripts/skills/effects/dodge_effect",
    "scripts/statistics/statistics_manager", "scripts/entity/tactical/player_corpse_stub",
    "scripts/ui/screens/world/world_obituary_screen",
    "scripts/config/tactical", "scripts/entity/tactical/tactical_entity_manager", "scripts/contracts/contracts/arena_contract", "scripts/contracts/contract",
    "scripts/events/event", "scripts/items/item_container",
}
SCRIPTS.update(['scripts/config/character', 'scripts/config/factions', 'scripts/config/global', 'scripts/config/tactical', 'scripts/contracts/contract', 'scripts/contracts/contracts/arena_contract', 'scripts/entity/tactical/actor', 'scripts/entity/tactical/entity', 'scripts/entity/tactical/player', 'scripts/entity/tactical/player_corpse_stub', 'scripts/entity/tactical/tactical_entity_manager', 'scripts/events/event', 'scripts/items/item_container', 'scripts/skills/actives/shieldwall', 'scripts/skills/effects/berserker_rage_effect', 'scripts/skills/injury/injury', 'scripts/skills/injury_permanent/missing_eye_injury', 'scripts/skills/injury_permanent/permanent_injury', 'scripts/skills/perks/perk_berserk', 'scripts/skills/perks/perk_killing_frenzy', 'scripts/skills/perks/perk_lone_wolf', 'scripts/skills/skill', 'scripts/skills/skill_container', 'scripts/skills/special/stats_collector', 'scripts/states/tactical_state', 'scripts/states/world_state', 'scripts/statistics/statistics_manager', 'scripts/tools/tag_collection', 'scripts/tools/weak_table_ref', 'scripts/ui/global/data_helper', 'scripts/ui/global/menu_stack', 'scripts/ui/screens/character/character_screen', 'scripts/ui/screens/tactical/tactical_combat_result_screen', 'scripts/ui/screens/world/world_obituary_screen'])

def io_path(path):
    # Keep ordinary resolved paths for containment checks and the native CLI;
    # use Windows extended paths only for our own filesystem operations.
    return Path("\\\\?\\" + str(path)) if os.name == "nt" else path


def target(base, name):
    name = name.replace("\\", "/")
    if name.startswith("/") or ":" in name or ".." in name.split("/"):
        raise ValueError("Unsafe archive member")
    out = (base / name).resolve()
    if not out.is_relative_to(base.resolve()):
        raise ValueError("Archive member escapes reference directory")
    io_path(out).parent.mkdir(parents=True, exist_ok=True)
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game-data", type=Path, required=True)
    parser.add_argument("--tools", type=Path, required=True, help="Directory containing bbsq.exe and nutcracker.exe")
    parser.add_argument("--output", type=Path, default=ROOT / "artifacts/reference/dossier")
    args = parser.parse_args()
    dest = args.output.resolve()
    if not dest.is_relative_to((ROOT / "artifacts/reference").resolve()):
        parser.error("Output must stay below this repo's artifacts/reference")
    archives = sorted(args.game_data.glob("data_*.dat"))
    if not archives:
        parser.error("No native game archives found")
    found = set()
    for archive_path in archives:
        with zipfile.ZipFile(archive_path) as archive:
            for name in archive.namelist():
                script = name.removesuffix(".cnut")
                if script not in SCRIPTS and not name.startswith("ui/") and name not in UI_ART:
                    continue
                if name.endswith("/"): continue
                out = target(dest / "vanilla", name)
                io_path(out).write_bytes(archive.read(name))
                if script not in SCRIPTS: continue
                result = subprocess.run([str(args.tools / "bbsq.exe"), "-d", str(out)], capture_output=True, check=True)
                result = subprocess.run([str(args.tools / "nutcracker.exe"), str(out)], capture_output=True, check=True)
                source = result.stdout.decode("utf-8")
                if not source.strip() or source.startswith("Error"):
                    raise RuntimeError("Decompilation failed: " + name)
                io_path(out.with_suffix(".nut")).write_text(source, encoding="utf-8")
                found.add(script)
    if SCRIPTS - found:
        raise RuntimeError("Missing native scripts: " + ", ".join(sorted(SCRIPTS - found)))
    for pattern, folder in [("mod_msu*.zip", "msu"), ("mod_modern_hooks*.zip", "modern_hooks")]:
        inputs = sorted(args.game_data.glob(pattern))
        if len(inputs) != 1:
            raise ValueError("Select an installation with exactly one " + pattern)
        with zipfile.ZipFile(inputs[0]) as archive:
            for name in archive.namelist():
                if name.endswith((".nut", ".js", ".css")):
                    io_path(target(dest / folder, name)).write_bytes(archive.read(name))
    print("Extracted references: " + str(dest))


if __name__ == "__main__":
    main()
