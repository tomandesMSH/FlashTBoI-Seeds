"""Seeds for The Binding of Isaac (Flash): patcher.

Builds a modded copy of the game from YOUR OWN installation. No game files are distributed: this script
reads the game from your PC and adds the Seeds code (seeds_payload.json, next to this script).

Usage: double-click Seeds_Patcher.exe (it downloads the projector too), or with Python 3.8+ (no extra packages):
    python seeds_patcher.py                    # find the Steam install, build "Seeds/isaac_seeds.swf"
    python seeds_patcher.py --game "D:/Games/The Binding Of Isaac"
    python seeds_patcher.py --swf isaac.swf    # patch an already extracted SWF instead
    python seeds_patcher.py --swf "Stats HUD/isaac_stats.swf"   # together with other mods
    python seeds_patcher.py --get-projector    # also download Adobe's Flash Player 32 projector

How it works: the Steam game (Isaac.exe) is an MDM Zinc projector that keeps the game SWF encrypted. The patcher
copies the game folder to a temporary folder, starts that copy for a few seconds, reads the decrypted SWF from its
memory, closes it, and inserts the Seeds payload into the SWF's first frame. The random numbers that decide what a run
looks like are replaced with calls to the mod's generator (see "bytecode patches" below). Your installation is never modified.
Play the result with Adobe's standalone Flash Player 32 projector ("Seeds.exe" is created for you).
"""
import argparse
import base64
import ctypes
import hashlib
import json
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import time
import urllib.request
import zlib

FROZEN = getattr(sys, "frozen", False)  # running as the PyInstaller exe (Seeds_Patcher.exe)
HERE = getattr(sys, "_MEIPASS", os.path.dirname(os.path.abspath(__file__)))  # the exe bundles the payload
PAYLOAD = os.path.join(HERE, "seeds_payload.json")
STEAM_DIRS = [r"C:\Program Files (x86)\Steam", r"C:\Program Files\Steam"]
GAME_SUBDIR = os.path.join("steamapps", "common", "The Binding Of Isaac")
PROJECTOR_URL = "https://fpdownload.macromedia.com/pub/flashplayer/updaters/32/flashplayer_32_sa.exe"
PROJECTOR_SHA256 = "a4b333ac1da12026989549015303d82231982838bccfb544ba5fd188746066f0"

# tags whose body starts with a u16 character id
DEFINE_TAGS = {2, 6, 7, 10, 11, 13, 14, 20, 21, 22, 32, 33, 34, 35, 36, 37, 39, 46, 48, 60, 62, 75, 83, 84, 87, 90, 91}
TAG_SHOWFRAME, TAG_END, TAG_DOACTION, TAG_LOSSLESS2, TAG_SPRITE, TAG_EXPORT = 1, 0, 12, 36, 39, 56


# ---------------------------------------------------------------- SWF helpers

def tag_header(code, length):
    if length < 0x3F:
        return struct.pack("<H", (code << 6) | length)
    return struct.pack("<HI", (code << 6) | 0x3F, length)


def first_tag_offset(d):
    nb = d[8] >> 3
    return 8 + (5 + 4 * nb + 7) // 8 + 4


def walk_tags(d, p, end):
    """Yields (code, tag_start, body_start, body_length) up to and including the End tag."""
    while p + 2 <= end:
        h = struct.unpack("<H", d[p:p + 2])[0]
        code, length, start = h >> 6, h & 0x3F, p
        p += 2
        if length == 0x3F:
            length = struct.unpack("<I", d[p:p + 4])[0]
            p += 4
        yield code, start, p, length
        p += length
        if code == TAG_END:
            return


def decompress(d):
    if d[:3] == b"CWS":
        return b"FWS" + d[3:8] + zlib.decompress(d[8:])
    if d[:3] != b"FWS":
        raise ValueError("not an SWF file")
    return d


def tags_ok(d):
    """True if d is an uncompressed SWF whose tag list walks exactly to its End tag."""
    if len(d) < 30 or d[:3] != b"FWS":
        return False
    end = None
    for code, start, body, length in walk_tags(d, first_tag_offset(d), len(d)):
        if code == TAG_END:
            end = body + length
    return end == len(d)


