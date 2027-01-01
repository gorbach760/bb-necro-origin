"""Run the current mod against local vanilla and Legends 19.4.17 reference scripts."""
import argparse
import json
import re
import subprocess
import sys
from contextlib import nullcontext
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import BadZipFile, ZipFile

HERE = Path(__file__).resolve().parent


def scripts(folder):
    return {p.relative_to(folder).as_posix(): p.read_text(encoding="utf-8-sig")
            for p in sorted(folder.rglob("*.nut"))}


def read_inputs(path):
    mod = scripts(HERE.parent / "src/mod_necromancy_origin")
    fix = scripts(HERE.parent / "src/legends_berserker_fix")
    training = scripts(HERE.parent / "src/mod_necromancy_training")
    if path is None:
        return mod, fix, training, None
    with (nullcontext(None) if path.is_dir() else ZipFile(path)) as full:
        def ref(file):
            data = ((path / file).read_bytes() if full is None
                    else full.read("necro_mod/references/" + file))
            return data.decode("utf-8-sig")

        code = re.sub(r"//[^\n]*", "", "\n".join([*mod.values(), *fix.values(), *training.values()]))
        paths = {p for p in re.findall(r'"(scripts/[\w/]+)"', code) if not p.endswith("/")}
        hooks = {"scripts/" + p for p in re.findall(r'mods_hookExactClass\("([\w/]+)"', code)}
        hooks.update("scripts/skills/actives/" + p for p in ("shoot_bolt", "quick_shot", "aimed_shot", "reload_bolt"))
        donors = {"scripts/skills/backgrounds/" + p
                  for p in re.findall(r'\baddRisen\("[^"]+",\s*"([^"]+)"', code)}
        missing = []
        for script in sorted(paths | hooks | donors):
            filename = script + ".nut"
            if filename in mod or filename in fix or filename in training:
                continue
            for kind in ("vanilla", "legends"):
                try:
                    ref(kind + "/" + filename)
                    break
                except (KeyError, FileNotFoundError):
                    pass
            else:
                missing.append(filename)
        if missing:
            raise ValueError("Missing scripts: " + ", ".join(missing))
        print(f"Paths OK: {len(paths)} script paths, {len(hooks)} hook targets, {len(donors)} donors.", flush=True)
        parts = {}

        def excerpt(name, file, start, end):
            lines = ref(file).split("\n")
            parts[name] = "\n".join(lines[start - 1:end])

        cfg = "vanilla/scripts/config/character.nut"
        excerpt("corpseConfig", cfg, 132, 154)
        excerpt("attributes", cfg, 217, 261)
        excerpt("slots", cfg, 435, 455)
        excerpt("levelcap", "legends/mod_legends/hooks/config/character.nut", 1, 1)
        excerpt("footstats", "legends/mod_legends/hooks/config/faction_military.nut", 1, 2)
        excerpt("donor", "legends/scripts/skills/backgrounds/legend_noble_shield.nut", 60, 81)
        excerpt("perkinit", "legends/mod_legends/hooks/skills/backgrounds/character_background.nut", 91, 94)
        perks = "legends/mod_legends/hooks/skills/backgrounds/character_background.nut"
        excerpt("serialize", perks, 1740, 1833)
        excerpt("build", perks, 1271, 1365)
        excerpt("getperk", perks, 832, 929)
        excerpt("perkdefs", "legends/mod_legends/config/perks_tree.nut", 114, 159)
        excerpt("use", "vanilla/scripts/skills/skill.nut", 600, 677)
        excerpt("resurrect", "vanilla/scripts/entity/tactical/actor.nut", 3688, 3708)
        excerpt("pickup", "vanilla/scripts/entity/tactical/actor.nut", 3569, 3618)
        excerpt("bowid", "vanilla/scripts/items/weapons/hunting_bow.nut", 33, 36)
        excerpt("bowmax", "vanilla/scripts/items/weapons/weapon.nut", 108, 111)
        excerpt("shot", "vanilla/scripts/skills/actives/quick_shot.nut", 124, 142)
        excerpt("remove", "vanilla/scripts/skills/skill_container.nut", 102, 140)
        excerpt("gettype", "vanilla/scripts/skills/skill_container.nut", 326, 339)
        excerpt("detach", "vanilla/scripts/items/item.nut", 490, 494)
        excerpt("zombie", "vanilla/scripts/entity/tactical/enemies/zombie.nut", 398, 529)
        excerpt("rotten", "legends/scripts/skills/traits/legend_rotten_flesh_trait.nut", 137, 152)
        parts["container"] = ref("vanilla/scripts/items/item_container.nut")
        parts["core"] = mod["scripts/necromancy_origin/core.nut"]
        parts["inventory"] = mod["scripts/necromancy_origin/inventory.nut"]
        parts["risen"] = mod["scripts/skills/backgrounds/necro_risen_background.nut"]
        parts["world"] = mod["scripts/scenarios/world/necromancy_origin_scenario.nut"]
        parts["traits"] = mod["scripts/skills/traits/necro_one_with_the_sword_trait.nut"]
        parts["perm"] = mod["scripts/skills/actives/necro_permanent_resurrection_skill.nut"]
        parts["raise"] = mod["scripts/skills/actives/necro_raise_dead_skill.nut"]
        parts["rip"] = mod["scripts/skills/actives/necro_soul_rip_skill.nut"]
        parts["penalty"] = mod["scripts/skills/effects/necro_undead_penalty_effect.nut"]
        parts["hooks"] = mod["mod_necromancy_origin/hooks/necro_hooks.nut"]
        parts["stance"] = mod["scripts/ai/tactical/behaviors/necro_ai_weapon_stance.nut"]
        parts["cohesion"] = mod["scripts/skills/effects/necro_unnatural_cohesion_effect.nut"]
        parts["fix"] = fix["scripts/!mods_preload/mod_legends_berserker_fix.nut"]
        parts["table"] = mod["scripts/necromancy_origin/risen_data.nut"]
        parts["protect"] = mod["scripts/ai/tactical/behaviors/necro_ai_protect_ranged.nut"]
        parts["rescue"] = mod["scripts/ai/tactical/behaviors/necro_ai_rescue_rotation.nut"]
        excerpt("kbCheck", "vanilla/scripts/skills/actives/knock_back.nut", 88, 147)
        excerpt("rotationCheck", "vanilla/scripts/skills/actives/rotation.nut", 78, 98)
        excerpt("control", "vanilla/scripts/entity/tactical/actor.nut", 416, 419)
        excerpt("bolt", "vanilla/scripts/skills/actives/shoot_bolt.nut", 129, 147)
        excerpt("aim", "vanilla/scripts/skills/actives/aimed_shot.nut", 128, 146)
        excerpt("reload", "vanilla/scripts/skills/actives/reload_bolt.nut", 84, 102)
        parts["legendsReload"] = ref("legends/mod_legends/hooks/skills/actives/reload_bolt.nut")
        excerpt("grantPerks", "legends/mod_legends/helper/skills/perks.nut", 1, 57)
        excerpt("grantActives", "legends/mod_legends/helper/skills/actives.nut", 1, 87)
        parts["menu"] = ref("legends/mod_legends/hooks/states/main_menu_state.nut")
        parts["trainingPreload"] = training["scripts/!mods_preload/necro_training.nut"]
        parts["observer"] = training["scripts/skills/effects/necro_training_observer.nut"]
        parts["trainingScene"] = training["scripts/scenarios/tactical/necro_training_scenario.nut"]
        return mod, fix, training, parts


