"""Checks the tests themselves: puts one bug at a time in a copy of the code and
expects the tests to fail. Exit code 0 only if every bug is caught.
"""
import os
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CORE, RINSE, WASH = "FB_PhaseCore", "FB_PhaseRinse", "FB_PhaseWash"
EQUIP, SKID = "FB_Equipment", "FB_CipControl"

# what the bug does, file in src/control, original text, changed text
BUGS = [
    ("I1 pump runs with an empty tank", EQUIP, "stIn.rLT100_L > GVL_Const.rTankLowLow_L", "TRUE"),
    ("I2 pump ignores the supply valve", EQUIP, "AND stIn.xXV110_Open AND", "AND"),
    ("I3 fill ignores the high level", EQUIP,
     "xPermit := stIn.rLT100_L < GVL_Const.rTankHighHigh_L AND", "xPermit :="),
    ("I4 drain ignores the return valve", EQUIP, "xPermit := stIn.xXV121_Closed", "xPermit := TRUE"),
    ("I4 return ignores the drain valve", EQUIP, "stIn.xXV120_Closed AND NOT fbXV120.xOut", "NOT fbXV120.xOut"),
    ("I4 both return valves in the same scan", EQUIP, " AND NOT fbXV120.xOut", ""),
    ("I5 caustic on top of acid", EQUIP, "NOT xAcidInTank AND", ""),
    ("I5 acid on top of caustic", EQUIP, "NOT xCausticInTank AND ", ""),
    ("I5 both chemicals in the same scan", EQUIP, " AND NOT fbXV102.xOut", ""),
    ("I5 lockout ends without draining", EQUIP, " AND stIn.xXV105_Open THEN", " THEN"),
    ("I6 steam without flow", EQUIP, " AND stIn.xP100_Running", ""),
    ("I7 tank drain opens while filling", EQUIP, "stIn.xXV101_Closed AND NOT fbXV101.xOut", "TRUE"),
    ("abort loses to stop", CORE, "IF fbAbort.Q AND", "IF fbAbort.Q AND NOT fbStop.Q AND"),
    ("restart with an active fault", CORE, "IF fbRestart.Q AND NOT xFault", "IF fbRestart.Q"),
    ("stuck start button starts again", CORE, "IF fbStart.Q AND NOT xFault", "IF xStart AND NOT xFault"),
    ("valve fault not detected", "FB_Valve", "    xFault := TRUE;", "    xFault := FALSE;"),
    ("pump fault not detected", "FB_Pump", "    xFault := TRUE;", "    xFault := FALSE;"),
    ("low flow not detected", RINSE, "eFault := E_FaultCode.LOW_FLOW;", ";"),
    ("rinse ends without clean water", RINSE, "rCondOk_s >= stParams.rCondHold_s", "TRUE"),
    ("tank not emptied before a rinse", RINSE,
     "stRequest.xEmptyTank := TRUE;\n                IF stStatus.rLevel_L < GVL_Const.rTankEmpty_L THEN", "IF TRUE THEN"),
    ("vessel not drained on stop", RINSE, "stRequest.xDrain := rState_s < stParams.rDrainTime_s;", ";"),
    ("cold time counts as wash time", WASH,
     "IF xInRange THEN\n                        rWashed_s", "IF TRUE THEN\n                        rWashed_s"),
    ("chemical stays in the tank on stop", WASH,
     "stRequest.xEmptyTank := stStatus.rLevel_L > GVL_Const.rTankEmpty_L;", ";"),
    ("heating never times out", WASH, "eFault := E_FaultCode.HEAT_TIMEOUT;", ";"),
    ("abort between two phases is lost", SKID, "xAbortKept := xAbortKept OR (xBetween AND fbAbort.Q)", "xAbortKept := FALSE"),
    ("recipe skips a phase", SKID, "iPhaseDone := iPhase;", "iPhaseDone := iPhase + 1;"),
    ("alarm cannot be acknowledged", "FB_Alarm", "ELSIF fbAck.Q THEN", "ELSIF FALSE THEN"),
]


def try_bug(bug):
    name, unit, old, new = bug
    with tempfile.TemporaryDirectory() as folder:
        for part in ("src", "tools"):
            shutil.copytree(ROOT / part, Path(folder) / part)
        path = Path(folder) / "src" / "control" / (unit + ".st")
        text = path.read_text(encoding="utf-8")
        if old not in text:
            return name, False, "text to change not found in " + unit
        path.write_text(text.replace(old, new), encoding="utf-8")
        run = subprocess.run([sys.executable, str(Path(folder) / "tools" / "run_tests.py"), "--fast"],
                             capture_output=True, text=True)
        last = (run.stdout.strip().splitlines() or [run.stderr.strip()])[-1]
        return name, run.returncode == 1 and last.startswith("First failure"), last


def main():
    caught = 0
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        for name, ok, detail in pool.map(try_bug, BUGS):
            caught += ok
            print("CAUGHT" if ok else "MISSED", name, "->", detail)
    print(f"\n{caught} of {len(BUGS)} bugs caught")
    return 0 if caught == len(BUGS) else 1


if __name__ == "__main__":
    sys.exit(main())
