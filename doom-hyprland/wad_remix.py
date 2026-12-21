#!/usr/bin/env python3
"""
Loads genuine fan-made Doom-format maps from freedm.wad & freedoom2.wad,
converts them cleanly to ZDoom UDMF, unlocks progression doors, stitches pairs
of fan maps together via real Doom corridors & BIGDOOR airlocks, and discovers
walkable room spawns for directory portals and noise-roaming file enemies.
"""
import copy
import math
import random
import struct
from dataclasses import dataclass, field
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
WADS_DIR = BASE_DIR / "wads"

# Vanilla thing types to keep (lights, barrels, pillars, corpses, armor/health props, teleporters, player starts)
KEEP_THING_TYPES = {
    1, 2, 3, 4, 11, 14,  # player starts, DM starts, teleport dest
    2028, 2035, 2023, 2024, 2022, 2026, 2014, 2015, 2011, 2012, 2013, 2018, 2019,  # props & pickups
    24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 41, 42, 43, 44, 45, 46, 47, 48,
    54, 55, 56, 57, 70, 73, 74, 75, 76, 77, 78, 79, 80, 81, 85, 86,
}

# Classic Doom linedef specials -> ZDoom UDMF specials (special, arg0..arg4, playeruse, playercross, impact, repeat)
def translate_doom_special(spec: int, tag: int) -> tuple[int, list[int], dict[str, bool]]:
    acts: dict[str, bool] = {}
    args = [0, 0, 0, 0, 0]
    if spec == 0:
        return 0, args, acts

    # Strip level exits cleanly so user never accidentally exits explorer
    if spec in (11, 51, 52, 124, 197, 198):
        return 0, args, acts

    # DR / D1 Doors (including keyed doors unlocked so full fan map is explorable!)
    if spec in (1, 26, 27, 28, 117):
        acts = {"playeruse": True, "repeatspecial": True, "monsteruse": True}
        spd = 64 if spec == 117 else 16
        return 12, [0, spd, 150, 0, 0], acts  # Door_Raise
    if spec in (31, 32, 33, 34, 118):
        acts = {"playeruse": True}
        spd = 64 if spec == 118 else 16
        return 11, [0, spd, 0, 0, 0], acts  # Door_Open

    # Remote / Tagged Doors
    if spec in (2, 103, 109, 115):
        acts = {"playercross": spec in (2, 109)} if spec in (2, 109) else {"playeruse": True}
        spd = 64 if spec in (109, 115) else 16
        return 11, [tag, spd, 0, 0, 0], acts
    if spec in (4, 29, 63, 105, 111, 114):
        acts = {"playercross": spec in (4, 105)} if spec in (4, 105) else {"playeruse": True, "repeatspecial": spec in (63, 114)}
        spd = 64 if spec in (105, 111, 114) else 16
        return 12, [tag, spd, 150, 0, 0], acts

    # Close doors
    if spec in (3, 42, 50, 75, 110, 113):
        acts = {"playercross": spec in (3, 75, 110)} if spec in (3, 75, 110) else {"playeruse": True, "repeatspecial": spec in (42, 113)}
        return 10, [tag, 16, 0, 0, 0], acts

    # Lifts
    if spec in (62, 88, 120, 123):
        acts = {"playercross": spec in (88, 120), "repeatspecial": True} if spec in (88, 120) else {"playeruse": True, "repeatspecial": True}
        spd = 32 if spec in (120, 123) else 16
        return 206, [tag, spd, 105, 0, 0], acts
    if spec in (10, 21, 121, 122):
        acts = {"playercross": spec in (10, 121)} if spec in (10, 121) else {"playeruse": True}
        spd = 32 if spec in (121, 122) else 16
        return 206, [tag, spd, 105, 0, 0], acts

    # Floor raise/lower common actions
    if spec in (23, 38, 60, 82, 83, 84):
        acts = {"playercross": spec in (23, 38, 82, 83, 84)} if spec != 60 else {"playeruse": True, "repeatspecial": True}
        return 20, [tag, 16, 0, 0, 0], acts  # Floor_LowerToLowest
    if spec in (19, 36, 45, 70, 71, 98, 102):
        acts = {"playercross": spec in (19, 36, 70, 98)} if spec not in (45, 71, 102) else {"playeruse": True, "repeatspecial": spec == 45}
        return 21, [tag, 16, 0, 0, 0], acts  # Floor_LowerToHighest
    if spec in (5, 24, 30, 64, 69, 91, 101, 119, 128, 129, 130, 131, 132):
        acts = {"playercross": spec in (5, 30, 91, 119, 128, 130)} if spec not in (24, 64, 69, 101, 129, 131, 132) else {"playeruse": True, "repeatspecial": spec == 64}
        return 23, [tag, 16, 0, 0, 0], acts  # Floor_RaiseByValue / ToLowestCeiling
    if spec in (18, 20, 68, 95, 140):
        acts = {"playercross": spec in (95,)} if spec == 95 else {"playeruse": True}
        return 22, [tag, 16, 0, 0, 0], acts

    # Teleporters
    if spec in (39, 97):
        acts = {"playercross": True, "repeatspecial": spec == 97}
        return 70, [tag, 0, 0, 0, 0], acts
    if spec in (125, 126):
        return 0, args, {}  # skip monster-only warp traps

    # Scrolling wall
    if spec == 48:
        return 100, [64, 0, 0, 0, 0], {}

    # Stairs
    if spec in (7, 8, 100, 127):
        acts = {"playercross": spec in (8, 100)} if spec in (8, 100) else {"playeruse": True}
        return 26, [tag, 8, 16, 0, 0], acts

    # Lights
    if spec in (12, 13, 35, 79, 80, 81, 138, 139):
        acts = {"playercross": spec in (12, 13, 35, 79, 80, 81)}
        if spec in (13, 81, 138):
            return 110, [tag, 255, 0, 0, 0], acts
        if spec in (35, 79, 139):
            return 111, [tag, 35, 0, 0, 0], acts
        return 112, [tag, 0, 0, 0, 0], acts

    return 0, args, {}


@dataclass
class DoomMap:
    source_wad: str
    map_name: str
    verts: list[tuple[float, float]] = field(default_factory=list)
    linedefs: list[dict] = field(default_factory=list)
    sidedefs: list[dict] = field(default_factory=list)
    sectors: list[dict] = field(default_factory=list)
    things: list[dict] = field(default_factory=list)


def _read_wad_entries(wad_path: Path) -> tuple[bytes, list[tuple[str, int, int]]]:
    raw = wad_path.read_bytes()
    ident, count, diroff = struct.unpack("<4sII", raw[:12])
    entries = []
    for i in range(count):
        off, sz, nm = struct.unpack("<II8s", raw[diroff + i * 16:diroff + i * 16 + 16])
        entries.append((nm.rstrip(b"\x00").decode("ascii", "ignore"), off, sz))
    return raw, entries


