"""Print the logs of the scripted test. Usage: python show.py [part ...]"""
import sys

sys.dont_write_bytecode = True
import compare  # noqa: E402

for part in sys.argv[1:] or "01234":
    path = compare.newest(f"tfm_sdtest{part}")
    print("==", path)
    print(compare.read_sol(path)["log"] if path else "no log")