def exported_names(d):
    """Names of the ExportAssets entries of an uncompressed SWF (e.g. "eid_atlas" when EID Flash is in it)."""
    names = set()
    for code, start, body, length in walk_tags(d, first_tag_offset(d), len(d)):
        if code == TAG_EXPORT:
            count, p = struct.unpack("<H", d[body:body + 2])[0], body + 2
            for _ in range(count):
                end = d.index(b"\0", p + 2)
                names.add(d[p + 2:end].decode("utf-8", "replace"))
                p = end + 1
    return names


def apply_payload(swf, payload):
    """Apply the payload's bytecode patches and insert its tags into frame 1 of the root timeline, before its ShowFrame."""
    d = apply_patches(decompress(swf), payload.get("patches", []))
    max_id, show_frame = 0, None
    for code, start, body, length in walk_tags(d, first_tag_offset(d), len(d)):
        if code in DEFINE_TAGS:
            max_id = max(max_id, struct.unpack("<H", d[body:body + 2])[0])
        if show_frame is None and code == TAG_SHOWFRAME:
            show_frame = start
    if show_frame is None:
        raise ValueError("SWF has no frames")
    new = b""
    for i, bitmap in enumerate(payload["bitmaps"]):
        cid = max_id + 1 + i
        body = struct.pack("<H", cid) + base64.b64decode(bitmap["lossless2"])
        new += tag_header(TAG_LOSSLESS2, len(body)) + body
        export = struct.pack("<HH", 1, cid) + bitmap["name"].encode("utf-8") + b"\0"
        new += tag_header(TAG_EXPORT, len(export)) + export
    new += base64.b64decode(payload["doaction"])  # complete DoAction tag (header + actions) with the mod's code
    out = d[:show_frame] + new + d[show_frame:]
    return out[:4] + struct.pack("<I", len(out)) + out[8:]


# ---------------------------------------------------------------- bytecode patches
#
# ActionScript 2 compiles random(n) to an instruction of its own (ActionRandomNumber), so a mod can't replace it with a
# function. A payload may therefore carry "patches": a list of {"type": "random", "sprite": id, "count": n,
# "function": name, "math_function": name, "calls": [[index, site], ...]}. In the scripts of that sprite, the random
# numbers with these indices (counting every random(n) and Math.random() in the order of the bytecode) become calls:
#     random(n)      ->  <function>(site, n)
#     Math.random()  ->  <math_function>(site)
# Nothing of the game is in the payload, only the indices. "count" must match, so another game version is refused.

ACT_POP, ACT_RANDOM, ACT_CALL, ACT_METHOD = 0x17, 0x30, 0x3D, 0x52
ACT_POOL, ACT_FUNCTION2, ACT_PUSH, ACT_JUMP, ACT_FUNCTION, ACT_IF = 0x88, 0x8E, 0x96, 0x99, 0x9B, 0x9D
ACT_REFUSED = {0x8A: "WaitForFrame", 0x8D: "WaitForFrame2", 0x8F: "Try", 0x94: "With"}  # not in the game; not relocated here
PUSH_SIZES = {1: 4, 2: 0, 3: 0, 4: 1, 5: 1, 6: 8, 7: 4, 8: 1, 9: 2}


class PatchError(ValueError):
    pass


def actions(code):
    """Yields (code, start, body start, end) of every action, function bodies included."""
    p = 0
    while p < len(code):
        body = p + 3 if code[p] >= 0x80 else p + 1
        end = body + (struct.unpack("<H", code[p + 1:p + 3])[0] if code[p] >= 0x80 else 0)
        yield code[p], p, body, end
        p = end


def last_pushed_string(body, pool):
    """The last value of a Push action if it is a string, else None."""
    p, value = 0, None
    while p < len(body):
        kind, p = body[p], p + 1
        if kind == 0:
            end = body.index(b"\0", p)
            value, p = body[p:end], end + 1
            continue
        size = PUSH_SIZES[kind]
        value = pool[int.from_bytes(body[p:p + size], "little")] if kind in (8, 9) else None
        p += size
    return value


def call_function(name, site, args):
    """Push site, args, name; CallFunction. (n is on the stack already when args is 2, and is the second argument.)"""
    body = b"\x07" + struct.pack("<i", site) + b"\x07" + struct.pack("<i", args) + b"\0" + name.encode("ascii") + b"\0"
    return bytes([ACT_PUSH]) + struct.pack("<H", len(body)) + body + bytes([ACT_CALL])