def load_doom_map(wad_path: Path, target_map: str) -> DoomMap:
    raw, entries = _read_wad_entries(wad_path)
    lumps: dict[str, bytes] = {}
    found = False
    for nm, off, sz in entries:
        if sz == 0 and nm == target_map:
            found = True
            continue
        if found:
            if sz == 0 and (nm.startswith("MAP") or (len(nm) == 4 and nm[0] == "E" and nm[2] == "M")):
                break
            if nm in ("THINGS", "LINEDEFS", "SIDEDEFS", "VERTEXES", "SECTORS"):
                lumps[nm] = raw[off:off + sz]

    m = DoomMap(source_wad=wad_path.name, map_name=target_map)

    vdata = lumps.get("VERTEXES", b"")
    for k in range(0, len(vdata), 4):
        vx, vy = struct.unpack("<hh", vdata[k:k + 4])
        m.verts.append((float(vx), float(vy)))

    sdata = lumps.get("SECTORS", b"")
    for k in range(0, len(sdata), 26):
        fh, ch, ft, ct, light, spec, tag = struct.unpack("<hh8s8shHH", sdata[k:k + 26])
        # Sanitize special sector light/damage: keep lights (1,2,3,4,8,12,13,17), clear harsh lava hurt unless floor is nukage/lava
        f_tex = ft.rstrip(b"\x00").decode("ascii", "ignore").upper() or "FLOOR4_8"
        c_tex = ct.rstrip(b"\x00").decode("ascii", "ignore").upper() or "CEIL3_5"
        clean_spec = spec if spec in (1, 2, 3, 4, 8, 12, 13, 17) else 0
        m.sectors.append({
            "fh": int(fh), "ch": int(ch),
            "tf": f_tex, "tc": c_tex,
            "light": int(light), "spec": int(clean_spec), "id": int(tag),
        })

    sddata = lumps.get("SIDEDEFS", b"")
    for k in range(0, len(sddata), 30):
        ox, oy, top, bot, mid, sec = struct.unpack("<hh8s8s8sH", sddata[k:k + 30])
        m.sidedefs.append({
            "ox": int(ox), "oy": int(oy),
            "top": top.rstrip(b"\x00").decode("ascii", "ignore").upper() or "-",
            "bot": bot.rstrip(b"\x00").decode("ascii", "ignore").upper() or "-",
            "mid": mid.rstrip(b"\x00").decode("ascii", "ignore").upper() or "-",
            "sec": int(sec),
        })

    ldata = lumps.get("LINEDEFS", b"")
    for k in range(0, len(ldata), 14):
        v1, v2, flags, spec, tag, sf, sb = struct.unpack("<HHHHHHH", ldata[k:k + 14])
        sb_idx = -1 if sb == 0xFFFF else int(sb)
        u_spec, u_args, u_acts = translate_doom_special(spec, tag)
        m.linedefs.append({
            "v1": int(v1), "v2": int(v2),
            "flags": int(flags),
            "sf": int(sf), "sb": sb_idx,
            "spec": u_spec, "args": u_args, "acts": u_acts,
            "blocking": bool(flags & 0x0001),
            "twosided": bool(flags & 0x0004) or (sb_idx >= 0),
            "dontpegtop": bool(flags & 0x0008),
            "dontpegbottom": bool(flags & 0x0010),
            "secret": bool(flags & 0x0020),
            "blocksound": bool(flags & 0x0040),
            "mapped": bool(flags & 0x0100),
            "tag": int(tag),
            "orig_spec": int(spec),
        })

    tdata = lumps.get("THINGS", b"")
    for k in range(0, len(tdata), 10):
        tx, ty, ang, ttype, tflags = struct.unpack("<hhHHH", tdata[k:k + 10])
        if ttype in KEEP_THING_TYPES:
            m.things.append({
                "x": float(tx), "y": float(ty),
                "angle": int(ang), "type": int(ttype), "flags": int(tflags),
            })

    return m


def map_bounds(m: DoomMap) -> tuple[float, float, float, float]:
    xs = [v[0] for v in m.verts]
    ys = [v[1] for v in m.verts]
    return min(xs), min(ys), max(xs), max(ys)


def find_stitch_wall(m: DoomMap, side: str) -> dict | None:
    """
    Find a long clean 1-sided perimeter wall on the given cardinal side ('east' or 'west')
    with enough headroom (>= 96u) and outside-facing normal so we can connect a real Doom hall.
    """
    x0, y0, x1, y1 = map_bounds(m)
    best = None
    best_score = -1e18

    for idx, ln in enumerate(m.linedefs):
        if ln["sb"] >= 0 or ln["spec"] != 0:
            continue
        sd = m.sidedefs[ln["sf"]]
        sec = m.sectors[sd["sec"]]
        if sec["ch"] - sec["fh"] < 96:
            continue
        vx1, vy1 = m.verts[ln["v1"]]
        vx2, vy2 = m.verts[ln["v2"]]
        dx, dy = vx2 - vx1, vy2 - vy1
        length = math.hypot(dx, dy)
        if length < 112.0:
            continue

        # In Doom, front sidedef is to the RIGHT of v1->v2 vector (interior direction = (+dy, -dx))
        # Outside direction is (-dy, +dx)
        nx, ny = -dy / length, dx / length
        mx, my = (vx1 + vx2) * 0.5, (vy1 + vy2) * 0.5

        if side == "east":
            # Outside points East (+x), wall near right edge of map
            if nx < 0.7:
                continue
            score = (mx - x1) * 2.0 + min(length, 256.0) - abs(my - (y0 + y1) * 0.5) * 0.05
        else:  # "west"
            if nx > -0.7:
                continue
            score = (x0 - mx) * 2.0 + min(length, 256.0) - abs(my - (y0 + y1) * 0.5) * 0.05

        if score > best_score:
            best_score = score
            best = {
                "line_idx": idx,
                "v1": ln["v1"], "v2": ln["v2"],
                "p1": (vx1, vy1), "p2": (vx2, vy2),
                "mid": (mx, my), "len": length,
                "sec_idx": sd["sec"], "fh": sec["fh"], "ch": sec["ch"],
            }
    return best


