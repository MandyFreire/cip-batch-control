// One alarm with acknowledge. It stays in the list until the cause is gone and
// the operator has seen it.
FUNCTION_BLOCK FB_Alarm
VAR_INPUT
    xCondition : BOOL;
    xAck : BOOL;
END_VAR
VAR_OUTPUT
    xActive : BOOL;             // the cause is present
    xUnacked : BOOL;            // not acknowledged yet, even if the cause is gone
END_VAR
VAR
    fbRise : R_TRIG;
    fbAck : R_TRIG;
END_VAR

fbRise(CLK := xCondition);
fbAck(CLK := xAck);
xActive := xCondition;
IF fbRise.Q THEN
    xUnacked := TRUE;
ELSIF fbAck.Q THEN
    xUnacked := FALSE;
END_IF
END_FUNCTION_BLOCK