def patch_random(code, patch, seen):
    """Replaces the random numbers of one script. seen: how many the sprite's scripts before it had. Returns (code, seen)."""
    sites = dict((i, s) for i, s in patch["calls"])
    pool, pushed, edits, relocate = [], None, {}, []
    for op, start, body, end in actions(code):
        if op == ACT_POOL:
            pool = code[body + 2:end].split(b"\0")
        elif op == ACT_RANDOM or op == ACT_METHOD and pushed == b"random":
            if seen in sites:
                if op == ACT_RANDOM:
                    edits[start] = call_function(patch["function"], sites[seen], 2)
                else:  # the stack has: argument count (0), Math, "random"
                    edits[start] = bytes([ACT_POP]) * 3 + call_function(patch["math_function"], sites[seen], 1)
            seen += 1
        elif op in (ACT_JUMP, ACT_IF):
            relocate.append((body, end, "<h"))
        elif op in (ACT_FUNCTION, ACT_FUNCTION2):
            relocate.append((end - 2, end, "<H"))
        elif op in ACT_REFUSED:
            raise PatchError("this script has an action that can't be moved: " + ACT_REFUSED[op])
        pushed = last_pushed_string(code[body:end], pool) if op == ACT_PUSH else None
    if not edits:
        return code, seen

    out, moved, p = bytearray(), {}, 0  # moved: old offset of every action -> new offset
    for op, start, body, end in actions(code):
        moved[start] = len(out)
        out += edits.get(start, code[start:end])
    moved[len(code)] = len(out)
    for field, end, fmt in relocate:  # jump distances and function lengths, both counted from the end of the action
        old = struct.unpack(fmt, code[field:field + 2])[0]
        if end + old not in moved:
            raise PatchError("a jump doesn't lead to an action")
        new_end = moved[end]
        try:
            out[new_end - 2:new_end] = struct.pack(fmt, moved[end + old] - new_end)
        except struct.error:
            raise PatchError("a script got too long")
    return bytes(out), seen


def apply_patches(d, patches):
    """Applies a payload's bytecode patches to an uncompressed SWF."""
    for patch in patches:
        if patch.get("type") != "random":
            raise PatchError(f"unknown patch type {patch.get('type')!r}; a newer version of this program is needed")
        for code, start, body, length in walk_tags(d, first_tag_offset(d), len(d)):
            if code == TAG_SPRITE and struct.unpack("<H", d[body:body + 2])[0] == patch["sprite"]:
                break
        else:
            raise PatchError(f"the game has no sprite {patch['sprite']}")
        new, seen = d[body:body + 4], 0
        for c, s, b, n in walk_tags(d, body + 4, body + length):
            if c == TAG_DOACTION:
                script, seen = patch_random(d[b:b + n], patch, seen)
                new += tag_header(c, len(script)) + script
            else:
                new += d[s:b + n]
        if seen != patch["count"]:
            raise PatchError(f"the game's code is different from the tested version ({seen} random numbers instead of "
                             f"{patch['count']}), or it is patched already")
        d = d[:start] + tag_header(TAG_SPRITE, len(new)) + new + d[body + length:]
    return d[:4] + struct.pack("<I", len(d)) + d[8:]


# ---------------------------------------------------------------- dump the SWF from the running game

class MBI(ctypes.Structure):
    _fields_ = [("BaseAddress", ctypes.c_void_p), ("AllocationBase", ctypes.c_void_p), ("AllocationProtect", ctypes.c_uint32),
                ("PartitionId", ctypes.c_uint16), ("RegionSize", ctypes.c_size_t), ("State", ctypes.c_uint32),
                ("Protect", ctypes.c_uint32), ("Type", ctypes.c_uint32)]