def point_in_sector_bbox_points(
    m: DoomMap,
    rng: random.Random,
    grid_step: float | None = None,
    door_spacing: float = 140.0,
    mon_spacing: float = 104.0,
    hub_focus: tuple[float, float] | None = None,
) -> tuple[list[tuple[float, float, float, int]], list[tuple[float, float, float, int]]]:
    """
    Collect safe walkable points across distinct sectors using point-in-polygon raycasting.
    Returns (door_island_spots, monster_spots) where door_island_spots have >= 68u clearance.
    """
    sec_edges: dict[int, list[tuple[tuple[float, float], tuple[float, float]]]] = {}
    for ln in m.linedefs:
        p1 = m.verts[ln["v1"]]
        p2 = m.verts[ln["v2"]]
        s1 = m.sidedefs[ln["sf"]]["sec"]
        sec_edges.setdefault(s1, []).append((p1, p2))
        if ln["sb"] >= 0:
            s2 = m.sidedefs[ln["sb"]]["sec"]
            if s2 != s1:
                sec_edges.setdefault(s2, []).append((p1, p2))

    bad_floors = ("NUKAGE", "LAVA", "BLOOD", "SLIME", "FWATER")
    door_cands: list[tuple[float, float, float, int]] = []
    mon_cands: list[tuple[float, float, float, int]] = []

    def in_poly(x: float, y: float, edges: list[tuple[tuple[float, float], tuple[float, float]]]) -> bool:
        inside = False
        for (ax, ay), (bx, by) in edges:
            if (ay > y) != (by > y):
                xint = (bx - ax) * (y - ay) / (by - ay + 1e-12) + ax
                if x < xint:
                    inside = not inside
        return inside

    def min_wall_dist2(x: float, y: float, edges: list[tuple[tuple[float, float], tuple[float, float]]]) -> float:
        best2 = 1e18
        for (ax, ay), (bx, by) in edges:
            dx, dy = bx - ax, by - ay
            l2 = dx * dx + dy * dy
            if l2 < 1e-6:
                continue
            t = max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / l2))
            px, py = ax + t * dx, ay + t * dy
            d2 = (x - px) ** 2 + (y - py) ** 2
            if d2 < best2:
                best2 = d2
        return best2

    for sec_idx, sec in enumerate(m.sectors):
        if sec["ch"] - sec["fh"] < 72:
            continue
        if any(sec["tf"].startswith(b) for b in bad_floors):
            continue
        edges = sec_edges.get(sec_idx)
        if not edges or len(edges) < 3:
            continue
        xs = [p[0] for e in edges for p in e]
        ys = [p[1] for e in edges for p in e]
        sx0, sx1 = min(xs), max(xs)
        sy0, sy1 = min(ys), max(ys)
        area_approx = (sx1 - sx0) * (sy1 - sy0)
        if (sx1 - sx0) < 96 or (sy1 - sy0) < 96 or area_approx < 11000:
            continue

        step = grid_step if grid_step is not None else max(64.0, min((sx1 - sx0) / 3.0, 128.0))
        y = sy0 + 44.0
        while y <= sy1 - 44.0:
            x = sx0 + 44.0
            while x <= sx1 - 44.0:
                if in_poly(x, y, edges):
                    d2 = min_wall_dist2(x, y, edges)
                    if d2 >= 64.0 ** 2 and sec["ch"] - sec["fh"] >= 104:
                        door_cands.append((round(x / 8.0) * 8.0, round(y / 8.0) * 8.0, float(sec["fh"]), sec_idx))
                    if d2 >= 44.0 ** 2:
                        mon_cands.append((round(x, 1), round(y, 1), float(sec["fh"]), sec_idx))
                x += step
            y += step

    if hub_focus is not None:
        hx, hy = hub_focus
        door_cands.sort(key=lambda c: math.hypot(c[0] - hx, c[1] - hy))
        mon_cands.sort(key=lambda c: math.hypot(c[0] - hx, c[1] - hy))
    else:
        rng.shuffle(door_cands)
        rng.shuffle(mon_cands)

    doors_spaced: list[tuple[float, float, float, int]] = []
    for px, py, pz, sidx in door_cands:
        if hub_focus is not None and (px - hub_focus[0]) ** 2 + (py - hub_focus[1]) ** 2 < 210.0 ** 2:
            continue
        if all((px - ox) ** 2 + (py - oy) ** 2 >= door_spacing ** 2 for ox, oy, _, _ in doors_spaced):
            doors_spaced.append((px, py, pz, sidx))

    mons_spaced: list[tuple[float, float, float, int]] = []
    for min_d in (mon_spacing, min(72.0, mon_spacing)):
        for px, py, pz, sidx in mon_cands:
            if hub_focus is not None and (px - hub_focus[0]) ** 2 + (py - hub_focus[1]) ** 2 < 140.0 ** 2:
                continue
            if any((px - ox) ** 2 + (py - oy) ** 2 < 96.0 ** 2 for ox, oy, _, _ in doors_spaced[:13]):
                continue
            if all((px - ox) ** 2 + (py - oy) ** 2 >= min_d ** 2 for ox, oy, _, _ in mons_spaced):
                mons_spaced.append((px, py, pz, sidx))
        if len(mons_spaced) >= 36:
            break

    return doors_spaced, mons_spaced


