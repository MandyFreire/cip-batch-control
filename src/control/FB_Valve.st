// Fail-closed on/off valve with two limit switches.
FUNCTION_BLOCK FB_Valve
VAR_INPUT
    xOpenReq : BOOL;
    xPermit : BOOL := TRUE;     // interlock: FALSE forces the valve closed
    xLsOpen : BOOL;
    xLsClosed : BOOL;
    xReset : BOOL;
END_VAR
VAR_OUTPUT
    xOut : BOOL;
    xOpened : BOOL;
    xClosed : BOOL;
    xFault : BOOL;              // position does not follow the command, latched
END_VAR
VAR
    rMismatch_s : REAL;
    fbReset : R_TRIG;
END_VAR

fbReset(CLK := xReset);
IF fbReset.Q THEN
    xFault := FALSE;
    rMismatch_s := 0.0;
END_IF

xOut := xOpenReq AND xPermit AND NOT xFault;
xOpened := xLsOpen AND NOT xLsClosed;
xClosed := xLsClosed AND NOT xLsOpen;

IF (xOut AND NOT xOpened) OR (NOT xOut AND NOT xClosed) THEN
    rMismatch_s := rMismatch_s + GVL_Const.rDt_s;
ELSE
    rMismatch_s := 0.0;
END_IF

IF rMismatch_s > GVL_Const.rValveTravelTimeout_s THEN
    xFault := TRUE;
    xOut := FALSE;
END_IF
END_FUNCTION_BLOCK
