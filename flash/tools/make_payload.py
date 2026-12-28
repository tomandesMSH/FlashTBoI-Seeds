"""Build the patcher payload (flash/patcher/seeds_payload.json) from this repository.

The payload holds only the mod's own content, never game code:
  - doaction: a complete DoAction tag with the compiled code (as2/seeds_*.as and the table from data/sites.json)
  - patches:  which of the game's random numbers become calls of the mod (data/sites.json), as indices only
  - bitmaps:  one transparent pixel exported as seeds_mark, which marks an SWF that has the mod (the patcher and
              the TBoI Flash Mods installer look for it)
  - launcher: "Seeds.exe", compiled from flash/launcher/*.cs
The patcher puts them into frame 1 of the user's own game SWF (see patcher/seeds_patcher.py).

Same method as EID Flash: our AS2 is compiled on its own. A minimal one-frame SWF with an empty DoAction is
generated, FFDec replaces that script with ours, and the resulting DoAction tag is taken out again.
Needs FFDec (see build.py).

Usage: python make_payload.py [--debug] [--work DIR] [--out FILE]
"""
import argparse
import base64
import json
import os
import re
import struct
import subprocess
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
FLASH = os.path.normpath(os.path.join(HERE, ".."))
sys.dont_write_bytecode = True  # keep __pycache__ out of flash/patcher (it is distributed as-is)
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(FLASH, "patcher"))
import seeds_patcher as patcher  # noqa: E402

# SHA-256 of the decrypted game SWF this release was tested with (Steam, Wrath of the Lamb / Eternal Edition v1.666)
TESTED_GAME_SHA256 = ["ef03b6ce5ae72a8b8ed3859f29ce4efa24e3abf21357ad658b7de3a66b6dc725"]


# DefineBitsLossless2 body without the leading character id: format 5 (32-bit), 1x1, transparent
MARK = struct.pack("<BHH", 5, 1, 1) + zlib.compress(bytes(4), 9)


def default_work():
    return os.environ.get("SEEDS_WORK") or os.environ.get("EID_FLASH_WORK") or os.path.expanduser("~/flash-isaac-decomp")


