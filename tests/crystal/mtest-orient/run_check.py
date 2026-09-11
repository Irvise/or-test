#!/usr/bin/env python3
"""Runner wrapper for the mtest-orient law-side orientation check."""
import subprocess
import sys

r = subprocess.run(["/usr/bin/python3", "mtest_orient.py"],
                   capture_output=True, text=True)
lines = [l for l in r.stdout.splitlines()
         if l.startswith(("MTest confined", "total accum",
                          "MTEST ORIENTATION"))]
print("\n".join(lines))
sys.exit(r.returncode)