def insert_door_pods(m: DoomMap, door_spots: list[tuple[float, float, float, int]], max_doors: int = 13) -> list[tuple[int, float, float, float]]:
    """
    Carve up to max_doors physical Doom BIGDOOR2 double-sided walkthrough airlocks (slot 0 = UP '..', slots 1..12 = DIR 0..11)
    inside spacious verified sectors, flanked by classic Doom lamps so directories are unmistakable from any side.
    Returns list of (portal_arg, cx, cy, base_fh).
    """
    placed: list[tuple[int, float, float, float]] = []
    for slot_idx, (cx, cy, fh_f, sec_idx) in enumerate(door_spots[:max_doors]):
        portal_arg = 90 if slot_idx == 0 else (100 + slot_idx - 1)
        door_tag = 300 + slot_idx
        fh = int(fh_f)
        ch = min(m.sectors[sec_idx]["ch"], fh + 104)
        if ch - fh < 96:
            continue

        # 3-slice walkthrough airlock: [South BIGDOOR] <-> [Center GATE4 Portal] <-> [North BIGDOOR]
        sec_door_s = len(m.sectors)
        m.sectors.append({"fh": fh, "ch": fh, "tf": "FLOOR4_8", "tc": "FLAT20", "light": 176, "spec": 0, "id": door_tag})
        sec_bay = len(m.sectors)
        m.sectors.append({"fh": fh + 2, "ch": ch, "tf": "GATE4", "tc": "CEIL4_2", "light": 224, "spec": 0, "id": 0})
        sec_door_n = len(m.sectors)
        m.sectors.append({"fh": fh, "ch": fh, "tf": "FLOOR4_8", "tc": "FLAT20", "light": 176, "spec": 0, "id": door_tag})

        def add_v(x: float, y: float) -> int:
            m.verts.append((float(x), float(y)))
            return len(m.verts) - 1

        def add_sd(s_i: int, top: str = "-", bot: str = "-", mid: str = "-") -> int:
            m.sidedefs.append({"ox": 0, "oy": 0, "top": top, "bot": bot, "mid": mid, "sec": s_i})
            return len(m.sidedefs) - 1

        hw = 44.0
        v_sw = add_v(cx - hw, cy - 36.0)
        v_se = add_v(cx + hw, cy - 36.0)
        v_s1 = add_v(cx - hw, cy - 20.0)
        v_s2 = add_v(cx + hw, cy - 20.0)
        v_n1 = add_v(cx - hw, cy + 20.0)
        v_n2 = add_v(cx + hw, cy + 20.0)
        v_nw = add_v(cx - hw, cy + 36.0)
        v_ne = add_v(cx + hw, cy + 36.0)

        door_tex = "DIRDUP" if slot_idx == 0 else f"DIRD{slot_idx - 1:02d}"

        def add_pod_line(v1: int, v2: int, sf: int, sb: int, blocking: bool, spec: int = 0, arg0: int = 0,
                         acts: dict[str, bool] | None = None):
            m.linedefs.append({
                "v1": v1, "v2": v2, "sf": sf, "sb": sb,
                "flags": (0x0001 if blocking else 0) | 0x0004,
                "spec": spec, "args": [arg0, 0, 0, 0, 0], "acts": acts or {},
                "blocking": blocking, "twosided": True,
                "dontpegtop": False, "dontpegbottom": False,
                "secret": False, "blocksound": False, "mapped": False, "tag": 0, "orig_spec": 0,
            })

        # South door face (SW -> SE: front=sec_idx, back=sec_door_s)
        add_pod_line(v_sw, v_se, add_sd(sec_idx, top=door_tex), add_sd(sec_door_s, top=door_tex),
                     blocking=False, spec=80, arg0=door_tag, acts={"playeruse": True, "impact": True, "repeatspecial": True})
        # North door face (NE -> NW: front=sec_idx, back=sec_door_n)
        add_pod_line(v_ne, v_nw, add_sd(sec_idx, top=door_tex), add_sd(sec_door_n, top=door_tex),
                     blocking=False, spec=80, arg0=door_tag, acts={"playeruse": True, "impact": True, "repeatspecial": True})

        # Inner threshold lines (enter GATE4 portal bay from either South or North!)
        add_pod_line(v_s1, v_s2, add_sd(sec_door_s, bot="STEP4"), add_sd(sec_bay, bot="STEP4"),
                     blocking=False, spec=80, arg0=portal_arg, acts={"playercross": True, "playeruse": True, "impact": True, "repeatspecial": True})
        add_pod_line(v_n2, v_n1, add_sd(sec_door_n, bot="STEP4"), add_sd(sec_bay, bot="STEP4"),
                     blocking=False, spec=80, arg0=portal_arg, acts={"playercross": True, "playeruse": True, "impact": True, "repeatspecial": True})

        # East & West solid door jambs & pillar sides (LITE5 + SHAWN2 + DOORTRAK)
        add_pod_line(v_se, v_s2, add_sd(sec_idx, top="SHAWN2", bot="SHAWN2", mid="LITE5"), add_sd(sec_door_s, mid="DOORTRAK"), blocking=True)
        add_pod_line(v_s2, v_n2, add_sd(sec_idx, top="TEKWALL4", bot="TEKWALL4", mid="SHAWN2"), add_sd(sec_bay, mid="DOORTRAK"), blocking=True)
        add_pod_line(v_n2, v_ne, add_sd(sec_idx, top="SHAWN2", bot="SHAWN2", mid="LITE5"), add_sd(sec_door_n, mid="DOORTRAK"), blocking=True)

        add_pod_line(v_nw, v_n1, add_sd(sec_idx, top="SHAWN2", bot="SHAWN2", mid="LITE5"), add_sd(sec_door_n, mid="DOORTRAK"), blocking=True)
        add_pod_line(v_n1, v_s1, add_sd(sec_idx, top="TEKWALL4", bot="TEKWALL4", mid="SHAWN2"), add_sd(sec_bay, mid="DOORTRAK"), blocking=True)
        add_pod_line(v_s1, v_sw, add_sd(sec_idx, top="SHAWN2", bot="SHAWN2", mid="LITE5"), add_sd(sec_door_s, mid="DOORTRAK"), blocking=True)

        # Classic Doom beacon props flanking the doorway so doors stand out naturally at a glance
        lamp_type = 45 if slot_idx == 0 else 86  # 45=TallRedTorch for '..', 86=ShortTechLamp for subdirs
        if slot_idx == 0:
            # Make Parent Return Elevator unmistakable with blinking/bright light & FLAT20 elevator platform
            m.sectors[sec_bay]["tf"] = "FLAT20"
            m.sectors[sec_bay]["spec"] = 1  # Doom random blink
        m.things.append({"x": float(cx - 56.0), "y": float(cy - 40.0), "angle": 0, "type": lamp_type, "flags": 7})
        m.things.append({"x": float(cx + 56.0), "y": float(cy + 40.0), "angle": 0, "type": lamp_type, "flags": 7})

        placed.append((portal_arg, cx, cy, float(fh)))
    return placed


