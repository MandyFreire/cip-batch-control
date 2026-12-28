# Test report

The tests run the real control code against the simulated skid. Each one gives an
operator command or causes a fault, then checks what the skid does. They are written in
Structured Text (`src/tests`), so the same tests run in CODESYS and in Python.

## Results

| Environment | Checks | Result |
|---|---|---|
| CODESYS 3.5 SP22 Patch 6 (3.5.22.60, 64 bit), simulation mode | 168 | 168 passed. The 169th check is newer and has not run there yet |
| Python interpreter in `tools/` | 169 | 169 passed |
| Altus MasterTool IEC XE 3.34 (CODESYS 3.5.15.50 compiler), simulation mode, version without the screen | 162 | 162 passed |

Not tested: a real PLC, real instruments, and the screen in a web browser.

## Scenarios

| Area | What is checked |
|---|---|
| Full CIP | five phases in order, wash times reached, final rinse below 0.02 mS/cm, everything off at the end |
| Hold and restart | pump and valves go to the safe state, volume and wash time are frozen, the same step resumes |
| Stop and abort | stop drains the vessel and the chemical, abort switches everything off at once |
| Commands | abort beats stop and hold, commands that are not allowed are ignored, a stuck Start button does not start a second batch, an abort between two phases is not lost |
| After an abort | the next batch empties the tank before it rinses |
| Equipment faults | valve jammed open or closed, valve losing air, pump trip, blocked line |
| Supply faults | no water, no steam, no caustic, steam lost in the middle of the wash |
| Wrong settings | fill level above the tank limit, fill time too short, a final limit that cannot be reached |
| Interlocks | each interlock of the specification, with requests written straight to the equipment block |
| Alarms and screen texts | active, acknowledged and cleared alarms, texts for state, phase, step and fault |

Two conditions are watched during the whole CIP run set: caustic and acid are never in
the tank together, and the two return valves are never open together.

## Do the tests catch bugs?

`tools/mutation_check.py` puts one bug at a time in a copy of the code and expects a
test to fail. The list has 27 bugs. It removes every interlock and breaks fault
detection, the state engine, the recipe and the alarms.

**27 of 27 are caught.** The first run caught one fewer: nothing noticed when the
return valve ignored a drain valve that was still closing. A check was added for it.

## Defects found while building

| Found by | Defect | Correction |
|---|---|---|
| test | a stuck fill valve left the phase in HOLDING for ever | HOLDING, STOPPING and ABORTING have a time limit |
| test | a phase completed before its valves were confirmed closed | a last step waits for the closed switches |
| test | the chemical lockout ended when the level was low, without draining | it now needs the tank drain to open |
| review | two opposite valves requested in the same scan would both open | the second request is refused |
| CODESYS build | the recipe chart was imported without its transition conditions | the converter was corrected |

## Run them

```
python tools/run_tests.py          # about 20 s
python tools/mutation_check.py     # about 2 minutes
```

In CODESYS, `tools/codesys_import.py --test` builds the project and runs `PRG_Tests`.
