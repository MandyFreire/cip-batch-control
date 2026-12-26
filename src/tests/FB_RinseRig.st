// Test rig: one rinse phase on the real equipment block, without the recipe.
FUNCTION_BLOCK FB_RinseRig
VAR_INPUT
    xStart : BOOL;
    xHold : BOOL;
    xRestart : BOOL;
    xStop : BOOL;
    xAbort : BOOL;
    xReset : BOOL;
    stParams : ST_RinseParams;
    stIn : ST_SkidInputs;
END_VAR
VAR_OUTPUT
    stOut : ST_SkidOutputs;
    eState : E_PhaseState := E_PhaseState.IDLE;
    eFault : E_FaultCode := E_FaultCode.NONE;
END_VAR
VAR
    fbPhase : FB_PhaseRinse;
    fbEquipment : FB_Equipment;
END_VAR

fbPhase(
    xStart := xStart,
    xHold := xHold,
    xRestart := xRestart,
    xStop := xStop,
    xAbort := xAbort,
    xReset := xReset,
    stParams := stParams,
    stStatus := fbEquipment.stStatus);
fbEquipment(stRequest := fbPhase.stRequest, stIn := stIn, xReset := xReset);
stOut := fbEquipment.stOut;
eState := fbPhase.eState;
eFault := fbPhase.eFault;
END_FUNCTION_BLOCK
