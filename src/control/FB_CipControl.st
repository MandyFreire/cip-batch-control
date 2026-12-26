// CIP skid controller: phase -> interlocks -> equipment modules -> outputs.
FUNCTION_BLOCK FB_CipControl
VAR_INPUT
    xStart : BOOL;
    xHold : BOOL;
    xRestart : BOOL;
    xStop : BOOL;
    xAbort : BOOL;
    xReset : BOOL;
    stParams : ST_PreRinseParams;
    stIn : ST_SkidInputs;
END_VAR
VAR_OUTPUT
    stOut : ST_SkidOutputs;
    eState : E_PhaseState := E_PhaseState.IDLE;
    eFault : E_FaultCode := E_FaultCode.NONE;
END_VAR
VAR
    fbPreRinse : FB_PhasePreRinse;
    fbXV101 : FB_Valve;
    fbXV110 : FB_Valve;
    fbXV120 : FB_Valve;
    fbXV121 : FB_Valve;
    fbP100 : FB_Pump;
    stStatus : ST_SkidStatus;
    xPumpPermit : BOOL;
END_VAR

// Pump interlocks: liquid in the tank and an open path out and back.
xPumpPermit := stIn.rLT100_L > GVL_Const.rTankLowLow_L
    AND stIn.xXV110_Open AND (stIn.xXV120_Open OR stIn.xXV121_Open);

stStatus.rLevel_L := stIn.rLT100_L;
stStatus.rFlow_Lmin := stIn.rFT100_Lmin;
stStatus.rReturnCond_mScm := stIn.rAT100_mScm;
stStatus.xPumpStopped := NOT stIn.xP100_Running;
stStatus.xPumpPermit := xPumpPermit;
stStatus.xPumpFault := fbP100.xFault;
stStatus.xValveFault := fbXV101.xFault OR fbXV110.xFault OR fbXV120.xFault OR fbXV121.xFault;
stStatus.xFillClosed := fbXV101.xClosed;
stStatus.xSupplyOpen := fbXV110.xOpened;
stStatus.xSupplyClosed := fbXV110.xClosed;
stStatus.xDrainOpen := fbXV120.xOpened;
stStatus.xDrainClosed := fbXV120.xClosed;
stStatus.xRecircClosed := fbXV121.xClosed;

fbPreRinse(
    xStart := xStart,
    xHold := xHold,
    xRestart := xRestart,
    xStop := xStop,
    xAbort := xAbort,
    xReset := xReset,
    stParams := stParams,
    stStatus := stStatus);
eState := fbPreRinse.eState;
eFault := fbPreRinse.eFault;

fbXV101(
    xOpenReq := fbPreRinse.stRequest.xFill,
    xPermit := stIn.rLT100_L < GVL_Const.rTankHighHigh_L,
    xLsOpen := stIn.xXV101_Open,
    xLsClosed := stIn.xXV101_Closed,
    xReset := xReset);
fbXV110(
    xOpenReq := fbPreRinse.stRequest.xSupply,
    xLsOpen := stIn.xXV110_Open,
    xLsClosed := stIn.xXV110_Closed,
    xReset := xReset);
// Return valves: never both open, so a rinse cannot reach the CIP tank.
fbXV120(
    xOpenReq := fbPreRinse.stRequest.xDrain,
    xPermit := stIn.xXV121_Closed,
    xLsOpen := stIn.xXV120_Open,
    xLsClosed := stIn.xXV120_Closed,
    xReset := xReset);
fbXV121(
    xOpenReq := fbPreRinse.stRequest.xRecirc,
    xPermit := stIn.xXV120_Closed,
    xLsOpen := stIn.xXV121_Open,
    xLsClosed := stIn.xXV121_Closed,
    xReset := xReset);
fbP100(
    rSpeedReq_pct := fbPreRinse.stRequest.rPumpSpeed_pct,
    xPermit := xPumpPermit,
    xRunFb := stIn.xP100_Running,
    xReset := xReset);

stOut.xXV101 := fbXV101.xOut;
stOut.xXV102 := FALSE;          // chemical dosing and heating come with the wash phases
stOut.xXV103 := FALSE;
stOut.xXV104 := FALSE;
stOut.xXV110 := fbXV110.xOut;
stOut.xXV120 := fbXV120.xOut;
stOut.xXV121 := fbXV121.xOut;
stOut.xP100_Run := fbP100.xRun;
stOut.rP100_Speed_pct := fbP100.rSpeed_pct;
END_FUNCTION_BLOCK
