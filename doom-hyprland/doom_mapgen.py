#!/usr/bin/env python3
"""
Builds world.pk3 from real fan-made maps (freedm.wad + freedoom2.wad) converted via wad_remix.py.
Pure Doom textures, zero shaders, interconnected stitched wings + 12 MAP slots for seamless
in-engine directory traversal.
"""
import hashlib
import os
import zipfile
from pathlib import Path

from wad_remix import build_unified_world_slots

BASE_DIR = Path(__file__).resolve().parent
PK3_BASE = BASE_DIR / "pk3_base"
RUNTIME_DIR = BASE_DIR / "runtime"

SKIES = ["SKY1", "SKY2", "SKY3"]
MUSICS = ["D_RUNNIN", "D_STALKS", "D_COUNTD", "D_BETWEE", "D_DOOM", "D_THE_DA", "D_SHAWN", "D_DDTBLU", "D_IN_CIT", "D_DEAD"]


def human_size(sz: int) -> str:
    if sz < 1024:
        return f"{sz}B"
    if sz < 1024 * 1024:
        return f"{sz // 1024}K"
    if sz < 1024 ** 3:
        return f"{sz / (1024 * 1024):.1f}M"
    return f"{sz / (1024 ** 3):.1f}G"


def classify_file(p: Path) -> tuple[str, str]:
    """Return (enemy_tier_code, category_tag) for a filesystem entry."""
    ext = p.suffix.lower()
    try:
        sz = p.stat().st_size
    except OSError:
        sz = 0
    is_exec = os.access(p, os.X_OK)

    if sz >= 50 * 1024 * 1024 or ext in (".iso", ".img", ".vmdk", ".qcow2"):
        return "CYBER", "BOSS"
    if sz >= 8 * 1024 * 1024 or ext in (".zip", ".tar", ".gz", ".xz", ".zst", ".7z", ".rar", ".AppImage"):
        return "BARON", "BOSS"
    if ext in (".mp3", ".flac", ".ogg", ".wav", ".opus", ".m4a", ".aac"):
        return "CACO", "AUDIO"
    if ext in (".mp4", ".mkv", ".webm", ".mov", ".avi"):
        return "REVENANT", "VIDEO"
    if ext in (".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".svg"):
        return "DEMON", "IMAGE"
    if ext in (".py", ".lua", ".c", ".cpp", ".h", ".rs", ".js", ".ts", ".qml", ".sh", ".go") or is_exec:
        return "IMP", "CODE"
    if sz >= 64 * 1024 or ext in (".pdf", ".md", ".json", ".yaml", ".yml", ".toml", ".conf", ".ini"):
        return "SHOTGUN", "DOC"
    return "ZOMBIE", "FILE"


def list_directory_all(cwd: Path) -> tuple[list[Path], list[Path]]:
    dirs, files = [], []
    try:
        items = sorted(cwd.iterdir(), key=lambda p: (not p.is_dir(), p.name.startswith("."), p.name.lower()))
        for item in items:
            if item.is_dir():
                dirs.append(item)
            elif item.is_file():
                files.append(item)
    except PermissionError:
        pass
    return dirs, files


def list_directory(cwd: Path, page: int = 0) -> tuple[list[Path | str], list[Path], bool]:
    """
    Returns (dirs_for_slots_up_to_12, files_for_room_up_to_36, has_more_pages).
    When a directory has >12 subdirs or >36 files, slot 11 acts as a page turner ('__NEXT_PAGE__')
    so arbitrary-size directories work completely recursively.
    """
    all_dirs, all_files = list_directory_all(cwd)
    needs_paging = (len(all_dirs) > 12) or (len(all_files) > 36)
    if not needs_paging:
        return list(all_dirs), list(all_files), False

    d_start = page * 11
    f_start = page * 36
    if d_start >= len(all_dirs) and f_start >= len(all_files):
        page = 0
        d_start = 0
        f_start = 0

    sub_dirs: list[Path | str] = list(all_dirs[d_start:d_start + 11])
    sub_dirs.append("__NEXT_PAGE__")
    sub_files = list(all_files[f_start:f_start + 36])
    return sub_dirs, sub_files, True


def pick_slot_for_dir(cwd: Path, prev_slot: int = 0, n_dirs: int = 0) -> int:
    """
    Pick MAP01..MAP13 (parity 0) or MAP14..MAP26 (parity 1) matching exact active subdir count n_dirs (0..12).
    Alternates parity automatically so even two consecutive folders with the same n_dirs cleanly reload.
    """
    n = max(0, min(12, int(n_dirs)))
    base = 14 if (1 <= prev_slot <= 13) else 1
    return base + n


def _load_or_build_fan_maps() -> dict[int, tuple]:
    cache_file = RUNTIME_DIR / "fan_maps_cache.pkl"
    src_mtime = max(
        (BASE_DIR / "wad_remix.py").stat().st_mtime,
        Path(__file__).stat().st_mtime,
    )
    if cache_file.exists() and cache_file.stat().st_mtime >= src_mtime:
        try:
            import pickle
            with open(cache_file, "rb") as fp:
                data = pickle.load(fp)
            if isinstance(data, dict) and len(data) == 26:
                return data
        except Exception:
            pass

    data = build_unified_world_slots()
    try:
        import pickle
        with open(cache_file, "wb") as fp:
            pickle.dump(data, fp, protocol=pickle.HIGHEST_PROTOCOL)
    except Exception:
        pass
    return data


def generate_pk3(start_cwd: Path) -> tuple[Path, list[Path | str], list[Path], int]:
    RUNTIME_DIR.mkdir(parents=True, exist_ok=True)
    cwd = start_cwd.resolve()
    dirs, files, _ = list_directory(cwd, 0)
    active_dirs = sum(1 for d in dirs if d)
    start_slot = pick_slot_for_dir(cwd, 0, active_dirs)

    mapinfo_parts = [
        "GameInfo\n{\n    AddEventHandlers = \"DoomHyprHandler\"\n}\n",
        "cluster 1\n{\n}\n",
    ]
    meta_lines: list[str] = [f"CWD|{cwd}", f"STARTMAP|{start_slot}"]
    wad_payloads: dict[str, bytes] = {}
    fan_maps = _load_or_build_fan_maps()

    for slot_idx in range(1, 27):
        title, wad_bytes, doors, mon_spots, (p1x, p1y, p1z) = fan_maps[slot_idx]
        wad_payloads[f"maps/MAP{slot_idx:02d}.wad"] = wad_bytes

        sky = SKIES[(slot_idx - 1) % len(SKIES)]
        mus = MUSICS[(slot_idx - 1) % len(MUSICS)]
        mapinfo_parts.append(
            f'map MAP{slot_idx:02d} "{title}"\n{{\n'
            f'    cluster = 1\n'
            f'    music = "{mus}"\n'
            f'    sky1 = "{sky}", 0.0\n'
            f'    NoIntermission\n'
            f'    SmoothLighting\n'
            f'}}\n'
        )

        door_str = ";".join(f"{arg}:{dx:.1f},{dy:.1f},{dz:.1f}" for arg, dx, dy, dz in doors)
        meta_lines.append(f"M|{slot_idx}|{title}|{p1x:.1f}|{p1y:.1f}|{p1z:.1f}|{door_str}")
        spot_str = ";".join(f"{mx:.1f},{my:.1f},{mz:.1f}" for mx, my, mz, _ in mon_spots[:64])
        meta_lines.append(f"S|{slot_idx}|{spot_str}")

    has_up = 1 if cwd != cwd.parent else 0
    meta_lines.append(f"UP|{has_up}")
    for i, d in enumerate(dirs):
        if d == "__NEXT_PAGE__":
            meta_lines.append(f"DIR|{i}|NEXT PAGE ->")
        elif d:
            meta_lines.append(f"DIR|{i}|{d.name}")
    for i, f in enumerate(files):
        tier, cat = classify_file(f)
        try:
            sz_s = human_size(f.stat().st_size)
        except OSError:
            sz_s = "0B"
        meta_lines.append(f"FILE|{i}|{tier}|{cat}|{sz_s}|{f.name}")

    anim_lines = ["cameratexture DIRDUP 256 256"]
    anim_lines.extend(f"cameratexture DIRD{i:02d} 256 256" for i in range(12))
    animdefs = "\n".join(anim_lines) + "\n"

    pk3_path = RUNTIME_DIR / "world.pk3"
    with zipfile.ZipFile(pk3_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=3) as zf:
        zf.write(PK3_BASE / "zscript.zc", "zscript.zc")
        zf.write(PK3_BASE / "sndinfo.txt", "sndinfo.txt")
        if (PK3_BASE / "menudef.txt").exists():
            zf.write(PK3_BASE / "menudef.txt", "menudef.txt")

        font_dir = PK3_BASE / "fonts" / "cleanmono"
        if font_dir.exists():
            for ff in font_dir.iterdir():
                if ff.is_file():
                    zf.write(ff, f"fonts/cleanmono/{ff.name}")

        snd_dir = PK3_BASE / "sounds"
        if snd_dir.exists():
            for sf in snd_dir.iterdir():
                if sf.is_file():
                    zf.write(sf, f"sounds/{sf.name}")

        zf.writestr("animdefs.txt", animdefs)
        zf.writestr("mapinfo.txt", "\n".join(mapinfo_parts) + "\n")
        zf.writestr("DOOMMETA.txt", "\n".join(meta_lines) + "\n")
        for mpath, mbytes in wad_payloads.items():
            zf.writestr(mpath, mbytes)

    ret_pk3 = RUNTIME_DIR / "game_return.pk3"
    with zipfile.ZipFile(ret_pk3, "w", compression=zipfile.ZIP_DEFLATED) as rzf:
        rzf.writestr("keyconf.txt", 'defaultbind f12 "quit"\n')

    return pk3_path, dirs, files, start_slot


if __name__ == "__main__":
    target = Path(os.environ.get("DOOMFS_START", str(Path.home())))
    pk3, ds, fs, slot = generate_pk3(target)
    print(f"Built {pk3} ({pk3.stat().st_size // 1024} KB) for {target} -> start MAP{slot:02d} ({len(ds)} dirs, {len(fs)} files)")
