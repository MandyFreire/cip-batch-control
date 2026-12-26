{attribute 'qualified_only'}
{attribute 'strict'}
// Phase states, after the ISA-88 example procedural state model.
// PAUSING / PAUSED are left out on purpose: see docs/specification.md, section 5.
TYPE E_PhaseState :
(
    IDLE := 0,
    RUNNING := 10,
    COMPLETE := 20,
    HOLDING := 30,
    HELD := 40,
    RESTARTING := 50,
    STOPPING := 60,
    STOPPED := 70,
    ABORTING := 80,
    ABORTED := 90
) INT;
END_TYPE
