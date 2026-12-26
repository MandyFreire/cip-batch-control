// Reusable ISA-88 phase state engine.
// It owns the state and the legal transitions only. The phase that uses it
// writes the logic of each state and sets xStateDone when that logic is finished.
FUNCTION_BLOCK FB_PhaseCore
VAR_INPUT
    xStart : BOOL;              // commands act on the rising edge
    xHold : BOOL;
    xRestart : BOOL;
    xStop : BOOL;
    xAbort : BOOL;
    xReset : BOOL;
    xFault : BOOL;              // level: holds the phase and blocks a restart
    xStateDone : BOOL;          // logic of the current state has finished
END_VAR
VAR_OUTPUT
    eState : E_PhaseState := E_PhaseState.IDLE;
    xEntry : BOOL;              // TRUE in the first scan of a state
END_VAR
VAR
    fbStart : R_TRIG;
    fbHold : R_TRIG;
    fbRestart : R_TRIG;
    fbStop : R_TRIG;
    fbAbort : R_TRIG;
    fbReset : R_TRIG;
    ePrevious : E_PhaseState := E_PhaseState.IDLE;
    xActive : BOOL;
END_VAR

fbStart(CLK := xStart);
fbHold(CLK := xHold);
fbRestart(CLK := xRestart);
fbStop(CLK := xStop);
fbAbort(CLK := xAbort);
fbReset(CLK := xReset);

ePrevious := eState;
xActive := eState = E_PhaseState.RUNNING OR eState = E_PhaseState.HOLDING
    OR eState = E_PhaseState.HELD OR eState = E_PhaseState.RESTARTING;

// Priority: abort, stop, hold, then normal progress.
IF fbAbort.Q AND (xActive OR eState = E_PhaseState.STOPPING) THEN
    eState := E_PhaseState.ABORTING;
ELSIF fbStop.Q AND xActive THEN
    eState := E_PhaseState.STOPPING;
ELSIF (fbHold.Q OR xFault)
    AND (eState = E_PhaseState.RUNNING OR eState = E_PhaseState.RESTARTING) THEN
    eState := E_PhaseState.HOLDING;
ELSE
    CASE eState OF
        E_PhaseState.IDLE:
            IF fbStart.Q AND NOT xFault THEN
                eState := E_PhaseState.RUNNING;
            END_IF
        E_PhaseState.RUNNING:
            IF xStateDone THEN
                eState := E_PhaseState.COMPLETE;
            END_IF
        E_PhaseState.HOLDING:
            IF xStateDone THEN
                eState := E_PhaseState.HELD;
            END_IF
        E_PhaseState.HELD:
            IF fbRestart.Q AND NOT xFault THEN
                eState := E_PhaseState.RESTARTING;
            END_IF
        E_PhaseState.RESTARTING:
            IF xStateDone THEN
                eState := E_PhaseState.RUNNING;
            END_IF
        E_PhaseState.STOPPING:
            IF xStateDone THEN
                eState := E_PhaseState.STOPPED;
            END_IF
        E_PhaseState.ABORTING:
            IF xStateDone THEN
                eState := E_PhaseState.ABORTED;
            END_IF
        E_PhaseState.COMPLETE, E_PhaseState.STOPPED, E_PhaseState.ABORTED:
            IF fbReset.Q THEN
                eState := E_PhaseState.IDLE;
            END_IF
    END_CASE
END_IF

xEntry := eState <> ePrevious;
END_FUNCTION_BLOCK