def compile_scripts(sq, mod, fix, training, work):
    for collection in (mod, fix, training):
        for name, script in collection.items():
            unit = work / "unit.nut"
            target = work / "unit.cnut"
            unit.write_text(script, encoding="utf-8")
            target.unlink(missing_ok=True)
            run = subprocess.run(
                [sq, "-c", "-o", target.name, unit.name],
                cwd=work, capture_output=True, timeout=10
            )
            if run.returncode or not target.is_file() or not target.stat().st_size:
                error = (run.stdout + run.stderr).decode(errors="replace")
                sys.exit(f"Ошибка компиляции {name}\n{error}")
    print(f"Syntax OK: {len(mod)} + {len(fix)} + {len(training)} scripts.", flush=True)


def run_smoke(sq, mod, fix, training, work, parts):
    for prefix, data in [("", mod), ("hotfix", fix), ("training", training)]:
        for path, src in data.items():
            dest = work / prefix / path
            dest.parent.mkdir(exist_ok=True, parents=True)
            dest.write_text(src, encoding="utf-8")
    scripts_to_load = [p for p in mod if p.startswith("scripts/") and "/!mods_preload/" not in p]
    smoke = (HERE / "smoke.nut").read_text(encoding="utf-8")
    if parts is not None:
        grants = parts.pop("grantPerks") + "\n" + parts.pop("grantActives")
        smoke = smoke.replace("/*@grants*/", grants)
    (work / "smoke.nut").write_text(smoke.replace("/*@scripts*/", json.dumps(scripts_to_load)), encoding="utf-8")
    run = subprocess.run([sq, "smoke.nut"], cwd=work, capture_output=True, timeout=10)
    print((run.stdout + run.stderr).decode(errors="replace"), end="", flush=True)
    if run.returncode or b"SMOKE OK" not in run.stdout or run.stderr:
        sys.exit("Smoke test failed")


def run_probes(sq, parts, work):
    src = (HERE / "cases.nut").read_text(encoding="utf-8")
    src = src.replace("/*@training*/", (HERE / "training.nut").read_text(encoding="utf-8"))
    for name, text in parts.items():
        marker = "/*@" + name + "*/"
        if src.count(marker) != 1:
            raise ValueError(f"Не найден однозначный маркер {marker}")
        src = src.replace(marker, text + "\n")
    if "/*@" in src:
        raise ValueError("Неизвестный фрагмент кода в тестах")
    (work / "run.nut").write_text(src, encoding="utf-8")
    run = subprocess.run([sq, "run.nut"], cwd=work, capture_output=True, timeout=25)
    output = run.stdout.decode(errors="replace")
    print(output, end="")
    if run.stderr:
        print(run.stderr.decode(errors="replace"), file=sys.stderr)
    if run.returncode or "END OF PROBES" not in output or run.stderr:
        sys.exit("Прогон прерван. Проверьте сообщение интерпретатора выше.")

    if "CHECK " in output:
        sys.exit("Failed regression checks")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("archive", type=Path, nargs="?", help="Папка references или исходный ZIP с ней")
    cli.add_argument("--sq", type=Path, required=True, help="Путь к компилятору Squirrel 3.2")
    args = cli.parse_args()
    sq = str(args.sq.resolve())
    mod, fix, training, parts = read_inputs(args.archive)
    version = subprocess.run([sq, "-v"], capture_output=True, timeout=5)
    if b"Squirrel 3.2" not in version.stdout + version.stderr:
        sys.exit("Нужен Squirrel 3.2. Проверьте --sq.")
    with TemporaryDirectory(prefix="necro_check_") as folder:
        work = Path(folder)
        compile_scripts(sq, mod, fix, training, work)
        run_smoke(sq, mod, fix, training, work, parts)
        if parts is not None:
            run_probes(sq, parts, work)
        else:
            print("Integration tests skipped. Provide a local references directory or archive to run them.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, BadZipFile, subprocess.TimeoutExpired) as error:
        sys.exit(str(error))