def stitch_two_maps(map_a: DoomMap, map_b: DoomMap) -> DoomMap:
    """
    Takes two real fan-made maps (map_a and map_b) and stitches them together physically
    via a connecting Doom hallway + BIGDOOR2 airlock door so the player can walk directly
    from Fan Map A into Fan Map B in one seamless world!
    """
    out = DoomMap(source_wad=f"{map_a.source_wad}+{map_b.source_wad}", map_name=f"{map_a.map_name}+{map_b.map_name}")

    wall_a = find_stitch_wall(map_a, "east")
    wall_b = find_stitch_wall(map_b, "west")

    ax0, ay0, ax1, ay1 = map_bounds(map_a)
    bx0, by0, bx1, by1 = map_bounds(map_b)

    # Shift map_b cleanly East of map_a so there is zero overlap + 256u gap for airlock corridor
    if wall_a and wall_b:
        # Align Y of midpoint B to midpoint A and separate X cleanly
        target_gap_x = max(ax1 + 256.0, wall_a["mid"][0] + 256.0)
        shift_x = round((target_gap_x - bx0) / 8.0) * 8.0
        shift_y = round((wall_a["mid"][1] - wall_b["mid"][1]) / 8.0) * 8.0
    else:
        shift_x = round((ax1 + 384.0 - bx0) / 8.0) * 8.0
        shift_y = round((ay0 - by0) / 8.0) * 8.0

    # Copy Map A verbatim (assigning clean unique sector tags > 0 shifted slightly? No, keep per-wing tags offset!)
    tag_offset_b = 1000
    v_off_b = len(map_a.verts)
    s_off_b = len(map_a.sectors)
    sd_off_b = len(map_a.sidedefs)

    out.verts.extend(map_a.verts)
    for vx, vy in map_b.verts:
        out.verts.append((vx + shift_x, vy + shift_y))

    for sec in map_a.sectors:
        out.sectors.append(dict(sec))
    for sec in map_b.sectors:
        s2 = dict(sec)
        if s2["id"] > 0:
            s2["id"] += tag_offset_b
        out.sectors.append(s2)

    for sd in map_a.sidedefs:
        out.sidedefs.append(dict(sd))
    for sd in map_b.sidedefs:
        sd2 = dict(sd)
        sd2["sec"] += s_off_b
        out.sidedefs.append(sd2)

    for ln in map_a.linedefs:
        out.linedefs.append(dict(ln))
    for ln in map_b.linedefs:
        ln2 = dict(ln)
        ln2["v1"] += v_off_b
        ln2["v2"] += v_off_b
        ln2["sf"] += sd_off_b
        if ln2["sb"] >= 0:
            ln2["sb"] += sd_off_b
        if ln2["args"][0] > 0 and ln2["spec"] not in (12, 100):
            new_args = list(ln2["args"])
            new_args[0] += tag_offset_b
            ln2["args"] = new_args
        out.linedefs.append(ln2)

    # Keep Map A Player 1 start + Map A & B decorative props/teleporters
    p1_seen = False
    for th in map_a.things:
        t = dict(th)
        if t["type"] == 1:
            if p1_seen:
                continue
            p1_seen = True
        out.things.append(t)

    for th in map_b.things:
        if th["type"] in (1, 2, 3, 4):
            continue  # drop duplicate player starts in Map B
        t = dict(th)
        t["x"] += shift_x
        t["y"] += shift_y
        out.things.append(t)

    # Build physical connecting corridor + BIGDOOR2 airlock if both perimeter walls exist cleanly
    # (Skip if vertical misalignment causes skewed corridor; check wall angles are nearly vertical)
    if wall_a and wall_b:
        p1a, p2a = wall_a["p1"], wall_a["p2"]
        p1b = (wall_b["p1"][0] + shift_x, wall_b["p1"][1] + shift_y)
        p2b = (wall_b["p2"][0] + shift_x, wall_b["p2"][1] + shift_y)

        # Ensure p1a.y < p2a.y (East wall has v1->v2 pointing South if clockwise or North if CCW)
        # Just use centered 112-unit wide horizontal corridor between midpoints if walls are vertical!
        dx_a = abs(p2a[0] - p1a[0])
        dx_b = abs(p2b[0] - p1b[0])
        if dx_a < 24 and dx_b < 24 and abs(p1a[0] - p1b[0]) > 96:
            # Make sure v1->v2 order goes South->North on A and North->South on B cleanly:
            # Actually safer: build a standalone Teleporter/Airlock Alcove or full slit portal ONLY if endpoints match cleanly.
            # Wait: splitting an arbitrary existing Doom linedef needs splitting `wall_a` in place (p1a -> split_low -> split_high -> p2a)!
            a_low, a_high = (p1a, p2a) if p1a[1] <= p2a[1] else (p2a, p1a)
            b_low, b_high = (p1b, p2b) if p1b[1] <= p2b[1] else (p2b, p1b)
            cy = round((wall_a["mid"][1]) / 8.0) * 8.0
            half_w = 56.0
            if a_high[1] - a_low[1] >= 120 and b_high[1] - b_low[1] >= 120:
                ay_lo = max(a_low[1] + 4, cy - half_w)
                ay_hi = min(a_high[1] - 4, cy + half_w)
                by_lo = max(b_low[1] + 4, cy - half_w)
                by_hi = min(b_high[1] - 4, cy + half_w)

                # Carve connecting 3-part corridor: [HallA] -> [BIGDOOR2 Sector] -> [HallB]
                fh_corr = max(wall_a["fh"], wall_b["fh"])
                # Clamp step height nicely (<= 24u if possible, else bridge nicely)
                if abs(wall_a["fh"] - wall_b["fh"]) <= 24:
                    fh_corr = min(wall_a["fh"], wall_b["fh"]) + abs(wall_a["fh"] - wall_b["fh"]) // 2
                    ch_corr = max(fh_corr + 112, min(wall_a["ch"], wall_b["ch"]))
                    if ch_corr - fh_corr >= 88:
                        ax_edge = round((a_low[0] + a_high[0]) * 0.5)
                        bx_edge = round((b_low[0] + b_high[0]) * 0.5)
                        mid_x = round((ax_edge + bx_edge) * 0.5)

                        sec_hall_a = len(out.sectors)
                        out.sectors.append({"fh": fh_corr, "ch": ch_corr, "tf": "FLOOR4_8", "tc": "CEIL3_5", "light": 144, "spec": 0, "id": 0})
                        sec_door = len(out.sectors)
                        out.sectors.append({"fh": fh_corr, "ch": fh_corr, "tf": "FLOOR4_8", "tc": "FLAT20", "light": 176, "spec": 0, "id": 0})
                        sec_hall_b = len(out.sectors)
                        out.sectors.append({"fh": fh_corr, "ch": ch_corr, "tf": "FLOOR4_8", "tc": "CEIL3_5", "light": 144, "spec": 0, "id": 0})

                        def add_v(x: float, y: float) -> int:
                            out.verts.append((float(x), float(y)))
                            return len(out.verts) - 1

                        def add_sd(sec_i: int, top: str = "-", bot: str = "-", mid: str = "-") -> int:
                            out.sidedefs.append({"ox": 0, "oy": 0, "top": top, "bot": bot, "mid": mid, "sec": sec_i})
                            return len(out.sidedefs) - 1

                        # Split line_a cleanly into [v1 -> va_start], [va_start -> va_end (portal)], [va_end -> v2]
                        ln_a = out.linedefs[wall_a["line_idx"]]
                        going_up_a = m_up = (map_a.verts[ln_a["v2"]][1] >= map_a.verts[ln_a["v1"]][1])
                        va1 = add_v(ax_edge, ay_lo if going_up_a else ay_hi)
                        va2 = add_v(ax_edge, ay_hi if going_up_a else ay_lo)
                        orig_v2_a = ln_a["v2"]
                        orig_sec_a = out.sidedefs[ln_a["sf"]]["sec"]
                        # Shorten first segment
                        ln_a["v2"] = va1
                        # Remaining wall segment va2 -> orig_v2_a
                        out.linedefs.append(dict(ln_a, v1=va2, v2=orig_v2_a, sf=add_sd(orig_sec_a, mid=out.sidedefs[ln_a["sf"]]["mid"])))
                        # Portal threshold va1 -> va2
                        out.linedefs.append({
                            "v1": va1, "v2": va2,
                            "sf": add_sd(orig_sec_a, top="STARTAN2", bot="STEP6"),
                            "sb": add_sd(sec_hall_a, top="STARTAN2", bot="STEP6"),
                            "flags": 0x0004, "spec": 0, "args": [0]*5, "acts": {},
                            "blocking": False, "twosided": True, "dontpegtop": False, "dontpegbottom": False,
                            "secret": False, "blocksound": False, "mapped": False, "tag": 0, "orig_spec": 0,
                        })

                        # Split line_b on Map B cleanly
                        idx_b_in_out = len(map_a.linedefs) + wall_b["line_idx"]
                        ln_b = out.linedefs[idx_b_in_out]
                        going_up_b = out.verts[ln_b["v2"]][1] >= out.verts[ln_b["v1"]][1]
                        vb1 = add_v(bx_edge, by_lo if going_up_b else by_hi)
                        vb2 = add_v(bx_edge, by_hi if going_up_b else by_lo)
                        orig_v2_b = ln_b["v2"]
                        orig_sec_b = out.sidedefs[ln_b["sf"]]["sec"]
                        ln_b["v2"] = vb1
                        out.linedefs.append(dict(ln_b, v1=vb2, v2=orig_v2_b, sf=add_sd(orig_sec_b, mid=out.sidedefs[ln_b["sf"]]["mid"])))
                        out.linedefs.append({
                            "v1": vb1, "v2": vb2,
                            "sf": add_sd(orig_sec_b, top="STARTAN2", bot="STEP6"),
                            "sb": add_sd(sec_hall_b, top="STARTAN2", bot="STEP6"),
                            "flags": 0x0004, "spec": 0, "args": [0]*5, "acts": {},
                            "blocking": False, "twosided": True, "dontpegtop": False, "dontpegbottom": False,
                            "secret": False, "blocksound": False, "mapped": False, "tag": 0, "orig_spec": 0,
                        })

                        # Stitch corridor corners between va_lo/va_hi -> door -> vb_lo/vb_hi
                        va_lo_v = va1 if going_up_a else va2
                        va_hi_v = va2 if going_up_a else va1
                        vb_lo_v = vb1 if going_up_b else vb2
                        vb_hi_v = vb2 if going_up_b else vb1

                        vd1_lo = add_v(mid_x - 16, ay_lo)
                        vd1_hi = add_v(mid_x - 16, ay_hi)
                        vd2_lo = add_v(mid_x + 16, by_lo)
                        vd2_hi = add_v(mid_x + 16, by_hi)

                        def add_solid(p1v: int, p2v: int, s_idx: int, tex: str = "STARTAN2"):
                            out.linedefs.append({
                                "v1": p1v, "v2": p2v, "sf": add_sd(s_idx, mid=tex), "sb": -1,
                                "flags": 0x0001, "spec": 0, "args": [0]*5, "acts": {},
                                "blocking": True, "twosided": False, "dontpegtop": False, "dontpegbottom": False,
                                "secret": False, "blocksound": False, "mapped": False, "tag": 0, "orig_spec": 0,
                            })

                        # North & South walls of Hall A (facing inward toward Hall A!)
                        add_solid(va_hi_v, vd1_hi, sec_hall_a, "TEKWALL4")
                        add_solid(vd1_lo, va_lo_v, sec_hall_a, "TEKWALL4")
                        # Door tracks (North & South inside sec_door)
                        add_solid(vd1_hi, vd2_hi, sec_door, "DOORTRAK")
                        add_solid(vd2_lo, vd1_lo, sec_door, "DOORTRAK")
                        # North & South walls of Hall B
                        add_solid(vd2_hi, vb_hi_v, sec_hall_b, "TEKWALL4")
                        add_solid(vb_lo_v, vd2_lo, sec_hall_b, "TEKWALL4")

                        # West door face (vd1_lo -> vd1_hi facing Hall A -> Door_Raise on Use or Impact!)
                        out.linedefs.append({
                            "v1": vd1_lo, "v2": vd1_hi,
                            "sf": add_sd(sec_hall_a, top="BIGDOOR2"),
                            "sb": add_sd(sec_door, top="BIGDOOR2"),
                            "flags": 0x0004, "spec": 12, "args": [0, 16, 150, 0, 0],
                            "acts": {"playeruse": True, "impact": True, "repeatspecial": True},
                            "blocking": False, "twosided": True, "dontpegtop": False, "dontpegbottom": False,
                            "secret": False, "blocksound": False, "mapped": False, "tag": 0, "orig_spec": 0,
                        })
                        # East door face (vd2_hi -> vd2_lo facing Hall B)
                        out.linedefs.append({
                            "v1": vd2_hi, "v2": vd2_lo,
                            "sf": add_sd(sec_hall_b, top="BIGDOOR2"),
                            "sb": add_sd(sec_door, top="BIGDOOR2"),
                            "flags": 0x0004, "spec": 12, "args": [0, 16, 150, 0, 0],
                            "acts": {"playeruse": True, "impact": True, "repeatspecial": True},
                            "blocking": False, "twosided": True, "dontpegtop": False, "dontpegbottom": False,
                            "secret": False, "blocksound": False, "mapped": False, "tag": 0, "orig_spec": 0,
                        })

    return out