def scan_process(handle):
    k32 = ctypes.WinDLL("kernel32", use_last_error=True)
    k32.VirtualQueryEx.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.POINTER(MBI), ctypes.c_size_t]
    k32.ReadProcessMemory.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_size_t,
                                      ctypes.POINTER(ctypes.c_size_t)]
    best, addr, mbi = None, 0, MBI()
    while addr < 0xFFFF0000 and k32.VirtualQueryEx(handle, addr, ctypes.byref(mbi), ctypes.sizeof(mbi)):
        base, size = mbi.BaseAddress or 0, mbi.RegionSize
        if mbi.State == 0x1000 and not (mbi.Protect & 0x101):  # committed, not guard/no-access
            buf, n = ctypes.create_string_buffer(size), ctypes.c_size_t()
            if k32.ReadProcessMemory(handle, base, buf, size, ctypes.byref(n)):
                d = buf.raw[:n.value]
                i = d.find(b"FWS")
                while i != -1:
                    if i + 8 <= len(d):
                        length = struct.unpack("<I", d[i + 4:i + 8])[0]
                        if 1_000_000 < length <= len(d) - i and (best is None or length > len(best)) \
                                and tags_ok(d[i:i + length]):
                            best = d[i:i + length]
                    i = d.find(b"FWS", i + 1)
        addr = base + size
    return best


