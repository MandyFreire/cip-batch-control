// Interlocks and equipment modules: takes the request of a phase, drives the field.
FUNCTION_BLOCK FB_Equipment
VAR_INPUT
    stRequest : ST_SkidRequest;
    stIn : ST_SkidInputs;
    xReset : BOOL;
END_VAR
VAR_OUTPUT
    stOut : ST_SkidOutputs;
    stStatus : ST_SkidStatus;
END_VAR
VAR
    fbXV101 : FB_Valve;
    fbXV102 : FB_Valve;
    fbXV103 : FB_Valve;
    fbXV104 : FB_Valve;
    fbXV105 : FB_Valve;
    fbXV110 : FB_Valve;
    fbXV120 : FB_Valve;
    fbXV121 : FB_Valve;
    fbP100 : FB_Pump;
    xPumpPermit : BOOL;
    xCausticInTank : BOOL;      // dosed since the tank was last empty
    xAcidInTank : BOOL;
END_VAR

// Pump interlocks: liquid in the tank and an open path out and back.
xPumpPermit := stIn.rLT100_L > GVL_Const.rTankLowLow_L
    AND stIn.xXV110_Open AND (stIn.xXV120_Open OR stIn.xXV121_Open);

// Chemicals never meet: one stays locked out until the tank has been
// emptied through its drain.
IF NOT stIn.xXV102_Closed THEN
    xCausticInTank := TRUE;
ELSIF stIn.rLT100_L < GVL_Const.rTankEmpty_L AND stIn.xXV105_Open THEN
    xCausticInTank := FALSE;
END_IF
IF NOT stIn.xXV103_Closed THEN
    xAcidInTank := TRUE;
ELSIF stIn.rLT100_L < GVL_Const.rTankEmpty_L AND stIn.xXV105_Open THEN
    xAcidInTank := FALSE;
END_IF

fbXV101(
    xOpenReq := stRequest.xFill,
    xPermit := stIn.rLT100_L < GVL_Const.rTankHighHigh_L AND stIn.xXV105_Closed,
    xLsOpen := stIn.xXV101_Open,
    xLsClosed := stIn.xXV101_Closed,
    xReset := xReset);
fbXV102(
    xOpenReq := stRequest.xCaustic,
    xPermit := NOT xAcidInTank AND stIn.rLT100_L < GVL_Const.rTankHighHigh_L,
    xLsOpen := stIn.xXV102_Open,
    xLsClosed := stIn.xXV102_Closed,
    xReset := xReset);
fbXV103(
    xOpenReq := stRequest.xAcid,
    xPermit := NOT xCausticInTank AND NOT fbXV102.xOut AND stIn.rLT100_L < GVL_Const.rTankHighHigh_L,
    xLsOpen := stIn.xXV103_Open,
    xLsClosed := stIn.xXV103_Closed,
    xReset := xReset);
fbXV104(
    xOpenReq := stRequest.xSteam,
    xPermit := stIn.rLT100_L > GVL_Const.rHeaterCover_L AND stIn.xP100_Running,
    xLsOpen := stIn.xXV104_Open,
    xLsClosed := stIn.xXV104_Closed,
    xReset := xReset);
fbXV105(
    xOpenReq := stRequest.xEmptyTank,
    xPermit := stIn.xXV101_Closed AND NOT fbXV101.xOut,
    xLsOpen := stIn.xXV105_Open,
    xLsClosed := stIn.xXV105_Closed,
    xReset := xReset);
fbXV110(
    xOpenReq := stRequest.xSupply,
    xLsOpen := stIn.xXV110_Open,
    xLsClosed := stIn.xXV110_Closed,
    xReset := xReset);
// Return valves: never both open, so a rinse cannot reach the CIP tank.
fbXV120(
    xOpenReq := stRequest.xDrain,
    xPermit := stIn.xXV121_Closed,
    xLsOpen := stIn.xXV120_Open,
    xLsClosed := stIn.xXV120_Closed,
    xReset := xReset);
fbXV121(
    xOpenReq := stRequest.xRecirc,
    xPermit := stIn.xXV120_Closed AND NOT fbXV120.xOut,
    xLsOpen := stIn.xXV121_Open,
    xLsClosed := stIn.xXV121_Closed,
    xReset := xReset);
fbP100(
    rSpeedReq_pct := stRequest.rPumpSpeed_pct,
    xPermit := xPumpPermit,
    xRunFb := stIn.xP100_Running,
    xReset := xReset);

stOut.xXV101 := fbXV101.xOut;
stOut.xXV102 := fbXV102.xOut;
stOut.xXV103 := fbXV103.xOut;
stOut.xXV104 := fbXV104.xOut;
stOut.xXV105 := fbXV105.xOut;
stOut.xXV110 := fbXV110.xOut;
stOut.xXV120 := fbXV120.xOut;
stOut.xXV121 := fbXV121.xOut;
stOut.xP100_Run := fbP100.xRun;
stOut.rP100_Speed_pct := fbP100.rSpeed_pct;

stStatus.rLevel_L := stIn.rLT100_L;
stStatus.rFlow_Lmin := stIn.rFT100_Lmin;
stStatus.rTankTemp_C := stIn.rTT100_C;
stStatus.rReturnTemp_C := stIn.rTT101_C;
stStatus.rReturnCond_mScm := stIn.rAT100_mScm;
stStatus.xPumpStopped := NOT stIn.xP100_Running;
stStatus.xPumpPermit := xPumpPermit;
stStatus.xPumpFault := fbP100.xFault;
stStatus.xValveFault := fbXV101.xFault OR fbXV102.xFault OR fbXV103.xFault OR fbXV104.xFault
    OR fbXV105.xFault OR fbXV110.xFault OR fbXV120.xFault OR fbXV121.xFault;
stStatus.xAllClosed := fbXV101.xClosed AND fbXV102.xClosed AND fbXV103.xClosed AND fbXV104.xClosed
    AND fbXV105.xClosed AND fbXV110.xClosed AND fbXV120.xClosed AND fbXV121.xClosed;
stStatus.xSupplyOpen := fbXV110.xOpened;
stStatus.xDrainOpen := fbXV120.xOpened;
stStatus.xRecircOpen := fbXV121.xOpened;
END_FUNCTION_BLOCK
