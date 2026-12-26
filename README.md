# CIP batch control

ISA-88 batch control of a clean-in-place (CIP) skid in Structured Text for CODESYS,
with a simulated process to run it against.

**Status: work in progress.** The reusable phase state engine, the pre-rinse phase
and the simulator are written. The code builds with the CODESYS 3.5 SP15 compiler
(3.5.15.50) inside Altus MasterTool IEC XE 3.34, with 0 errors and 0 warnings. All
85 checks pass there in simulation mode, and in the interpreter in `tools/`. It has
not been run in the standard CODESYS Development System or on a real PLC.

## What is here

| Folder | Content |
|---|---|
| `docs/specification.md` | equipment, recipe, interlocks, states and design decisions |
| `src/control` | phase state engine, pre-rinse phase, valve and pump modules |
| `src/simulation` | tank, pump, vessel and return line, with fault injection |
| `src/tests` | acceptance tests, written in Structured Text |
| `tools` | runs the tests on any computer with Python, and imports the code into CODESYS |

## Run the tests

Python 3.10 or later, no packages to install:

```
python tools/run_tests.py
```

The 16 scenarios cover the normal run, hold and restart, stop, abort, command
priority, illegal commands, a stuck button and nine faults or bad settings.

`tools/st_interpreter.py` understands only the part of the language used here. It is
a fast check, not a replacement for the CODESYS compiler.

### In CODESYS

`tools/codesys_import.py` creates the project from `src/`, builds it and, with
`--test`, runs `PRG_Tests` in simulation mode. The command line is at the top of the
file. MasterTool needs a project made with its own wizard, given with `--base`.

## Next

- Caustic wash, intermediate rinse, acid wash and final rinse
- Recipe sequence in SFC, PackML states at skid level, alarms and operator screen
