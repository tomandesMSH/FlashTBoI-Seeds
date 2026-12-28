"""Compare the runs of the scripted test (as2/seeds_debug.as): the same seed and character must give the same floors, items,
bosses, enemies and drops whatever the order of the rooms was; another seed or character must not.

Usage: python compare.py [LOG.txt]     reads tfm_sdtest*.sol of the Flash Player, or a saved log
"""
import glob
import os
import struct
import sys


def read_sol(path):
    """The data of a SharedObject file (AMF0) as a dict."""
    d = open(path, "rb").read()
    assert d[6:10] == b"TCSO", "not a SharedObject"
    p = 16

    def text(size="H"):
        nonlocal p
        n = struct.unpack_from(">" + size, d, p)[0]
        p += struct.calcsize(size) + n
        return d[p - n:p].decode("utf-8")

    def obj():
        nonlocal p
        out = {}
        while True:
            k = text()
            if k == "" and d[p] == 9:
                p += 1
                return out
            out[k] = value()

    def value():
        nonlocal p
        t = d[p]
        p += 1
        if t == 0:
            p += 8
            return struct.unpack_from(">d", d, p - 8)[0]
        if t == 1:
            p += 1
            return d[p - 1] != 0
        if t == 2:
            return text()
        if t == 12:
            return text("I")
        if t == 3:
            return obj()
        if t == 8:
            p += 4
            o = obj()
            return [o[k] for k in sorted((k for k in o if k.isdigit()), key=int)]
        if t in (5, 6):
            return None
        raise ValueError(f"AMF0 type {t}")

    text()
    p += 4
    out = {}
    while p < len(d):
        k = text()
        out[k] = value()
        p += 1
    return out


def logs():
    return sorted(glob.glob(os.path.join(os.environ["APPDATA"], "Macromedia", "Flash Player", "#SharedObjects", "*", "localhost", "tfm_sdtest*.sol")))


def parse(log):
    runs = []
    for line in log.split("\n"):
        key, _, rest = line.partition(" ")
        if key == "RUN":
            # ranges of floors played by different players belong to one run
            same = [r for r in runs if r["head"].split(" t=")[0] == rest.split(" t=")[0]]
            if same:
                runs.remove(same[0])
            runs.append(same[0] if same else {"head": rest, "facts": {}})
        elif key in ("PLAN", "PILLS"):
            runs[-1]["facts"][key] = rest
        elif key == "FLOOR":
            floor, _, rest = rest.partition(" ")
            runs[-1]["facts"][f"floor {floor}"] = rest
        elif key in ("ROOM", "AFTER"):
            floor, room, rest = (rest + " ").split(" ", 2)
            runs[-1]["facts"][f"{key.lower()} {floor}/{room}"] = rest.strip()
    return runs


def main():
    if len(sys.argv) > 1:
        log = open(sys.argv[1], encoding="utf-8").read()
    else:
        log = "\n".join(read_sol(path)["log"] for path in logs())
    for line in log.split("\n"):
        if line.startswith(("DONE", "STUCK")):
            print(line)
    runs = parse(log)
    groups, bad = {}, 0
    for r in runs:
        code, who = r["head"].split(" ")[2], r["head"].split(" character ")[1].split(" ")[0]
        groups.setdefault((code, who), []).append(r)
    for (code, who), same in groups.items():
        first = same[0]
        print(f"seed {code}, character {who}: {len(same)} runs, {len(first['facts'])} facts")
        for r in same[1:]:
            keys = sorted(set(first["facts"]) & set(r["facts"]))
            alone = len(set(first["facts"]) ^ set(r["facts"]))
            diff = [k for k in keys if first["facts"].get(k) != r["facts"].get(k)]
            bad += len(diff)
            print(f"  order {r['head'].split(' ')[1]}: {len(keys) - len(diff)} of {len(keys)} the same" + (f", {alone} not reached in both" if alone else ""))
            for k in diff:
                print("   ", k, "\n      ", first["facts"].get(k), "\n      ", r["facts"].get(k))
    firsts = [g[0] for g in groups.values()]
    for a in firsts[1:]:
        equal = sum(a["facts"].get(k) == v for k, v in firsts[0]["facts"].items())
        print(f"another seed or character ({a['head'].split(' t=')[0]}): {equal} of {len(firsts[0]['facts'])} facts are equal by chance")
    done = log.count("DONE") == log.count("RUN ") > 0
    print("OK" if done and not bad else f"FAILED: {bad} differences" + ("" if done else ", the test didn't finish"))
    sys.exit(0 if done and not bad else 1)


if __name__ == "__main__":
    main()