def to_udmf_textmap(m: DoomMap) -> str:
    parts = ['namespace = "zdoom";']
    for vx, vy in m.verts:
        parts.append(f"vertex {{ x = {vx:.1f}; y = {vy:.1f}; }}")

    for ln in m.linedefs:
        lp = [f'v1 = {ln["v1"]};', f'v2 = {ln["v2"]};', f'sidefront = {ln["sf"]};']
        if ln["sb"] >= 0:
            lp.append(f'sideback = {ln["sb"]};')
        if ln["blocking"]:
            lp.append("blocking = true;")
        if ln["twosided"]:
            lp.append("twosided = true;")
        if ln["dontpegtop"]:
            lp.append("dontpegtop = true;")
        if ln["dontpegbottom"]:
            lp.append("dontpegbottom = true;")
        if ln["secret"]:
            lp.append("secret = true;")
        if ln["spec"] != 0:
            lp.append(f'special = {ln["spec"]};')
            for i, a in enumerate(ln["args"]):
                if a != 0:
                    lp.append(f"arg{i} = {a};")
            for k, v in ln["acts"].items():
                if v:
                    lp.append(f"{k} = true;")
        parts.append("linedef { " + " ".join(lp) + " }")

    for sd in m.sidedefs:
        sp = [f'sector = {sd["sec"]};']
        if sd["ox"]:
            sp.append(f'offsetx = {sd["ox"]};')
        if sd["oy"]:
            sp.append(f'offsety = {sd["oy"]};')
        if sd["top"] != "-":
            sp.append(f'texturetop = "{sd["top"]}";')
        if sd["bot"] != "-":
            sp.append(f'texturebottom = "{sd["bot"]}";')
        if sd["mid"] != "-":
            sp.append(f'texturemiddle = "{sd["mid"]}";')
        parts.append("sidedef { " + " ".join(sp) + " }")

    for sec in m.sectors:
        sp = [
            f'heightfloor = {sec["fh"]};',
            f'heightceiling = {sec["ch"]};',
            f'texturefloor = "{sec["tf"]}";',
            f'textureceiling = "{sec["tc"]}";',
            f'lightlevel = {sec["light"]};',
        ]
        if sec["spec"]:
            sp.append(f'special = {sec["spec"]};')
        if sec["id"]:
            sp.append(f'id = {sec["id"]};')
        parts.append("sector { " + " ".join(sp) + " }")

    for th in m.things:
        parts.append(
            f'thing {{ x = {th["x"]:.1f}; y = {th["y"]:.1f}; angle = {th["angle"]}; type = {th["type"]}; '
            'skill1 = true; skill2 = true; skill3 = true; skill4 = true; skill5 = true; coop = true; single = true; }'
        )

    return "\n".join(parts) + "\n"


