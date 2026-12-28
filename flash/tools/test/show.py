"""Print the logs of the scripted test. Usage: python show.py [text in the file name, e.g. 120]"""
import os
import sys

sys.dont_write_bytecode = True
import compare  # noqa: E402

for path in compare.logs():
    if len(sys.argv) < 2 or sys.argv[1] in os.path.basename(path):
        print("==", os.path.basename(path))
        print(compare.read_sol(path)["log"])
