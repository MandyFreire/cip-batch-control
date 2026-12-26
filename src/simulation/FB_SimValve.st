// Simulated valve: travels between closed (0) and open (1), can be jammed.
FUNCTION_BLOCK FB_SimValve
VAR_INPUT
    xCmd : BOOL;
    xJam : BOOL;                // fault injection: the valve stays where it is
END_VAR
VAR_OUTPUT
    rPos : REAL;
    xLsOpen : BOOL;
    xLsClosed : BOOL := TRUE;
END_VAR
VAR CONSTANT
    rTravel_s : REAL := 2.0;
END_VAR

IF NOT xJam THEN
    IF xCmd THEN
        rPos := MIN(1.0, rPos + GVL_Const.rDt_s / rTravel_s);
    ELSE
        rPos := MAX(0.0, rPos - GVL_Const.rDt_s / rTravel_s);
    END_IF
END_IF
xLsOpen := rPos > 0.98;
xLsClosed := rPos < 0.02;
END_FUNCTION_BLOCK
