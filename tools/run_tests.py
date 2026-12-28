"""Run PRG_Tests outside CODESYS. Exit code 0 only if every check passes.

With --fast it runs the short interlock scenarios first and stops at the first failure.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from st_interpreter import Library, StError  # noqa: E402


INTERLOCK_SCENARIO = 11  # first of the short ones in PRG_TestsCip


def main():
    fast = "--fast" in sys.argv
    if fast:
        code = run(fast, INTERLOCK_SCENARIO)
        if code:
            return code
    return run(fast, 1)


def run(fast, first_scenario):
    try:
        lib = Library(Path(__file__).parent.parent / "src")
    except StError as e:
        print("BUILD ERROR", e)
        return 2
    lib.new("PRG_TestsCip").iScenario = first_scenario
    if first_scenario > 1:
        lib.new("PRG_TestsRinse").xDone = True  # only the scenarios asked for
    total = lib.new("PRG_Tests")
    parts = [lib.new("PRG_TestsRinse"), lib.new("PRG_TestsCip"),
             lib.new("PRG_TestsScreen")]
    seen = {}
    for p in parts:
        p.iScansPerCycle = 1  # so that no result is missed
    scans = 0
    while not total.xDone and scans < 1_000_000 and not (fast and total.iFailed):
        total()
        scans += 1
        for p in parts:
            c = p.fbCheck
            before = seen.get(p, (0, 0))
            if (c.iPassed, c.iFailed) != before:
                print("PASS" if c.iFailed == before[1] else "FAIL", c.sName)
                seen[p] = (c.iPassed, c.iFailed)
    print(f"\n{total.iPassed} passed, {total.iFailed} failed")
    if total.iFailed:
        print("First failure:", total.sFirstFailed)
    return 0 if total.xDone and total.iFailed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
