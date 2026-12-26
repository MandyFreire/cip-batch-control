// Variable-speed pump with run feedback.
FUNCTION_BLOCK FB_Pump
VAR_INPUT
    rSpeedReq_pct : REAL;       // 0 = stop
    xPermit : BOOL;             // interlock: FALSE stops the pump
    xRunFb : BOOL;
    xReset : BOOL;
END_VAR
VAR_OUTPUT
    xRun : BOOL;
    rSpeed_pct : REAL;
    xFault : BOOL;              // feedback does not follow the command, latched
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

xRun := rSpeedReq_pct > 0.0 AND xPermit AND NOT xFault;

IF xRun <> xRunFb THEN
    rMismatch_s := rMismatch_s + GVL_Const.rDt_s;
ELSE
    rMismatch_s := 0.0;
END_IF

IF rMismatch_s > GVL_Const.rPumpFeedbackTimeout_s THEN
    xFault := TRUE;
    xRun := FALSE;
END_IF

IF xRun THEN
    rSpeed_pct := LIMIT(0.0, rSpeedReq_pct, 100.0);
ELSE
    rSpeed_pct := 0.0;
END_IF
END_FUNCTION_BLOCK
