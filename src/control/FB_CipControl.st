// CIP skid controller: recipe -> phases -> interlocks -> equipment modules.
FUNCTION_BLOCK FB_CipControl
VAR_INPUT
    xStart : BOOL;              // operator commands, rising edge
    xHold : BOOL;
    xRestart : BOOL;
    xStop : BOOL;
    xAbort : BOOL;
    xReset : BOOL;
    stRecipe : ST_CipRecipe;
    stIn : ST_SkidInputs;
END_VAR
VAR_OUTPUT
    stOut : ST_SkidOutputs;
    eState : E_PackMLState := E_PackMLState.IDLE;
    eFault : E_FaultCode := E_FaultCode.NONE;
    iPhase : INT;               // 0 idle, 1..5 running phase, 6 complete
    iStep : INT;                // step of the active phase
    rWashed_s : REAL;           // valid wash time, 0 outside a wash phase
    rWashTarget_s : REAL;
END_VAR
VAR
    fbRecipe : FB_RecipeCip;
    fbPreRinse : FB_PhaseRinse;
    fbCaustic : FB_PhaseWash;
    fbInterRinse : FB_PhaseRinse;
    fbAcid : FB_PhaseWash;
    fbFinalRinse : FB_PhaseRinse;
    fbEquipment : FB_Equipment;
    fbStart : R_TRIG;
    fbHold : R_TRIG;
    fbRestart : R_TRIG;
    fbStop : R_TRIG;
    fbAbort : R_TRIG;
    fbReset : R_TRIG;
    ePhase : E_PhaseState := E_PhaseState.IDLE;     // state of the active phase
    iPhaseDone : INT;
    xEnded : BOOL;              // stopped or aborted, waiting for a reset
    xBetween : BOOL;            // one phase is over and the next has not started
    xEquipmentOk : BOOL;
    xHoldKept : BOOL;           // commands given between two phases
    xStopKept : BOOL;
    xAbortKept : BOOL;
    xHoldCmd : BOOL;
    xStopCmd : BOOL;
    xAbortCmd : BOOL;
    stRequest : ST_SkidRequest;
    stNoRequest : ST_SkidRequest;
END_VAR

fbStart(CLK := xStart);
fbHold(CLK := xHold);
fbRestart(CLK := xRestart);
fbStop(CLK := xStop);
fbAbort(CLK := xAbort);
fbReset(CLK := xReset);

CASE iPhase OF
    1: ePhase := fbPreRinse.eState;
    2: ePhase := fbCaustic.eState;
    3: ePhase := fbInterRinse.eState;
    4: ePhase := fbAcid.eState;
    5: ePhase := fbFinalRinse.eState;
ELSE
    ePhase := E_PhaseState.IDLE;
END_CASE
xEnded := ePhase = E_PhaseState.STOPPED OR ePhase = E_PhaseState.ABORTED;
iPhaseDone := 0;
IF ePhase = E_PhaseState.COMPLETE THEN
    iPhaseDone := iPhase;
END_IF

// A command that arrives between two phases is kept for the next one.
xBetween := iPhase >= 1 AND iPhase <= 5
    AND (ePhase = E_PhaseState.IDLE OR ePhase = E_PhaseState.COMPLETE);
xHoldKept := xHoldKept OR (xBetween AND fbHold.Q);
xHoldCmd := NOT xBetween AND (fbHold.Q OR xHoldKept);
xStopKept := xStopKept OR (xBetween AND fbStop.Q);
xStopCmd := NOT xBetween AND (fbStop.Q OR xStopKept);
xAbortKept := xAbortKept OR (xBetween AND fbAbort.Q);
xAbortCmd := NOT xBetween AND (fbAbort.Q OR xAbortKept);
IF NOT xBetween THEN
    xHoldKept := FALSE;
    xStopKept := FALSE;
    xAbortKept := FALSE;
END_IF

xEquipmentOk := NOT fbEquipment.stStatus.xValveFault AND NOT fbEquipment.stStatus.xPumpFault;
fbRecipe(
    SFCReset := xEnded AND fbReset.Q,
    xStart := fbStart.Q AND xEquipmentOk,
    xReset := fbReset.Q,
    iPhaseDone := iPhaseDone);
iPhase := fbRecipe.iPhase;

// A phase that is not selected is kept in reset.
fbPreRinse(
    xStart := iPhase = 1 AND xEquipmentOk,
    xHold := xHoldCmd,
    xRestart := fbRestart.Q,
    xStop := xStopCmd,
    xAbort := xAbortCmd,
    xReset := fbReset.Q OR iPhase <> 1,
    stParams := stRecipe.stPreRinse,
    stStatus := fbEquipment.stStatus);
