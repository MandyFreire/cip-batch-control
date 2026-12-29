# CIP batch control

**Primeira vez por aqui?** Comece pelo [COMECE_AQUI.md](COMECE_AQUI.md). Em 5 minutos, só com Python, você roda as 169 verificações no seu computador. *(First time here? This step-by-step guide is in Portuguese.)*

ISA-88 batch control of a clean-in-place (CIP) skid, written in Structured Text and SFC
for CODESYS. A simulated process stands in for the plant, so everything here can be run
on a normal computer.

![Operator screen during the caustic wash](docs/images/operator-screen-wash.jpg)

## What it does

A CIP skid washes a process vessel without taking it apart. This one runs five phases:
pre-rinse, caustic wash, intermediate rinse, acid wash and final rinse.

- **The wash time counts only while temperature, concentration and flow are in range.**
  If the steam fails, the clock stops.
- **A fault holds the batch; it does not lose it.** The operator repairs, resets and
  restarts from the same step.
- **Caustic and acid cannot meet.** One stays locked out until the tank has been drained.
- **The final rinse ends on conductivity,** not on a timer.

## How it is built

| Layer | Standard or idea | Code |
|---|---|---|
| Recipe | SFC, one step per phase | `FB_RecipeCip` |
| Phases | ISA-88 states: running, holding, held, restarting, stopping, aborting | `FB_PhaseRinse`, `FB_PhaseWash`, `FB_PhaseCore` |
| Skid state | PackML names and numbers | `FB_CipControl` |
| Interlocks and equipment | act whatever the phase asks for | `FB_Equipment`, `FB_Valve`, `FB_Pump` |
| Operator screen | ISA-101 style: colour only for what needs attention | `tools/operator_screen.py` |

Two phase blocks cover the five phases: the rinse is used three times and the wash twice,
with different parameters.

- [Specification](docs/specification.md): equipment, recipe, interlocks, states and design decisions
- [Test report](docs/test-report.md): what was tested, where, and what was not

## Results

The project builds in CODESYS 3.5 SP22 Patch 6 with 0 errors and 0 warnings. All 169
checks pass there in simulation mode, and in Python.

27 bugs were put in the code on purpose, one at a time. The tests catch all 27.

**Limits.** The process is a simplified model and the setpoints are design assumptions,
not validated values. Nothing has run on a real PLC.

## Run it

**Tests, on any computer** with Python 3.10 or later and no packages to install:

```
python tools/run_tests.py
```

**In CODESYS**, which is free: `tools/codesys_import.py` creates the project from `src/`,
draws the screen and builds it. The command line is at the top of the file. Then open
the project, turn on Online > Simulation, open `OperatorScreen`, log in and start.

<details>
<summary>About the tools</summary>

- `tools/st_interpreter.py` runs the part of Structured Text used here. It is a fast
  check, not a replacement for the CODESYS compiler.
- The recipe chart is kept as text in `src/control/FB_RecipeCip.st`.
  `tools/sfc_to_plcopen.py` turns it into a graphic chart during the import.
- `tools/mutation_check.py` puts bugs in the code to check the tests.
- MasterTool, which is based on CODESYS, needs a project made with its own wizard,
  given with `--base`.

</details>
