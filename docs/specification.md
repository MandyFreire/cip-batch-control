# CIP skid: control specification

A clean-in-place (CIP) skid washes a process vessel without taking it apart. This
document describes the simulated skid, its recipe, its interlocks and its states.

Setpoints are design assumptions for a simulation. In a real plant they come from
cleaning validation.

**Status.** Everything described here is implemented. It builds in CODESYS 3.5 SP22
Patch 6 (0 errors, 0 warnings) and passes all 168 checks in simulation mode and in
`tools/`.

## 1. Equipment

```
 water  --XV-101--+
 caustic--XV-102--+--> [ T-100 tank ] --> P-100 --FT-100--XV-110--> [ V-200 vessel ]
 acid   --XV-103--+     LT-100 TT-100                                 spray ball
 steam  --XV-104--> heater   ^                                            |
           XV-105 --> drain  |                                       AT-100 TT-101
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
| XV-105 | Tank bottom drain | 200 L/min |
| XV-110 | Supply to the vessel | |
| XV-120 / XV-121 | Return to drain / return to tank | |
| LT-100, TT-100 | Tank volume, tank temperature | |
| FT-100 | Supply flow | |
| AT-100, TT-101 | Return conductivity, return temperature | |

All valves are spring-return and fail closed. FALSE is always the safe output.

## 2. Structure

| ISA-88 level | Here |
|---|---|
| Unit | CIP skid (`FB_CipControl`) |
| Recipe | `FB_RecipeCip`, a sequential function chart with one step per phase |
| Phase | `FB_PhaseRinse` (used three times), `FB_PhaseWash` (used twice) |
| Phase state engine | `FB_PhaseCore`, inside every phase |
| Equipment and interlocks | `FB_Equipment` |
| Control module | `FB_Valve`, `FB_Pump` |

A phase never writes an output. It asks for something (`ST_SkidRequest`), the
interlocks decide, and the control modules drive the field.

## 3. Recipe

| # | Phase | Path | Main parameters | Ends when |
|---|---|---|---|---|
| 1 | Pre-rinse | once through, to drain | water, 300 L | volume sent |
| 2 | Caustic wash | recirculation | NaOH, 48 mS/cm (about 1 % w/v), 75 degC | 600 s in range |
| 3 | Intermediate rinse | to drain | water, at least 200 L | return below 1 mS/cm for 10 s |
| 4 | Acid wash | recirculation | HNO3, 26 mS/cm (about 0.5 % w/v), 60 degC | 300 s in range |
| 5 | Final rinse | to drain | water, at least 300 L | return below 0.02 mS/cm for 60 s |

A full run takes about 45 simulated minutes and 1,600 L of water.

In the wash phases the clock runs only while temperature, flow and conductivity
are all in range. Time out of range does not count as cleaning.

### Rinse steps

| Step | Action | Moves on when | Fault if it does not |
|---|---|---|---|
| 0 | Empty T-100, in case a phase or an abort left something | below 3 L | `EMPTY_TIMEOUT` |
| 5 | Fill T-100 | fill level reached | `FILL_TIMEOUT` |
| 10 | Open XV-110 and XV-120 | both confirmed open | `VALVE_FAULT` after 5 s |
| 20 | Run P-100 and keep topping up | volume sent and conductivity reached | `LOW_FLOW`, or `NOT_CLEAN` after 1,500 L |
| 30 | Pump off, drain the vessel | 45 s | |
| 40 | Close everything | every valve confirmed closed | `VALVE_FAULT` |

### Wash steps

| Step | Action | Moves on when | Fault if it does not |
|---|---|---|---|
| 0, 5 | Empty and fill T-100 | as in a rinse | as in a rinse |
| 10 | Open XV-110 and XV-121 | both confirmed open | `VALVE_FAULT` after 5 s |
| 20 | Circulate and dose in pulses: 5 s of dosing, 25 s of mixing | conductivity reached | `DOSE_TIMEOUT` |
| 25 | Heat | temperature, conductivity and flow in range | `HEAT_TIMEOUT` |
| 30 | Wash | wash time complete | `WASH_TIMEOUT` |
| 40 | Empty the vessel and the tank | 45 s and below 3 L | `EMPTY_TIMEOUT` |
| 50 | Close everything | every valve confirmed closed | `VALVE_FAULT` |

Dosing is pulsed because the return probe sees the chemical only after it has
crossed the vessel. Dosing until the probe reads the target would overshoot.

## 4. Interlocks

They act on the equipment whatever the phase asks for.

| # | Protects against | Condition | Action |
|---|---|---|---|
| I1 | Pump running dry | LT-100 at or below 30 L | P-100 off |
| I2 | Pump against a closed line | XV-110 not open, or no return valve open | P-100 off |
| I3 | Tank overflow | LT-100 at or above 450 L | XV-101, XV-102, XV-103 closed |
| I4 | Dirty rinse reaching the tank | the other return valve is not closed | XV-120 / XV-121 stays closed |
| I5 | Mixing caustic and acid | the other one was dosed and the tank has not been emptied through XV-105 since | XV-102 / XV-103 stays closed |
| I6 | Heating without liquid or flow | LT-100 at or below 100 L, or P-100 stopped | XV-104 closed |
| I7 | Water running straight to drain | XV-101 and XV-105 requested together | only one opens |

Each one has a test that fails when the interlock is removed.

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
its own states such as EXECUTE and SUSPENDED. Here the phases use
ISA-88, and the skid reports its own state with PackML names and numbers, as the
interface to the rest of the line.

| Active phase | Skid (PackML) |
|---|---|
| no phase | IDLE |
| RUNNING, or between two phases | EXECUTE |
| HOLDING, HELD, RESTARTING | HOLDING, HELD, UNHOLDING |
| STOPPING, STOPPED, ABORTING, ABORTED | the same names |
| the fifth phase has completed | COMPLETE |

Two simplifications: Reset goes from ABORTED straight to IDLE, where PackML asks for
Clear first, and the short STARTING, COMPLETING and RESETTING states are not shown.


## 6. Alarms

Seven alarms: valve, pump, low flow, pump interlock, rinse not clean, step timeout and
tank level high. An alarm sounds the horn until it is acknowledged. Acknowledging does
not clear it: the cause must also be gone, which for a latched fault needs Reset.

## 7. Time

Every scan stands for 0.1 s. To go faster, the program runs several complete scans
in one task cycle. The control logic and the simulated plant see the same time step
at any speed, so an accelerated run gives the same result as a slow one.

## 8. Operator screen

One screen, in the style of ISA-101: grey is normal, white means open or running, and
colour is kept for what needs attention.

| Colour | Meaning |
|---|---|
| amber skid state | any state other than IDLE, EXECUTE or COMPLETE |
| red fault box | a fault is latched |
| red alarm row | active, not acknowledged |
| red outline on an alarm row | active, acknowledged |
| amber alarm row | cause gone, not acknowledged |

A button writes its command only while it is pressed. The screen reads and writes
`PRG_Main` only.

![A pump fault holds the caustic wash](images/operator-screen-fault.jpg)
