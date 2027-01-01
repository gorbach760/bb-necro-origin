"""Build and verify the installable Battle Brothers ZIPs using Python 3.9+."""
import argparse
import hashlib
import io
import re
import sys
import wave
from collections import Counter
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import BadZipFile, ZipFile, ZipInfo, ZIP_STORED

ROOT = Path(__file__).resolve().parents[1]
MOD = "mod_necromancy_origin"
FIX = "legends_berserker_fix"
TRAINING = "mod_necromancy_training"
PRELOAD = {
    MOD: "scripts/!mods_preload/necromancy_origin.nut",
    FIX: "scripts/!mods_preload/mod_legends_berserker_fix.nut",
    TRAINING: "scripts/!mods_preload/necro_training.nut",
}


def collect(name):
    base = ROOT / "src" / name
    files = {}
    insensitive = set()
    for path in sorted(base.rglob("*")):
        if path.is_symlink():
            raise ValueError(f"Unexpected symlink {path}")
        if not path.is_file():
            continue
        relative = path.relative_to(base).as_posix()
        if path.suffix == ".nut" and relative.startswith(("scripts/", MOD + "/")):
            pass
        elif name == MOD and path.suffix == ".wav" and relative.startswith("sounds/"):
            pass
        elif name == MOD and path.suffix == ".png" and relative.startswith("gfx/"):
            pass
        elif name == FIX and relative == "README.txt":
            pass
        else:
            continue  # Never include local logs, backups or generated files.
        if relative.casefold() in insensitive:
            raise ValueError(f"Duplicate path on Windows: {relative}")
        insensitive.add(relative.casefold())
        files[relative] = path.read_bytes()
    return files


def validate(name, files):
    if PRELOAD[name] not in files:
        raise ValueError(f"Missing preload in {name}")
    for path, data in files.items():
        if not data:
            raise ValueError(f"Empty file: {path}")
        if path.endswith((".nut", ".txt")):
            data.decode("utf-8-sig")
        elif path.endswith(".png"):
            if not data.startswith(b"\x89PNG\r\n\x1a\n") or not data.endswith(b"IEND\xaeB`\x82"):
                raise ValueError(f"Invalid PNG: {path}")
        elif path.endswith(".wav"):
            with wave.open(io.BytesIO(data), "rb") as wav:
                params = wav.getparams()
                if (params.nchannels, params.sampwidth, params.framerate) != (1, 2, 44100):
                    raise ValueError(f"Expected mono 16-bit 44.1kHz PCM: {path}")
                if not params.nframes or len(wav.readframes(params.nframes)) != params.nframes * 2:
                    raise ValueError(f"Truncated WAV: {path}")

    if name == TRAINING:
        scenario = "scripts/scenarios/tactical/necro_training_scenario.nut"
        if scenario not in files or scenario[:-4].encode() not in files[PRELOAD[name]]:
            raise ValueError("Training scenario is missing or not linked from the menu")
        observer = "scripts/skills/effects/necro_training_observer.nut"
        if observer not in files or observer[:-4].encode() not in files[scenario]:
            raise ValueError("Training observer is missing or not attached to the drill")
        return
    if name != MOD:
        return
    scripts = "\n".join(data.decode("utf-8-sig") for file, data in files.items() if file.endswith(".nut"))
    code = re.sub(r"//[^\n]*", "", scripts)
    required = {MOD + "/load.nut", MOD + "/hooks/necro_hooks.nut",
                "scripts/necromancy_origin/core.nut", "scripts/necromancy_origin/inventory.nut",
                "scripts/necromancy_origin/risen_data.nut", "scripts/scenarios/world/necromancy_origin_scenario.nut"}
    for filename in re.findall(r'"([\w/!]+\.(?:png|wav))"', code):
        if Path(filename).name.startswith("necro_"):
            required.add(filename if filename.endswith(".wav") else "gfx/" + filename)
    for path in re.findall(r'"(scripts/[\w/]+)"', code):
        if Path(path).name.startswith(("necro_", "perk_necro_", "necromancy_origin")):
            required.add(path + ".nut")
    rows = re.findall(r'\baddRisen\("([^"]+)",\s*"([^"]+)",\s*(-?\d+)\)', code)
    if not rows or len(set(r[0] for r in rows)) != len(rows):
        raise ValueError("Missing or duplicated Risen type definitions")
    for _, _, icon in rows:
        if int(icon) >= 0:
            required.add("gfx/ui/backgrounds/background_risen_" + icon + ".png")
    for variant in range(1, 11):
        for suffix in ("", "_70x70"):
            required.add(f"gfx/ui/items/weapons/faction_banner/necro_noble_standard_{variant:02d}{suffix}.png")
    missing = sorted(required - files.keys())
    if missing:
        raise ValueError("Missing local assets or scripts: " + ", ".join(missing))


def verify(archive, files):
    with ZipFile(archive) as zf:
        if zf.namelist() != sorted(files) or zf.testzip() is not None:
            raise ValueError(f"Invalid archive structure or CRC: {archive}")
        for name, source in files.items():
            if zf.read(name) != source:
                raise ValueError(f"Archive differs from source: {name}")


def pack(archive, files):
    with ZipFile(archive, "w", compression=ZIP_STORED) as zf:
        for path, data in sorted(files.items()):
            entry = ZipInfo(path, date_time=(2026, 1, 1, 0, 0, 0))
            entry.create_system = 3
            entry.external_attr = 0o100644 << 16
            zf.writestr(entry, data)
    verify(archive, files)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=ROOT / "dist", help="Output directory")
    parser.add_argument("--check", action="store_true", help="Verify existing archives without writing")
    args = parser.parse_args()
    bundles = {name: collect(name) for name in PRELOAD}
    for name, files in bundles.items():
        validate(name, files)
    if not args.check:
        args.out.mkdir(parents=True, exist_ok=True)
        with TemporaryDirectory(dir=args.out) as tmp:
            for name, files in bundles.items():
                pack(Path(tmp) / (name + ".zip"), files)
            for archive in sorted(Path(tmp).glob("*.zip")):
                archive.replace(args.out / archive.name)
    for name, files in bundles.items():
        archive = args.out / (name + ".zip")
        verify(archive, files)
        counts = Counter(Path(path).suffix for path in files)
        print(f"{archive.name}  {len(files)} files  {dict(counts)}")
        print("SHA256  " + hashlib.sha256(archive.read_bytes()).hexdigest())


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, BadZipFile, wave.Error, EOFError) as exc:
        sys.exit(str(exc))