fbCaustic(
    xStart := iPhase = 2 AND xEquipmentOk,
    xHold := xHoldCmd,
    xRestart := fbRestart.Q,
    xStop := xStopCmd,
    xAbort := xAbortCmd,
    xReset := fbReset.Q OR iPhase <> 2,
    stParams := stRecipe.stCaustic,
    stStatus := fbEquipment.stStatus);
fbInterRinse(
    xStart := iPhase = 3 AND xEquipmentOk,
    xHold := xHoldCmd,
    xRestart := fbRestart.Q,
    xStop := xStopCmd,
    xAbort := xAbortCmd,
    xReset := fbReset.Q OR iPhase <> 3,
    stParams := stRecipe.stInterRinse,
    stStatus := fbEquipment.stStatus);
fbAcid(
    xStart := iPhase = 4 AND xEquipmentOk,
    xHold := xHoldCmd,
    xRestart := fbRestart.Q,
    xStop := xStopCmd,
    xAbort := xAbortCmd,
    xReset := fbReset.Q OR iPhase <> 4,
    stParams := stRecipe.stAcid,
    stStatus := fbEquipment.stStatus);
fbFinalRinse(
    xStart := iPhase = 5 AND xEquipmentOk,
    xHold := xHoldCmd,
    xRestart := fbRestart.Q,
    xStop := xStopCmd,
    xAbort := xAbortCmd,
    xReset := fbReset.Q OR iPhase <> 5,
    stParams := stRecipe.stFinalRinse,
    stStatus := fbEquipment.stStatus);

iStep := 0;
rWashed_s := 0.0;
rWashTarget_s := 0.0;
CASE iPhase OF
    1:
        ePhase := fbPreRinse.eState;
        eFault := fbPreRinse.eFault;
        stRequest := fbPreRinse.stRequest;
        iStep := fbPreRinse.iStep;
    2:
        ePhase := fbCaustic.eState;
        eFault := fbCaustic.eFault;
        stRequest := fbCaustic.stRequest;
        iStep := fbCaustic.iStep;
        rWashed_s := fbCaustic.rWashed_s;
        rWashTarget_s := stRecipe.stCaustic.rWashTime_s;
    3:
        ePhase := fbInterRinse.eState;
        eFault := fbInterRinse.eFault;
        stRequest := fbInterRinse.stRequest;
        iStep := fbInterRinse.iStep;
    4:
        ePhase := fbAcid.eState;
        eFault := fbAcid.eFault;
        stRequest := fbAcid.stRequest;
        iStep := fbAcid.iStep;
        rWashed_s := fbAcid.rWashed_s;
        rWashTarget_s := stRecipe.stAcid.rWashTime_s;
    5:
        ePhase := fbFinalRinse.eState;
        eFault := fbFinalRinse.eFault;
        stRequest := fbFinalRinse.stRequest;
        iStep := fbFinalRinse.iStep;
ELSE
    ePhase := E_PhaseState.IDLE;
    eFault := E_FaultCode.NONE;
    IF fbEquipment.stStatus.xValveFault THEN
        eFault := E_FaultCode.VALVE_FAULT;
    ELSIF fbEquipment.stStatus.xPumpFault THEN
        eFault := E_FaultCode.PUMP_FAULT;
    END_IF
    stRequest := stNoRequest;
END_CASE

fbEquipment(stRequest := stRequest, stIn := stIn, xReset := fbReset.Q);
stOut := fbEquipment.stOut;

// Skid state for the line and the operator, in PackML terms.
IF iPhase = 0 THEN
    eState := E_PackMLState.IDLE;
ELSIF iPhase = 6 THEN
    eState := E_PackMLState.COMPLETE;
ELSE
    CASE ePhase OF
        E_PhaseState.HOLDING: eState := E_PackMLState.HOLDING;
        E_PhaseState.HELD: eState := E_PackMLState.HELD;
        E_PhaseState.RESTARTING: eState := E_PackMLState.UNHOLDING;
        E_PhaseState.STOPPING: eState := E_PackMLState.STOPPING;
        E_PhaseState.STOPPED: eState := E_PackMLState.STOPPED;
        E_PhaseState.ABORTING: eState := E_PackMLState.ABORTING;
        E_PhaseState.ABORTED: eState := E_PackMLState.ABORTED;
    ELSE
        eState := E_PackMLState.EXECUTE;    // running, or between two phases
    END_CASE
END_IF
END_FUNCTION_BLOCK
