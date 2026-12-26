# CIP skid: control specification

A clean-in-place (CIP) skid washes a process vessel without taking it apart. This
document describes the simulated skid, its recipe, its interlocks and its states.

Setpoints are design assumptions for a simulation. In a real plant they come from
cleaning validation.

**Status.** The pre-rinse phase, the state engine and the simulator are
implemented. They build with the CODESYS 3.5.15.50 compiler in Altus MasterTool IEC
XE 3.34 (0 errors, 0 warnings) and pass all 85 checks in its simulation mode. Parts
marked *planned* are specified here and not coded yet.

## 1. Equipment

```
 water  --XV-101--+
 caustic--XV-102--+--> [ T-100 tank ] --> P-100 --FT-100--XV-110--> [ V-200 vessel ]
 acid   --XV-103--+     LT-100 TT-100                                 spray ball
 steam  --XV-104--> heater   ^                                            |
                             |                                       AT-100 TT-101
                             +------------------XV-121--------------------+
                                                                          |
                                                 drain <----XV-120--------+
```

| Tag | Description | Range / size |
|---|---|---|
| T-100 | CIP tank | 500 L |
| V-200 | Vessel being cleaned | gravity return |
| P-100 | Supply pump, variable speed | 125 L/min at 100 % |
| XV-101 | Water fill | 150 L/min |
| XV-102 / XV-103 | Caustic / acid concentrate dosing | 10 L/min |
| XV-104 | Steam to the tank heater | 150 kW |
| XV-110 | Supply to the vessel | |
| XV-120 / XV-121 | Return to drain / return to tank | |
| LT-100, TT-100 | Tank volume, tank temperature | |
| FT-100 | Supply flow | |
| AT-100, TT-101 | Return conductivity, return temperature | |

All valves are spring-return and fail closed. FALSE is always the safe output.

## 2. Structure

| ISA-88 level | Here |
|---|---|
| Process cell / unit | CIP skid (`FB_CipControl`) |
| Equipment phase | Pre-rinse (`FB_PhasePreRinse`), others *planned* |
| Control module | `FB_Valve`, `FB_Pump` |
| Phase state engine | `FB_PhaseCore`, reused by every phase |

A phase never writes an output. It asks for something (`ST_SkidRequest`), the
interlocks decide, and the control modules drive the field.

## 3. Recipe

| # | Phase | Path | Main parameters | Ends when |
|---|---|---|---|---|
| 1 | Pre-rinse | once through, to drain | 300 L of water, ambient, 80 % pump speed | volume reached and vessel drained |
| 2 | Caustic wash (*planned*) | recirculation | NaOH 1 % w/v, 75 degC, 10 min | time at temperature and conductivity reached |
| 3 | Intermediate rinse (*planned*) | to drain | water, ambient | return conductivity below 1 mS/cm |
| 4 | Acid wash (*planned*) | recirculation | HNO3 0.5 % w/v, 60 degC, 5 min | time at temperature and conductivity reached |
| 5 | Final rinse (*planned*) | to drain | water, ambient | return conductivity below 0.02 mS/cm for 60 s |

In the wash phases the clock runs only while temperature, flow and conductivity
are all in range. Time out of range does not count as cleaning.

### Pre-rinse steps

| Step | Action | Moves on when | Fault if it does not |
|---|---|---|---|
| 0 | Fill T-100 | 200 L reached | `FILL_TIMEOUT` after 180 s |
| 10 | Open XV-110 and XV-120 | both confirmed open | `VALVE_FAULT` after 5 s |
| 20 | Run P-100, top up between 150 and 250 L | 300 L sent | `LOW_FLOW` after 10 s below 70 L/min |
| 30 | Pump off, drain the vessel | 45 s | |

`PATH_TIMEOUT` (15 s) backs up the valve travel fault in step 10 and in RESTARTING.

## 4. Interlocks

They act on the equipment whatever the phase asks for.

| # | Protects against | Condition | Action | Status |
|---|---|---|---|---|
| I1 | Pump running dry | LT-100 at or below 30 L | P-100 off | tested |
| I2 | Pump against a closed line | XV-110 not open, or no return valve open | P-100 off | tested |
| I3 | Tank overflow | LT-100 at or above 450 L | XV-101 closed | tested |
| I4 | Dirty rinse reaching the tank | the other return valve is not closed | XV-120 / XV-121 stays closed | coded, not tested until the first wash phase uses XV-121 |
| I5 | Mixing caustic and acid | the other chemical is still in the tank | XV-102 / XV-103 stays closed | *planned* |
| I6 | Heating without liquid | LT-100 below 100 L | XV-104 closed | *planned* |

Known limit: I3 cannot stop water if XV-101 is mechanically stuck open. A real skid
needs an overflow line or a second shut-off valve.

## 5. Phase states

`FB_PhaseCore` follows the ISA-88 example state model.

| State | Meaning | Leaves to |
|---|---|---|
| IDLE | ready | RUNNING on Start, if there is no fault |
| RUNNING | normal logic | COMPLETE when finished |
| HOLDING | pump off, then valves closed | HELD |
| HELD | everything off, step and totals kept | RESTARTING on Restart, if there is no fault |
| RESTARTING | reopens the path of the interrupted step | RUNNING |
| STOPPING | pump off, vessel drained, valves closed | STOPPED |
| ABORTING | everything off at once, no draining | ABORTED |
| COMPLETE, STOPPED, ABORTED | finished | IDLE on Reset |

Command validity:

| Command | Accepted in |
|---|---|
| Start | IDLE |
| Hold, or any fault | RUNNING, RESTARTING |
| Restart | HELD |
| Stop | RUNNING, HOLDING, HELD, RESTARTING |
| Abort | the same as Stop, plus STOPPING |
| Reset | COMPLETE, STOPPED, ABORTED. It also clears faults in any state |

Design decisions:

- **Priority is Abort, Stop, Hold.** If two commands arrive in the same scan, the safer one wins.
- **Commands act on the rising edge.** A stuck Start button cannot start a second batch.
- **A fault holds the phase; it does not abort it.** The operator can repair, reset and resume without losing the batch.
- **HOLDING, STOPPING and ABORTING have a time limit.** A stuck valve cannot trap the phase. It reaches the final state with the fault still shown.
- **PAUSING and PAUSED are left out.** A pause waits for a programmed breakpoint, and this recipe has none.

### ISA-88 and PackML

ISA-88 defines the batch structure and the procedural states used here in the
phases. PackML (ISA-TR88.00.02) applies the same ideas to packaging machines, with
its own states such as EXECUTE and SUSPENDED. The plan is ISA-88 in the phases and
PackML states only at skid level, as the interface to the rest of the line (*planned*).

## 6. Time

Every scan stands for 0.1 s. To go faster, the program runs several complete scans
in one task cycle. The control logic and the simulated plant see the same time step
at any speed, so an accelerated run gives the same result as a slow one.
