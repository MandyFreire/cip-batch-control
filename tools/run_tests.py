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
    prg = lib.new("PRG_Tests")
    check = prg.fbCheck
    prg.iScansPerCycle = 1
    scans = passed = failed = 0
    while not prg.xDone and scans < 500_000:
        prg()
        scans += 1
        if check.iPassed + check.iFailed > passed + failed:
            ok = check.iFailed == failed
            passed, failed = check.iPassed, check.iFailed
            print("PASS" if ok else "FAIL", check.sName)
    print(f"\n{passed} passed, {failed} failed, {scans / 600:.0f} simulated minutes")
    return 0 if prg.xDone and failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