def pack_udmf_wad(map_lump_name: str, textmap: str) -> bytes:
    lumps = [
        (map_lump_name.encode("ascii").ljust(8, b"\x00")[:8], b""),
        (b"TEXTMAP\x00", textmap.encode("utf-8")),
        (b"ENDMAP\x00\x00", b""),
    ]
    header_size = 12
    data = bytearray()
    directory = bytearray()
    offset = header_size
    for nm8, payload in lumps:
        directory += struct.pack("<II8s", offset, len(payload), nm8)
        data += payload
        offset += len(payload)
    header = struct.pack("<4sII", b"PWAD", len(lumps), header_size + len(data))
    return bytes(header + data + directory)


# Curated pairs of real fan maps from freedm.wad + freedoom2.wad to stitch cleanly into diverse worlds!
FAN_WORLD_RECIPES = [
    (("freedm.wad", "MAP01"), ("freedoom2.wad", "MAP01"), "HYDRO HUB"),
    (("freedm.wad", "MAP04"), ("freedm.wad", "MAP05"), "SUPPLY SECTOR"),
    (("freedoom2.wad", "MAP02"), ("freedm.wad", "MAP02"), "BUNKER WORKS"),
    (("freedm.wad", "MAP08"), ("freedm.wad", "MAP06"), "CONDUIT WING"),
    (("freedoom2.wad", "MAP04"), ("freedm.wad", "MAP09"), "REACTOR CORE"),
    (("freedm.wad", "MAP10"), ("freedm.wad", "MAP11"), "VAULT PASSAGE"),
    (("freedoom2.wad", "MAP05"), ("freedm.wad", "MAP14"), "COOLANT LABS"),
    (("freedm.wad", "MAP16"), ("freedm.wad", "MAP17"), "CITADEL GATE"),
    (("freedoom2.wad", "MAP06"), ("freedm.wad", "MAP20"), "ARCHIVE BLOCK"),
    (("freedm.wad", "MAP21"), ("freedm.wad", "MAP22"), "DEPOT ATRIUM"),
    (("freedoom2.wad", "MAP03"), ("freedm.wad", "MAP25"), "OUTPOST NINE"),
    (("freedm.wad", "MAP27"), ("freedm.wad", "MAP28"), "IRON REFINERY"),
]


