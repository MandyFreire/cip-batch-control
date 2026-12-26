// Counts test checks and keeps the first one that failed.
FUNCTION_BLOCK FB_Check
VAR_INPUT
    xOk : BOOL;
    sName : STRING(80);
END_VAR
VAR_OUTPUT
    iPassed : INT;
    iFailed : INT;
    sFirstFailed : STRING(80);
END_VAR

IF xOk THEN
    iPassed := iPassed + 1;
ELSE
    iFailed := iFailed + 1;
    IF iFailed = 1 THEN
        sFirstFailed := sName;
    END_IF
END_IF
END_FUNCTION_BLOCK
