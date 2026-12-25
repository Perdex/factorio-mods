"""Sums up an engine test's checks and fails the run if anything is off.

The test mod appends one line per check to a script-output file
("PASS\t<name>" or "FAIL\t<name>") and "DONE" once its last scheduled tick
has run. Compared with the checks recorded in --expected (one name a line):

- any FAIL fails the run;
- no DONE fails it: the scenario stopped early (an error, too few ticks);
- a recorded check that didn't run at all fails it, as missing: one inside an
  `if found then` that no longer finds anything, or a tick block that is
  never reached.

A run with none of these records its checks in --expected, so new checks are
picked up by themselves (the file shows up in `git diff`). After renaming or
removing a check on purpose, pass --accept to record the run as it is.

Usage: python3 checks.py --results results.txt --expected checks.txt [--accept]
"""
import argparse
import sys

parser = argparse.ArgumentParser()
parser.add_argument("--results", required=True)
parser.add_argument("--expected", required=True)
parser.add_argument("--accept", action="store_true")
options = parser.parse_args()

passed, failed, done = set(), set(), False
try:
    with open(options.results, encoding="utf-8") as f:
        for line in f:
            line = line.rstrip("\n")
            if line == "DONE":
                done = True
            elif "\t" in line:
                status, name = line.split("\t", 1)
                (passed if status == "PASS" else failed).add(name)
except FileNotFoundError:
    pass

try:
    with open(options.expected, encoding="utf-8") as f:
        expected = {line.rstrip("\n") for line in f if line.strip()}
except FileNotFoundError:
    expected = set()

ran = passed | failed
missing = sorted(expected - ran)
new = sorted(ran - expected)

for name in missing:
    print(f"MISSING {name}")
if not done:
    print("NOT FINISHED: the test's last tick never ran")
print(f"{len(ran)} checks: {len(passed - failed)} passed, {len(failed)} failed, "
      f"{len(missing)} missing, {len(new)} new")

ok = not failed and done and not missing
if (ok or options.accept) and ran and ran != expected:
    with open(options.expected, "w", encoding="utf-8") as f:
        f.write("".join(name + "\n" for name in sorted(ran)))
    print(f"recorded {len(ran)} checks in {options.expected}")
if missing and not options.accept:
    print("(removed or renamed on purpose? run again with --accept)")
sys.exit(0 if ok or (options.accept and not failed and done) else 1)