def build_unified_world_slots() -> dict[int, tuple]:
    """
    Reuse the same cohesive fan-made map world (HYDRO HUB) across all 26 map slots (MAP01..MAP13 parity A,
    MAP14..MAP26 parity B) for N=0..12 active subdirectories:
      - Player 1 spawns in the middle of the wide-open central courtyard with true unobstructed line-of-sight
        directly facing the '..' Parent Elevator (front nameplate facing P1) and surrounding active doors.
      - ONLY (1 + N) physical directory doors exist on the map (zero sealed filler doors!), placed >= 230u
        from spawn so they never block P1's immediate field of view.
      - Nearest 36 enemy spots are guaranteed unobstructed in the same courtyard around/in front of spawn!
    """
    ma = load_doom_map(WADS_DIR / "freedoom2.wad", "MAP16")
    mb = load_doom_map(WADS_DIR / "freedm.wad", "MAP20")
    base = stitch_two_maps(ma, mb)

    hx, hy, hz = 1884.0, -3716.0, 0.0
    rng = random.Random(1097)
    # Sample courtyard densely, keep enemies INNER (145..440u) and doors OUTER RIM (270..450u, >=144u spaced so zero pods overlap!)
    raw_doors, raw_mons = point_in_sector_bbox_points(
        base, rng, grid_step=44.0, door_spacing=144.0, mon_spacing=92.0, hub_focus=(hx, hy),
    )

    def _segs_intersect(ax: float, ay: float, bx: float, by: float, cx: float, cy: float, dx: float, dy: float) -> bool:
        def ccw(p1x: float, p1y: float, p2x: float, p2y: float, p3x: float, p3y: float) -> bool:
            return (p3y - p1y) * (p2x - p1x) > (p2y - p1y) * (p3x - p1x)
        return ccw(ax, ay, cx, cy, dx, dy) != ccw(bx, by, cx, cy, dx, dy) and ccw(ax, ay, bx, by, cx, cy) != ccw(ax, ay, bx, by, dx, dy)

    blocking: list[tuple[float, float, float, float]] = []
    for ln in base.linedefs:
        v1, v2 = base.verts[ln["v1"]], base.verts[ln["v2"]]
        if ln["sb"] < 0 or ln["blocking"]:
            blocking.append((v1[0], v1[1], v2[0], v2[1]))
        else:
            sf = base.sectors[base.sidedefs[ln["sf"]]["sec"]]
            sb = base.sectors[base.sidedefs[ln["sb"]]["sec"]]
            if min(sf["ch"], sb["ch"]) - max(sf["fh"], sb["fh"]) < 56 or sf["fh"] > hz + 16 or sb["fh"] > hz + 16:
                blocking.append((v1[0], v1[1], v2[0], v2[1]))

    def has_wall_los(x0: float, y0: float, x1: float, y1: float) -> bool:
        return not any(_segs_intersect(x0, y0, x1, y1, ax, ay, bx, by) for ax, ay, bx, by in blocking)

    # Outer courtyard ring for doors (270..520u, flat floor, unobstructed LOS, no overlapping pods)
    hub_doors: list[tuple[float, float, float, int]] = []
    outer_candidates = sorted(
        [d for d in raw_doors if (d[0] - hx) ** 2 + (d[1] - hy) ** 2 >= 265.0 ** 2 and abs(d[2] - hz) <= 16 and has_wall_los(hx, hy, d[0], d[1])],
        key=lambda d: math.hypot(d[0] - hx, d[1] - hy),
    )
    for d in outer_candidates:
        if all((d[0] - ox) ** 2 + (d[1] - oy) ** 2 >= 144.0 ** 2 for ox, oy, _, _ in hub_doors):
            hub_doors.append(d)
        if len(hub_doors) >= 13:
            break
    if len(hub_doors) < 13:
        for d in raw_doors:
            if (d[0] - hx) ** 2 + (d[1] - hy) ** 2 >= 240.0 ** 2 and all((d[0] - ox) ** 2 + (d[1] - oy) ** 2 >= 140.0 ** 2 for ox, oy, _, _ in hub_doors):
                hub_doors.append(d)
            if len(hub_doors) >= 13:
                break

    # Put the cleanest North/South facing visible door as Door 0 ('..' PARENT Elevator)
    hub_doors.sort(key=lambda d: (0 if abs(d[1] - hy) >= 240 and abs(d[0] - hx) <= 180 else 1, math.hypot(d[0] - hx, d[1] - hy)))

    # Point Player 1 directly toward Door 0 ('..' PARENT) across the open inner enemy ring
    face_rad = math.atan2(hub_doors[0][1] - hy, hub_doors[0][0] - hx) if hub_doors else (math.pi * 0.5)
    face_ang = int(round(math.degrees(face_rad))) % 360
    replaced_p1 = False
    for th in base.things:
        if th["type"] == 1:
            th["x"], th["y"], th["angle"] = float(hx), float(hy), face_ang
            replaced_p1 = True
            break
    if not replaced_p1:
        base.things.append({"x": float(hx), "y": float(hy), "angle": face_ang, "type": 1, "flags": 7})

    def _blocked_by_hub_door(x1: float, y1: float) -> bool:
        for dx, dy, _, _ in hub_doors:
            if _segs_intersect(hx, hy, x1, y1, dx - 48, dy - 38, dx + 48, dy + 38):
                return True
        return False

    fx, fy = math.cos(face_rad), math.sin(face_rad)
    # Build tight inner-ring enemy spawns (145..450u) directly visible around & in front of P1!
    cand_mons: list[tuple[float, float, float, int]] = []
    for sp in raw_mons:
        if (sp[0] - hx) ** 2 + (sp[1] - hy) ** 2 < 145.0 ** 2:
            continue
        if any((sp[0] - d[0]) ** 2 + (sp[1] - d[1]) ** 2 < 112.0 ** 2 for d in hub_doors):
            continue
        if all((sp[0] - mx) ** 2 + (sp[1] - my) ** 2 >= 84.0 ** 2 for mx, my, _, _ in cand_mons):
            cand_mons.append(sp)

    def _mon_rank(sp: tuple[float, float, float, int]) -> tuple[int, float]:
        vx, vy = sp[0] - hx, sp[1] - hy
        dist = math.hypot(vx, vy)
        vis = abs(sp[2] - hz) <= 16 and has_wall_los(hx, hy, sp[0], sp[1]) and not _blocked_by_hub_door(sp[0], sp[1])
        dot = (vx * fx + vy * fy) / max(1.0, dist)
        if vis and dist <= 400.0 and dot >= 0.35:
            return (0, dist)
        if vis and dist <= 520.0:
            return (1, dist)
        return (2, dist)

    cand_mons.sort(key=_mon_rank)
    mon_spots = cand_mons
    all_mons = cand_mons

    out: dict[int, tuple] = {}
    for n_dirs in range(13):
        variant = copy.deepcopy(base)
        placed_doors = insert_door_pods(variant, hub_doors, max_doors=1 + n_dirs)
        textmap = to_udmf_textmap(variant)

        for parity in (0, 1):
            slot_idx = (parity * 13) + n_dirs + 1  # MAP01..MAP13 and MAP14..MAP26
            wad_bytes = pack_udmf_wad(f"MAP{slot_idx:02d}", textmap)
            out[slot_idx] = ("HYDRO HUB", wad_bytes, placed_doors, mon_spots, (hx, hy, hz))

    return out


def build_fan_map_entry(slot_idx: int, recipe_idx: int) -> tuple[str, bytes, list[tuple[int, float, float, float]], list[tuple[float, float, float, int]], tuple[float, float, float]]:
    (wad_a, name_a), (wad_b, name_b), title = FAN_WORLD_RECIPES[recipe_idx]
    ma = load_doom_map(WADS_DIR / wad_a, name_a)
    mb = load_doom_map(WADS_DIR / wad_b, name_b)
    stitched = stitch_two_maps(ma, mb)

    p1 = next((t for t in stitched.things if t["type"] == 1), None)
    px, py = (p1["x"], p1["y"]) if p1 else (0.0, 0.0)
    p1_z = 0.0

    rng = random.Random(1000 + slot_idx * 97)
    door_spots, mon_spots = point_in_sector_bbox_points(stitched, rng)

    door_spots = [sp for sp in door_spots if (sp[0] - px) ** 2 + (sp[1] - py) ** 2 > 130.0 ** 2]
    door_spots.sort(key=lambda sp: math.hypot(sp[0] - px, sp[1] - py))
    placed_doors = insert_door_pods(stitched, door_spots)

    mon_spots = [sp for sp in mon_spots if (sp[0] - px) ** 2 + (sp[1] - py) ** 2 > 150.0 ** 2]
    mon_spots.sort(key=lambda sp: math.hypot(sp[0] - px, sp[1] - py))
    near_spots = [s for s in mon_spots if math.hypot(s[0] - px, s[1] - py) < 1200.0]
    far_spots = [s for s in mon_spots if math.hypot(s[0] - px, s[1] - py) >= 1200.0]
    combined_mons = near_spots + far_spots

    lump_name = f"MAP{slot_idx:02d}"
    textmap = to_udmf_textmap(stitched)
    wad_bytes = pack_udmf_wad(lump_name, textmap)
    return title, wad_bytes, placed_doors, combined_mons, (px, py, p1_z)


if __name__ == "__main__":
    for idx in range(len(FAN_WORLD_RECIPES)):
        title, wbytes, doors, spots, p1 = build_fan_map_entry(idx + 1, idx)
        print(f"MAP{idx+1:02d} [{title}]: {len(wbytes)//1024} KB, doors={len(doors)}, enemy_spots={len(spots)}, P1={p1}")
