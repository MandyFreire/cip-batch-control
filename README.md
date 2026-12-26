# CIP batch control

ISA-88 batch control of a clean-in-place (CIP) skid in Structured Text for CODESYS,
with a simulated process to run it against.

**Status: work in progress.** The reusable phase state engine, the pre-rinse phase
and the simulator are written. The code passes its tests in the interpreter in
`tools/`. It has not been built in CODESYS yet.

## What is here

| Folder | Content |
|---|---|
| `docs/specification.md` | equipment, recipe, interlocks, states and design decisions |
| `src/control` | phase state engine, pre-rinse phase, valve and pump modules |
| `src/simulation` | tank, pump, vessel and return line, with fault injection |
| `src/tests` | acceptance tests, written in Structured Text |
| `tools` | runs the tests on any computer with Python |

## Run the tests

Python 3.10 or later, no packages to install:

```
python tools/run_tests.py
```

The 16 scenarios cover the normal run, hold and restart, stop, abort, command
priority, illegal commands, a stuck button and nine faults or bad settings.

`tools/st_interpreter.py` understands only the part of the language used here. It is
a fast check, not a replacement for the CODESYS compiler.

## Next

- Build and run the same tests in CODESYS
- Caustic wash, intermediate rinse, acid wash and final rinse
- Recipe sequence in SFC, PackML states at skid level, alarms and operator screen
