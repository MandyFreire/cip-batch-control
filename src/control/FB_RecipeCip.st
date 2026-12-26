// CIP recipe as a sequential function chart: one step per phase.
// This is the textual form of SFC in IEC 61131-3. tools/sfc_to_plcopen.py turns it
// into the graphic chart that CODESYS shows.
FUNCTION_BLOCK FB_RecipeCip
VAR_INPUT
    SFCReset : BOOL;            // CODESYS flag: back to the initial step at once
    xStart : BOOL;
    xReset : BOOL;
    iPhaseDone : INT;           // number of the phase that has completed, 0 = none
END_VAR
VAR_OUTPUT
    iPhase : INT;               // 0 idle, 1..5 phase to run, 6 complete
END_VAR

INITIAL_STEP S_Idle: A_Idle(N); END_STEP
TRANSITION FROM S_Idle TO S_PreRinse := xStart; END_TRANSITION
STEP S_PreRinse: A_PreRinse(N); END_STEP
TRANSITION FROM S_PreRinse TO S_Caustic := iPhaseDone = 1; END_TRANSITION
STEP S_Caustic: A_Caustic(N); END_STEP
TRANSITION FROM S_Caustic TO S_InterRinse := iPhaseDone = 2; END_TRANSITION
STEP S_InterRinse: A_InterRinse(N); END_STEP
TRANSITION FROM S_InterRinse TO S_Acid := iPhaseDone = 3; END_TRANSITION
STEP S_Acid: A_Acid(N); END_STEP
TRANSITION FROM S_Acid TO S_FinalRinse := iPhaseDone = 4; END_TRANSITION
STEP S_FinalRinse: A_FinalRinse(N); END_STEP
TRANSITION FROM S_FinalRinse TO S_Complete := iPhaseDone = 5; END_TRANSITION
STEP S_Complete: A_Complete(N); END_STEP
TRANSITION FROM S_Complete TO S_Idle := xReset; END_TRANSITION

// Each action checks its step, because SFC runs an action once more on the way out.
ACTION A_Idle:
    IF S_Idle.x THEN
        iPhase := 0;
    END_IF
END_ACTION
ACTION A_PreRinse:
    IF S_PreRinse.x THEN
        iPhase := 1;
    END_IF
END_ACTION
ACTION A_Caustic:
    IF S_Caustic.x THEN
        iPhase := 2;
    END_IF
END_ACTION
ACTION A_InterRinse:
    IF S_InterRinse.x THEN
        iPhase := 3;
    END_IF
END_ACTION
ACTION A_Acid:
    IF S_Acid.x THEN
        iPhase := 4;
    END_IF
END_ACTION
ACTION A_FinalRinse:
    IF S_FinalRinse.x THEN
        iPhase := 5;
    END_IF
END_ACTION
ACTION A_Complete:
    IF S_Complete.x THEN
        iPhase := 6;
    END_IF
END_ACTION
END_FUNCTION_BLOCK
