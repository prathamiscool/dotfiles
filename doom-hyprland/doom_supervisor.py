#!/usr/bin/env python3
"""
Persistent Doom-Hyprland Filesystem Supervisor:
- Launches UZDoom cleanly (100% opaque Doom look, con_notifylines=0 so top HUD is spotless)
- Lazy/async per-directory loading: reads ONLY the entered directory on demand
- Plays EVERYTHING directly inside Doom (no external mpv video popup!):
  * Text / Code / PDF / Archives / Binary -> scrollable Doom x Quake x Postal 2 reader
  * Audio (.mp3/.flac/.ogg/.wav) -> live headless mpv audio + cassette HUD
  * Images (.png/.jpg/.webp)     -> 6-bit fast RGB canvas right inside Doom
  * Video (.mp4/.mkv/.webm)      -> live ffmpeg 56x32 RGB stream + synced mpv audio inside Doom!
"""
import json
import os
import re
import socket
import subprocess
import sys
import tarfile
import threading
import time
import zipfile
from pathlib import Path
from PIL import Image

from doom_mapgen import classify_file, generate_pk3, human_size, list_directory, pick_slot_for_dir

BASE_DIR = Path(__file__).resolve().parent
UZDOOM_DIR = BASE_DIR / "bin/uzdoom-app/usr/share/games/uzdoom"
UZDOOM_BIN = BASE_DIR / "bin/uzdoom-app/usr/bin/uzdoom"
UZDOOM_LIB = BASE_DIR / "bin/uzdoom-app/usr/lib"
BRIDGE_SO = BASE_DIR / "bridge/libdoom_bridge.so"
IWAD = BASE_DIR / "wads/freedoom2.wad"
INI_PATH = BASE_DIR / "config/uzdoom.ini"
MPV_SOCK = "/tmp/doom_mpv.sock"

STX = "\ue001"
ETX = "\ue002"

RE_CD = re.compile(r"@@DOOMFS:CD:(\d+)")
RE_UP = re.compile(r"@@DOOMFS:UP\b")
RE_INSPECT = re.compile(r"@@DOOMFS:INSPECT:(\d+)")
RE_VCLOSE = re.compile(r"@@DOOMFS:VCLOSE\b")
RE_VCMD = re.compile(r"@@DOOMFS:VCMD:(\S+)")

# Doom Font.CR_* constants
CR_BRICK = 0
CR_TAN = 1
CR_RED = 2
CR_GOLD = 3
CR_GREEN = 4
CR_GREY = 5
CR_ORANGE = 8
CR_WHITE = 9

AUDIO_EXTS = {".mp3", ".flac", ".ogg", ".wav", ".opus", ".m4a", ".aac", ".wma"}
VIDEO_EXTS = {".mp4", ".mkv", ".webm", ".mov", ".avi", ".m4v", ".flv"}
IMAGE_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp"}


def sanitize(s: str) -> str:
    return "".join(c if 32 <= ord(c) < 127 else " " for c in s).replace("|", "/")


def apply_doom_window_rule(fullscreen: bool = False):
    """Keep Doom 100% solid opaque like real Doom, and optionally fullscreen on Hyprland."""
    try:
        fs_part = ", fullscreen = true" if fullscreen else ", fullscreen = false"
        subprocess.run(
            [
                "hyprctl", "eval",
                f"hl.window_rule({{ match = {{ class = '^(org\\\\.zdoom\\\\.UZDoom|uzdoom)$' }}, opacity = '1.0 override 1.0 override'{fs_part} }})",
            ],
            capture_output=True, timeout=1.5,
        )
        if fullscreen:
            def _fs_watcher():
                for _ in range(25):
                    time.sleep(0.15)
                    try:
                        cs = json.loads(subprocess.run(["hyprctl", "clients", "-j"], capture_output=True, text=True, timeout=1.0).stdout)
                        dc = next((c for c in cs if "uzdoom" in (c.get("class") or "").lower()), None)
                        if dc and dc.get("address"):
                            if not dc.get("fullscreen", 0):
                                subprocess.run(["hyprctl", "eval", "hl.dispatch(hl.dsp.window.fullscreen({ mode = 'fullscreen', action = 'set' }))"], capture_output=True, timeout=1.0)
                            return
                    except Exception:
                        pass
            threading.Thread(target=_fs_watcher, daemon=True).start()
    except Exception:
        pass


