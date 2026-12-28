"""Run PRG_Tests outside CODESYS. Exit code 0 only if every check passes."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from st_interpreter import Library, StError  # noqa: E402


def main():
    try:
        lib = Library(Path(__file__).parent.parent / "src")
    except StError as e:
        print("BUILD ERROR", e)
        return 2
    total = lib.new("PRG_Tests")
    parts = [lib.new("PRG_TestsRinse"), lib.new("PRG_TestsCip"),
             lib.new("PRG_TestsScreen")]
    seen = {}
    for p in parts:
        p.iScansPerCycle = 1  # so that no result is missed
    scans = 0
    while not total.xDone and scans < 1_000_000:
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
