# CIP batch control

ISA-88 batch control of a clean-in-place (CIP) skid in Structured Text for CODESYS,
with a simulated process to run it against.

**Status: work in progress.** The full CIP runs against the simulated skid: five
phases, recipe in SFC, interlocks, PackML skid states and alarms. It passes all 162
checks in the interpreter in `tools/`. The first version, with the pre-rinse only, was
also built and tested with the CODESYS 3.5 SP15 compiler (3.5.15.50) inside Altus
MasterTool IEC XE 3.34. The full version has not been built there yet. Nothing has run
in the standard CODESYS Development System or on a real PLC.

## What is here

| Folder | Content |
|---|---|
| `docs/specification.md` | equipment, recipe, interlocks, states and design decisions |
| `src/control` | recipe, phases, state engine, interlocks, valve and pump modules, alarms |
| `src/simulation` | tank, pump, vessel and return line, with fault injection |
| `src/tests` | acceptance tests, written in Structured Text |
| `tools` | runs the tests on any computer with Python, and imports the code into CODESYS |

## Run the tests

Python 3.10 or later, no packages to install:

```
python tools/run_tests.py
```

30 scenarios cover full runs, hold and restart, stop, abort, command priority, illegal
commands, equipment and supply faults, bad settings and every interlock.

`tools/st_interpreter.py` understands only the part of the language used here. It is
a fast check, not a replacement for the CODESYS compiler.

### In CODESYS

`tools/codesys_import.py` creates the project from `src/`, builds it and, with
`--test`, runs `PRG_Tests` in simulation mode. The command line is at the top of the
file. MasterTool needs a project made with its own wizard, given with `--base`.

The recipe chart is kept as text in `src/control/FB_RecipeCip.st`.
`tools/sfc_to_plcopen.py` turns it into a graphic chart during the import.

## Next

- Build and test the full version in CODESYS
- Operator screen