def dump_swf(game_dir, wait):
    """Copy the game folder to a temp folder, run the copy, read the decrypted SWF from its memory."""
    if not os.path.exists(os.path.join(game_dir, "Isaac.exe")):
        sys.exit(f"Isaac.exe not found in {game_dir} (use --game)")
    tmp = tempfile.mkdtemp(prefix="seeds_")
    try:
        for f in os.listdir(game_dir):
            if os.path.isfile(os.path.join(game_dir, f)):
                shutil.copy2(os.path.join(game_dir, f), tmp)
        print("Starting a temporary copy of the game for a few seconds (a game window will appear)...")
        # The copy is not affected by a "Run as administrator" compatibility flag on the original path, and the
        # handle returned to us as the creator keeps full access to read its memory.
        proc = subprocess.Popen([os.path.join(tmp, "Isaac.exe")], cwd=tmp)
        try:
            swf = None
            for _ in range(max(1, wait // 5)):
                time.sleep(5)
                if proc.poll() is not None:
                    sys.exit("The game closed before the SWF could be read.")
                swf = scan_process(int(proc._handle))
                if swf:
                    break
        finally:
            proc.kill()
            proc.wait()
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    if not swf:
        sys.exit("Could not find the game SWF in memory; try again with a longer --wait.")
    return swf


# ---------------------------------------------------------------- main

def find_game():
    for steam in STEAM_DIRS:
        lib_file = os.path.join(steam, "steamapps", "libraryfolders.vdf")
        libs = [steam]
        if os.path.exists(lib_file):
            for line in open(lib_file, encoding="utf-8", errors="ignore"):
                if '"path"' in line:
                    libs.append(line.split('"')[3].replace("\\\\", "\\"))
        for lib in libs:
            if os.path.exists(os.path.join(lib, GAME_SUBDIR, "Isaac.exe")):
                return os.path.join(lib, GAME_SUBDIR)
    return None


def get_projector(out_dir):
    path = os.path.join(out_dir, "flashplayer_32_sa.exe")
    if not os.path.exists(path):
        print("Downloading Adobe Flash Player 32 projector from", PROJECTOR_URL)
        data = urllib.request.urlopen(PROJECTOR_URL, timeout=120).read()
        if hashlib.sha256(data).hexdigest() != PROJECTOR_SHA256:
            sys.exit("Downloaded projector has an unexpected checksum; not saved.")
        open(path, "wb").write(data)
    return path


# ---------------------------------------------------------------- Steam launch option

LAUNCHER = "Seeds.exe"


def write_game_dir(out_dir, game_dir):
    """game.txt: the game folder, where the launcher finds FlashAchievements.exe to send Steam achievements."""
    if game_dir and os.path.exists(os.path.join(game_dir, "FlashAchievements.exe")):
        with open(os.path.join(out_dir, "game.txt"), "w", encoding="utf-8") as f:
            f.write(os.path.abspath(game_dir) + "\n")


def copy_to_clipboard(text):
    try:
        subprocess.run(["clip"], input=text.encode("utf-16-le"), check=True)
        return True
    except (OSError, subprocess.CalledProcessError):
        return False


def show_steam_launch_option(out_dir):
    """Print the Steam launch option that makes Play start Seeds, and copy it to the clipboard."""
    option = f'"{os.path.join(os.path.abspath(out_dir), LAUNCHER)}" %command%'
    copied = os.name == "nt" and copy_to_clipboard(option)
    print("\nTo start Seeds with Steam's Play button, paste this into Steam" + (" (it is on your clipboard):" if copied else ":"))
    print("\n  " + option + "\n")
    print("Steam > Library > right-click The Binding of Isaac > Properties > General > Launch Options.\n"
          "Clear the Launch Options again to play the normal game.")



def main():
    # the exe writes next to itself (double-click), the script into the current folder
    base = os.path.dirname(sys.executable) if FROZEN else os.getcwd()
    ap = argparse.ArgumentParser(description="Build Seeds for The Binding of Isaac (Flash) from your own copy of the game.")
    ap.add_argument("--game", help="game folder containing Isaac.exe (default: Steam install)")
    ap.add_argument("--swf", help="patch this already extracted game SWF instead of reading it from the game")
    ap.add_argument("--out", default=os.path.join(base, "Seeds"), help="output folder")
    ap.add_argument("--payload", default=PAYLOAD, help=argparse.SUPPRESS)
    ap.add_argument("--name", default="isaac_seeds.swf", help=argparse.SUPPRESS)
    ap.add_argument("--get-projector", action="store_true", default=FROZEN,
                    help="download Adobe's Flash Player 32 projector (default for the exe)")
    ap.add_argument("--no-projector", dest="get_projector", action="store_false", help="don't download the projector")
    ap.add_argument("--wait", type=int, default=30, help="seconds to wait for the game to load (default 30)")
    a = ap.parse_args()

    payload = json.load(open(a.payload, encoding="utf-8"))
    print(f"Seeds {payload['version']}")
    if a.swf:
        swf = decompress(open(a.swf, "rb").read())
    else:
        if os.name != "nt":
            sys.exit("Reading the game requires Windows; use --swf with an extracted SWF instead.")
        game = a.game or find_game()
        if not game:
            sys.exit("Could not find The Binding of Isaac (Flash) in Steam; use --game \"<folder with Isaac.exe>\".")
        swf = dump_swf(game, a.wait)
    exports = exported_names(swf)
    if any(b["name"] in exports for b in payload["bitmaps"]):
        sys.exit("This SWF already contains Seeds; patch the original game or another mod's SWF instead.")
    digest = hashlib.sha256(swf).hexdigest()
    others = [n for a, n in (("eid_atlas", "EID Flash"), ("shud_atlas", "Stats HUD"), ("dcon_atlas", "Debug Console"), ("rhist_mark", "Run History"))
              if a in exports]
    if others:
        print("This SWF has " + ", ".join(others) + ": the result will have them together with Seeds.")
    elif digest not in payload["game_sha256"]:
        print("Warning: this game version differs from the tested one (" + digest[:12] + "); Seeds may not work.")

    os.makedirs(a.out, exist_ok=True)
    out = os.path.join(a.out, a.name)
    open(out, "wb").write(apply_payload(swf, payload))
    print("Wrote", out)

    projector = get_projector(a.out) if a.get_projector else os.path.join(a.out, "flashplayer_32_sa.exe")
    launcher = os.path.join(a.out, LAUNCHER)  # starts the projector with isaac_seeds.swf, ignores arguments
    open(launcher, "wb").write(base64.b64decode(payload["launcher"]))
    write_game_dir(a.out, a.game or (None if a.swf else game) or (find_game() if os.name == "nt" else None))
    print("Start the game with", launcher if os.path.exists(projector) else launcher + " (after adding flashplayer_32_sa.exe)")
    show_steam_launch_option(a.out)
    print("\nNote: the modded game uses the same save as the Steam version (don't run both at once). Steam\n"
          "achievements you unlock are sent to Steam by the launcher while you play (Steam must be running).\n"
          "Press F4 in the main menu to type a seed, and F4 during a run to copy the seed of the run.")


def run():
    """Entry point; when started by double-click (exe), keep the console window open to show the result."""
    code = 0
    try:
        main()
    except SystemExit as e:
        if e.code not in (None, 0):
            print(e.code if isinstance(e.code, str) else f"Exited with code {e.code}")
            code = 1
    except Exception as e:  # show unexpected errors instead of a vanishing window
        print("Error:", e)
        code = 1
    if FROZEN:
        try:
            input("\nPress Enter to close this window...")
        except EOFError:
            pass
    sys.exit(code)


if __name__ == "__main__":
    run()