def minimal_swf():
    """SWF 8, 800x600, one frame: FileAttributes, SetBackgroundColor, empty DoAction, ShowFrame, End."""
    nbits = 15
    bits = f"{nbits:05b}" + "".join(f"{v:0{nbits}b}" for v in (0, 16000, 0, 12000))
    bits += "0" * (-len(bits) % 8)
    rect = int(bits, 2).to_bytes(len(bits) // 8, "big")
    tags = (patcher.tag_header(69, 4) + struct.pack("<I", 0)
            + patcher.tag_header(9, 3) + b"\0\0\0"
            + patcher.tag_header(12, 1) + b"\0"
            + patcher.tag_header(1, 0)
            + patcher.tag_header(0, 0))
    body = rect + struct.pack("<HH", 30 << 8, 1) + tags
    return b"FWS" + bytes([8]) + struct.pack("<I", 8 + len(body)) + body


def compile_as2(script_path, work, tmp_dir):
    import build
    src, out = os.path.join(tmp_dir, "empty.swf"), os.path.join(tmp_dir, "compiled.swf")
    open(src, "wb").write(minimal_swf())
    if os.path.exists(out):
        os.remove(out)
    r = subprocess.run(build.find_tools(work) + ["-replace", src, out, "\\frame_1\\DoAction", script_path],
                       capture_output=True, text=True)
    log = r.stdout + r.stderr
    if r.returncode != 0 or not os.path.exists(out) or re.search(r"\berror\b", log, re.I):
        sys.exit("AS2 compile failed:\n" + log[-3000:])
    d = patcher.decompress(open(out, "rb").read())
    for code, start, body, length in patcher.walk_tags(d, patcher.first_tag_offset(d), len(d)):
        if code == 12:
            return d[start:body + length]
    sys.exit("compiled SWF has no DoAction")


def read_as2(name):
    return open(os.path.join(FLASH, "as2", f"seeds_{name}.as"), encoding="utf-8").read()


def load_sites():
    return json.load(open(os.path.join(FLASH, "data", "sites.json"), encoding="utf-8"))


def sites_as2(sites):
    """data/sites.json as tables for seeds_rng.as: site number -> kind, argument, ..."""
    rows = sites["sites"]
    kinds = {k: i + 1 for i, k in enumerate(dict.fromkeys(s["kind"] for s in rows))}
    out = ["_global.sdKinds = {" + ", ".join(f"{k}:{i}" for k, i in kinds.items()) + "};",
           "_global.sdSites = {" + ", ".join(f"{s['name']}:{s['site']}" for s in rows if "name" in s) + "};",
           "_global.sdKind = [];", "_global.sdArg = [];", "_global.sdAs = [];", "_global.sdAllN = [];"]
    for kind, number in kinds.items():
        numbers = ",".join(str(s["site"]) for s in rows if s["kind"] == kind)
        out.append(f"_global.sdList = [{numbers}];\nfor(var sdI in sdList)\n{{\n   sdKind[sdList[sdI]] = {number};\n}}")
    for key, table in (("arg", "sdArg"), ("same_as", "sdAs"), ("all_n", "sdAllN")):
        out += [f"{table}[{s['site']}] = {s[key]};" for s in rows if key in s]
    return "\n".join(out) + "\n"


def version():
    return open(os.path.join(FLASH, "VERSION"), encoding="utf-8").read().strip()


def compile_launcher(tmp):
    """Compile flash/launcher/*.cs ("Seeds.exe") with the .NET Framework compiler in Windows."""
    windir = os.environ.get("WINDIR", r"C:\Windows")
    csc = next((p for p in (os.path.join(windir, "Microsoft.NET", fw, "v4.0.30319", "csc.exe")
                            for fw in ("Framework64", "Framework")) if os.path.exists(p)), None)
    if not csc:
        sys.exit("csc.exe (.NET Framework 4) not found; it is needed to build the launcher")
    out = os.path.join(tmp, "Seeds.exe")
    r = subprocess.run([csc, "-nologo", "-target:winexe", "-optimize", "-out:" + out,
                        os.path.join(FLASH, "launcher", "SeedsLauncher.cs")], capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit("launcher compile failed:\n" + r.stdout + r.stderr)
    return open(out, "rb").read()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--debug", action="store_true", help="include the scripted test (as2/seeds_debug.as)")
    ap.add_argument("--work", default=default_work())
    ap.add_argument("--out", default=os.path.join(FLASH, "patcher", "seeds_payload.json"))
    a = ap.parse_args()
    make(a.work, a.out, a.debug)


def make(work, out, debug=False):
    tmp = os.path.join(work, "build", "seeds", "payload")
    os.makedirs(tmp, exist_ok=True)
    sites = load_sites()
    parts = [read_as2("host"), f'_root.sdVersion = "{version()}";\n', sites_as2(sites)]
    parts += [read_as2(name) for name in ("rng", "plan", "ui")]
    if debug:
        parts.append(read_as2("debug"))
    script = os.path.join(tmp, "seeds_script.as")
    with open(script, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(parts))
    payload = {
        "version": version() + ("-debug" if debug else ""),
        "game_sha256": TESTED_GAME_SHA256,
        "doaction": base64.b64encode(compile_as2(script, work, tmp)).decode(),
        "bitmaps": [{"name": "seeds_mark", "lossless2": base64.b64encode(MARK).decode()}],
        "patches": [{"type": "random", "sprite": sites["sprite"], "count": sites["count"], "function": "tfmRandom",
                     "math_function": "tfmMathRandom", "calls": [[s["site"], s["site"]] for s in sites["sites"]]}],
        # "Seeds.exe": starts the projector with the modded game; usable as a Steam launch option
        "launcher": base64.b64encode(compile_launcher(tmp)).decode(),
    }
    with open(out, "w", encoding="utf-8", newline="\n") as f:
        json.dump(payload, f, indent=1)
        f.write("\n")
    print(f"payload {out}: {os.path.getsize(out)} bytes")
    return out


if __name__ == "__main__":
    main()