def wrap_text_lines(raw_lines: list[str], width: int = 94, max_lines: int = 320) -> list[tuple[int, str]]:
    out: list[tuple[int, str]] = []
    for raw in raw_lines:
        clean = raw.replace("\t", "    ").rstrip("\r\n")
        clean = "".join(c if 32 <= ord(c) < 127 else " " for c in clean).replace("|", "/")
        cr = CR_TAN
        stripped = clean.lstrip()
        if stripped.startswith("#") or stripped.startswith("//") or stripped.startswith("--"):
            cr = CR_GREEN
        elif stripped.startswith("[") or stripped.startswith("{") or stripped.startswith("class ") or stripped.startswith("def "):
            cr = CR_GOLD

        if len(clean) == 0:
            out.append((CR_GREY, ""))
        else:
            for pos in range(0, len(clean), width):
                out.append((cr, clean[pos:pos + width]))
                if len(out) >= max_lines:
                    out.append((CR_ORANGE, "... [Truncated for in-engine view] ..."))
                    return out
    return out


def encode_rgb4_rows(raw_rgb: bytes, w: int, h: int) -> list[str]:
    """Encode RGB24 buffer into compact 2-char-per-pixel RGB444 base-90 ('!'..'z') strings."""
    rows = []
    stride = w * 3
    for y in range(h):
        chunk = raw_rgb[y * stride:(y + 1) * stride]
        parts = []
        for x in range(0, stride, 3):
            val = ((chunk[x] >> 4) << 8) | ((chunk[x + 1] >> 4) << 4) | (chunk[x + 2] >> 4)
            parts.append(chr(33 + (val // 90)) + chr(33 + (val % 90)))
        rows.append("".join(parts))
    return rows


def mpv_ipc(cmd_list: list) -> dict | None:
    try:
        s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        s.settimeout(0.25)
        s.connect(MPV_SOCK)
        s.sendall((json.dumps({"command": cmd_list}) + "\n").encode("utf-8"))
        resp = s.recv(4096).decode("utf-8", "ignore").splitlines()
        s.close()
        if resp:
            return json.loads(resp[0])
    except Exception:
        return None
    return None


class DoomSession:
    def __init__(self, start_dir: Path, fullscreen: bool = False):
        self.cwd = start_dir.resolve()
        self.fullscreen = fullscreen
        self.page = 0
        self.pk3_path, self.dirs, self.files, self.cur_slot = generate_pk3(self.cwd)
        self.r_fd, self.w_fd = os.pipe()
        self.write_lock = threading.Lock()
        self.stop_all = threading.Event()
        self.mpv_proc: subprocess.Popen | None = None
        self.ffmpeg_proc: subprocess.Popen | None = None
        self.media_thread: threading.Thread | None = None
        self.media_stop = threading.Event()
        self.inspected_file: Path | None = None
        self.video_paused = False
        self.video_pos = 0.0
        self.video_resync = threading.Event()
        self.video_seek_target = 0.0
        self.media_win_seq = 0

    def send_raw(self, data: bytes):
        with self.write_lock:
            try:
                view = memoryview(data)
                while view:
                    n = os.write(self.w_fd, view)
                    view = view[n:]
            except OSError:
                pass

    def send_packet(self, payload: str):
        clean = payload.replace(STX, "").replace(ETX, "")
        self.send_raw((STX + clean + ETX).encode("utf-8"))

    def stop_media(self):
        self.media_stop.set()
        for p_attr in ("ffmpeg_proc", "mpv_proc"):
            proc = getattr(self, p_attr, None)
            if proc and proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(timeout=0.5)
                except subprocess.TimeoutExpired:
                    proc.kill()
            setattr(self, p_attr, None)
        try:
            os.unlink(MPV_SOCK)
        except OSError:
            pass
        self.video_paused = False

    def push_directory_async(self, new_cwd: Path, page: int = 0):
        threading.Thread(target=self.push_directory, args=(new_cwd, page), daemon=True).start()

    def push_directory(self, new_cwd: Path, page: int = 0):
        try:
            self.cwd = new_cwd.resolve()
            self.page = page
            self.dirs, self.files, has_more = list_directory(self.cwd, self.page)
            if has_more and not self.files and not any(d and d != "__NEXT_PAGE__" for d in self.dirs):
                self.page = 0
                self.dirs, self.files, _ = list_directory(self.cwd, 0)
            active_dirs = sum(1 for d in self.dirs if d)
            self.cur_slot = pick_slot_for_dir(self.cwd, self.cur_slot, active_dirs)
            has_up = 1 if (self.cwd != self.cwd.parent or self.page > 0) else 0

            page_tag = f" [p{self.page + 1}]" if self.page > 0 else ""
            self.send_packet(f"GO|S|{sanitize(str(self.cwd) + page_tag)}|{self.cur_slot}|{has_up}")
            for idx in range(12):
                entry = self.dirs[idx] if idx < len(self.dirs) else ""
                if entry == "__NEXT_PAGE__":
                    self.send_packet(f"GO|D|{idx}|1|NEXT PAGE ->")
                elif entry:
                    self.send_packet(f"GO|D|{idx}|1|{sanitize(entry.name)}")
                else:
                    self.send_packet(f"GO|D|{idx}|0|")
            for idx, f in enumerate(self.files):
                tier, cat = classify_file(f)
                try:
                    sz_s = human_size(f.stat().st_size)
                except OSError:
                    sz_s = "0B"
                self.send_packet(f"GO|F|{idx}|{tier}|{cat}|{sz_s}|{sanitize(f.name)}")
            self.send_packet("GO|E")
        except Exception as exc:
            print(f"@@DOOMFS:ERR:{exc}", flush=True)

    def _get_doom_media_box(self) -> tuple[int, int, int, int, int, int, str] | None:
        """Compute exact interior pixel rectangle of Doom's Postal-2 viewer inside its Hyprland tile."""
        try:
            cs_raw = subprocess.run(["hyprctl", "clients", "-j"], capture_output=True, text=True, timeout=1.5)
            ms_raw = subprocess.run(["hyprctl", "monitors", "-j"], capture_output=True, text=True, timeout=1.5)
            clients = json.loads(cs_raw.stdout)
            monitors = json.loads(ms_raw.stdout)
            doom_cs = [
                c for c in clients
                if "uzdoom" in (c.get("class") or "").lower() or "uzdoom" in (c.get("initialClass") or "").lower()
            ]
            if not doom_cs:
                return None
            doom_cs.sort(key=lambda c: c.get("focusHistoryID", 999))
            dc = doom_cs[0]
            wx, wy = int(dc["at"][0]), int(dc["at"][1])
            ww, wh = int(dc["size"][0]), int(dc["size"][1])
            mon_id = dc.get("monitor")
            mon = next((m for m in monitors if m.get("id") == mon_id), monitors[0] if monitors else {})
            mx, my = int(mon.get("x", 0)), int(mon.get("y", 0))

            # Map Doom's 1280x720 virtual Postal-2 interior (x:52..1228, y:84..584) to exact screen pixels
            px = wx + int(52 * ww / 1280.0)
            py = wy + int(84 * wh / 720.0)
            pw = max(64, int(1176 * ww / 1280.0))
            ph = max(48, int(500 * wh / 720.0))
            return px, py, pw, ph, px - mx, py - my, dc.get("address", "")
        except Exception:
            return None

    def _spawn_embedded_mpv(self, f: Path, is_image: bool) -> bool:
        box = self._get_doom_media_box()
        if not box:
            return False
        px, py, pw, ph, rx, ry, doom_addr = box
        self.media_win_seq += 1
        app_id = f"doom_embedded_media_{self.media_win_seq}"

        try:
            subprocess.run(
                [
                    "hyprctl", "eval",
                    f"hl.window_rule({{ match = {{ class = '^{app_id}$' }}, float = true, pin = true, no_initial_focus = true, "
                    f"border_size = 0, rounding = 0, no_shadow = true, no_anim = true, no_blur = true, "
                    f"opacity = '1.0 override 1.0 override', move = '{rx} {ry}', size = '{pw} {ph}' }})",
                ],
                capture_output=True, timeout=1.0,
            )
        except Exception:
            return False

        try:
            os.unlink(MPV_SOCK)
        except OSError:
            pass

        cmd = [
            "mpv",
            f"--wayland-app-id={app_id}",
            "--no-border", "--no-osc",
            "--no-input-default-bindings", "--input-vo-keyboard=no",
            "--background-color=#0c0c0c", "--keepaspect=yes", "--keep-open=yes",
            f"--input-ipc-server={MPV_SOCK}",
        ]
        if is_image:
            cmd.extend(["--pause", "--image-display-duration=inf"])
        cmd.append(str(f))

        self.media_stop.clear()
        self.video_paused = False
        self.mpv_proc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return True

    def inspect_file(self, f: Path):
        self.stop_media()
        self.inspected_file = f
        ext = f.suffix.lower()
        try:
            sz_str = human_size(f.stat().st_size)
        except OSError:
            sz_str = "?"

        self.send_packet("V|CLR")

        # 1. Audio stream inside Doom HUD
        if ext in AUDIO_EXTS:
            self.send_packet(f"V|META|AUDIO|{sanitize(f.name)}|{sz_str} - AUDIO")
            try:
                os.unlink(MPV_SOCK)
            except OSError:
                pass
            self.media_stop.clear()
            self.mpv_proc = subprocess.Popen(
                ["mpv", "--no-video", f"--input-ipc-server={MPV_SOCK}", str(f)],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            )
            self.send_packet(f"V|AUD|1|0|0|{sanitize(f.name)}")
            self.media_thread = threading.Thread(target=self._poll_audio_hud, args=(f.name,), daemon=True)
            self.media_thread.start()
            return

        # 2. Video played at FULL HD inside Doom's Postal-2 viewer box + synced controls!
        if ext in VIDEO_EXTS:
            self.send_packet(f"V|META|VIDEO|{sanitize(f.name)}|{sz_str} - VIDEO")
            if self._spawn_embedded_mpv(f, is_image=False):
                self.send_packet(f"V|AUD|1|0|0|{sanitize(f.name)}")
                self.media_thread = threading.Thread(target=self._poll_audio_hud, args=(f.name,), daemon=True)
                self.media_thread.start()
                return

            vw, vh = 40, 22
            self.send_packet(f"V|II|{vw}|{vh}")
            try:
                os.unlink(MPV_SOCK)
            except OSError:
                pass
            self.media_stop.clear()
            self.video_paused = False
            self.mpv_proc = subprocess.Popen(
                ["mpv", "--no-video", f"--input-ipc-server={MPV_SOCK}", str(f)],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            )
            self.media_thread = threading.Thread(target=self._stream_video_inside_doom, args=(f, vw, vh), daemon=True)
            self.media_thread.start()
            return

        # 3. Images rendered at FULL native sharpness inside Doom's Postal-2 viewer box!
        if ext in IMAGE_EXTS:
            try:
                with Image.open(f) as im:
                    orig_w, orig_h = im.size
                    self.send_packet(f"V|META|IMAGE|{sanitize(f.name)}|{orig_w}x{orig_h} - {sz_str}")
                    if self._spawn_embedded_mpv(f, is_image=True):
                        return
                    im_rgb = im.convert("RGB")
                    im_rgb.thumbnail((44, 24), Image.Resampling.BILINEAR)
                    rw, rh = im_rgb.size
                    self.send_packet(f"V|II|{rw}|{rh}")
                    for y, row_str in enumerate(encode_rgb4_rows(im_rgb.tobytes(), rw, rh)):
                        self.send_packet(f"V|IR|{y}|{row_str}")
                        if y % 2 == 1:
                            time.sleep(0.015)
                    return
            except Exception:
                pass

        # 4. Rich non-binary inspection for PDF, Archives, Text, & Binaries
        lines: list[tuple[int, str]] = []
        kind_label = "TEXT"

        if ext == ".pdf":
            kind_label = "PDF"
            res = subprocess.run(["pdftotext", str(f), "-"], capture_output=True, text=True, timeout=3)
            if res.returncode == 0 and res.stdout.strip():
                lines = wrap_text_lines(res.stdout.splitlines())
            else:
                lines = [(CR_ORANGE, "Scanned or protected PDF - no selectable text found.")]
        elif ext == ".zip":
            kind_label = "ARCHIVE"
            try:
                with zipfile.ZipFile(f, "r") as zf:
                    lines.append((CR_GOLD, f"ZIP ARCHIVE ({len(zf.infolist())} entries):"))
                    lines.append((CR_GREY, "-" * 60))
                    for info in zf.infolist()[:120]:
                        lines.append((CR_TAN, f"{human_size(info.file_size):>7}  {sanitize(info.filename)}"))
            except Exception as exc:
                lines = [(CR_RED, f"Archive error: {sanitize(str(exc))}")]
        elif ext in (".tar", ".gz", ".xz", ".zst", ".tgz", ".bz2"):
            kind_label = "ARCHIVE"
            try:
                with tarfile.open(f, "r:*") as tf:
                    members = tf.getmembers()[:120]
                    lines.append((CR_GOLD, f"TAR ARCHIVE ({len(members)}+ entries):"))
                    lines.append((CR_GREY, "-" * 60))
                    for m in members:
                        lines.append((CR_TAN, f"{human_size(m.size):>7}  {sanitize(m.name)}"))
            except Exception as exc:
                lines = [(CR_RED, f"Archive check: {sanitize(str(exc))}")]
        else:
            raw_head = b""
            try:
                with open(f, "rb") as fp:
                    raw_head = fp.read(4096)
            except OSError as exc:
                lines = [(CR_RED, f"Read error: {sanitize(str(exc))}")]

            if b"\x00" in raw_head or (raw_head and sum(b < 9 or (13 < b < 32) for b in raw_head) > len(raw_head) * 0.25):
                kind_label = "INFO"
                fdesc = subprocess.run(["file", "-b", str(f)], capture_output=True, text=True, timeout=1.5).stdout.strip()
                lines.append((CR_GOLD, f"FORMAT: {sanitize(fdesc)}"))
                lines.append((CR_TAN, f"SIZE:   {sz_str}"))
                lines.append((CR_GREY, "-" * 60))
                lines.append((CR_ORANGE, "READABLE EMBEDDED METADATA / STRINGS:"))
                sres = subprocess.run(["strings", "-n", "6", str(f)], capture_output=True, text=True, timeout=2)
                if sres.returncode == 0:
                    lines.extend(wrap_text_lines(sres.stdout.splitlines()[:80]))
            else:
                try:
                    txt = f.read_text(encoding="utf-8", errors="replace")
                    lines = wrap_text_lines(txt.splitlines())
                except OSError as exc:
                    lines = [(CR_RED, f"Read error: {sanitize(str(exc))}")]

        self.send_packet(f"V|META|TEXT|{sanitize(f.name)}|{sz_str} - {kind_label}")
        for cr, ln in lines:
            self.send_packet(f"V|LN|{cr}|{ln}")

    def _stream_video_inside_doom(self, f: Path, vw: int, vh: int):
        frame_bytes = vw * vh * 3
        time.sleep(0.15)
        self.video_seek_target = 0.0

        while not self.media_stop.is_set():
            self.video_resync.clear()
            self.ffmpeg_proc = subprocess.Popen(
                [
                    "ffmpeg", "-ss", f"{self.video_seek_target:.2f}", "-re", "-i", str(f),
                    "-an", "-vf", f"scale={vw}:{vh}:flags=fast_bilinear,fps=3",
                    "-f", "rawvideo", "-pix_fmt", "rgb24", "-",
                ],
                stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
            )
            assert self.ffmpeg_proc.stdout is not None
            last_hud = 0.0
            resynced = False
            while not self.media_stop.is_set():
                if self.video_resync.is_set():
                    resynced = True
                    break
                if self.video_paused:
                    time.sleep(0.08)
                    continue
                buf = self.ffmpeg_proc.stdout.read(frame_bytes)
                if len(buf) < frame_bytes:
                    break
                rows = encode_rgb4_rows(buf, vw, vh)
                for y, row_str in enumerate(rows):
                    if self.media_stop.is_set() or self.video_resync.is_set():
                        break
                    self.send_packet(f"V|IR|{y}|{row_str}")
                    time.sleep(0.013)
                now = time.monotonic()
                if now - last_hud > 0.35:
                    last_hud = now
                    pos_r = mpv_ipc(["get_property", "time-pos"])
                    dur_r = mpv_ipc(["get_property", "duration"])
                    pos = float(pos_r.get("data", 0.0) or 0.0) if pos_r else 0.0
                    dur = float(dur_r.get("data", 0.0) or 0.0) if dur_r else 0.0
                    self.video_pos = pos
                    self.send_packet(f"V|AUD|{0 if self.video_paused else 1}|{pos:.1f}|{dur:.1f}|{sanitize(f.name)}")
            if not resynced:
                break

    def _poll_audio_hud(self, title: str):
        time.sleep(0.35)
        while not self.media_stop.is_set() and self.mpv_proc and self.mpv_proc.poll() is None:
            pos_r = mpv_ipc(["get_property", "time-pos"])
            dur_r = mpv_ipc(["get_property", "duration"])
            pause_r = mpv_ipc(["get_property", "pause"])
            pos = float(pos_r.get("data", 0.0) or 0.0) if pos_r else 0.0
            dur = float(dur_r.get("data", 0.0) or 0.0) if dur_r else 0.0
            paused = bool(pause_r.get("data", False)) if pause_r else False
            self.send_packet(f"V|AUD|{0 if paused else 1}|{pos:.1f}|{dur:.1f}|{sanitize(title)}")
            time.sleep(0.35)

    def handle_viewer_cmd(self, cmd: str):
        if cmd == "TOGGLE":
            self.video_paused = not self.video_paused
            mpv_ipc(["cycle", "pause"])
        elif cmd in ("BACK", "FWD"):
            delta = -5.0 if cmd == "BACK" else 5.0
            mpv_ipc(["seek", delta, "relative"])
            self.video_seek_target = max(0.0, self.video_pos + delta)
            self.video_resync.set()
            if self.ffmpeg_proc and self.ffmpeg_proc.poll() is None:
                self.ffmpeg_proc.terminate()

    def run(self):
        apply_doom_window_rule(self.fullscreen)
        env = os.environ.copy()
        prev_ld = env.get("LD_LIBRARY_PATH", "")
        env["LD_LIBRARY_PATH"] = f"{UZDOOM_LIB}:{prev_ld}" if prev_ld else str(UZDOOM_LIB)
        prev_preload = env.get("LD_PRELOAD", "")
        env["LD_PRELOAD"] = f"{BRIDGE_SO}:{prev_preload}" if prev_preload else str(BRIDGE_SO)
        env["DOOM_BRIDGE_FD"] = str(self.r_fd)

        cmd = [
            "stdbuf", "-oL",
            str(UZDOOM_BIN),
            "-iwad", str(IWAD),
            "-file", str(self.pk3_path),
            "-config", str(INI_PATH),
            "-stdout",
            "-warp", str(self.cur_slot),
            "+set", "con_notifylines", "0",
            "+set", "show_messages", "0",
            "+set", "i_pauseinbackground", "0",
            "+set", "vid_activeinbackground", "1",
        ]

        proc = subprocess.Popen(
            cmd,
            cwd=str(UZDOOM_DIR),
            env=env,
            pass_fds=(self.r_fd,),
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            bufsize=1,
        )
        os.close(self.r_fd)

        assert proc.stdout is not None
        try:
            for raw_line in proc.stdout:
                line = raw_line.strip()
                if not line:
                    continue
                if "@@DOOMFS:" in line or "error" in line.lower() or "script" in line.lower():
                    print(line, flush=True)

                if m := RE_CD.search(line):
                    idx = int(m.group(1))
                    if 0 <= idx < len(self.dirs):
                        entry = self.dirs[idx]
                        if entry == "__NEXT_PAGE__":
                            self.push_directory_async(self.cwd, self.page + 1)
                        elif entry:
                            self.push_directory_async(entry, 0)
                elif RE_UP.search(line):
                    if self.page > 0:
                        self.push_directory_async(self.cwd, self.page - 1)
                    else:
                        self.push_directory_async(self.cwd.parent, 0)
                elif m := RE_INSPECT.search(line):
                    idx = int(m.group(1))
                    if 0 <= idx < len(self.files):
                        threading.Thread(target=self.inspect_file, args=(self.files[idx],), daemon=True).start()
                elif RE_VCLOSE.search(line):
                    self.stop_media()
                elif m := RE_VCMD.search(line):
                    self.handle_viewer_cmd(m.group(1))
        finally:
            self.stop_all.set()
            self.stop_media()
            try:
                os.close(self.w_fd)
            except OSError:
                pass
            if proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(timeout=2)
                except subprocess.TimeoutExpired:
                    proc.kill()


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(line_buffering=True)
    args = sys.argv[1:]
    fullscreen = os.environ.get("DOOMFS_FULLSCREEN", "") == "1"
    start_arg = None
    for a in args:
        if a in ("--fullscreen", "-f"):
            fullscreen = True
        elif start_arg is None:
            start_arg = a
    start = Path(start_arg).resolve() if start_arg else Path.home()
    DoomSession(start, fullscreen=fullscreen).run()


if __name__ == "__main__":
    main()
