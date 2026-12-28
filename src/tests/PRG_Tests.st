// Runs every test program and adds up the results. Finished when xDone is TRUE.
PROGRAM PRG_Tests
VAR
    iPassed : INT;
    iFailed : INT;
    sFirstFailed : STRING(80);
    xDone : BOOL;
END_VAR

PRG_TestsRinse();
PRG_TestsCip();
PRG_TestsScreen();
iPassed := PRG_TestsRinse.fbCheck.iPassed + PRG_TestsCip.fbCheck.iPassed
    + PRG_TestsScreen.fbCheck.iPassed;
iFailed := PRG_TestsRinse.fbCheck.iFailed + PRG_TestsCip.fbCheck.iFailed
    + PRG_TestsScreen.fbCheck.iFailed;
IF PRG_TestsRinse.fbCheck.iFailed > 0 THEN
    sFirstFailed := PRG_TestsRinse.fbCheck.sFirstFailed;
ELSIF PRG_TestsCip.fbCheck.iFailed > 0 THEN
    sFirstFailed := PRG_TestsCip.fbCheck.sFirstFailed;
ELSE
    sFirstFailed := PRG_TestsScreen.fbCheck.sFirstFailed;
END_IF
xDone := PRG_TestsRinse.xDone AND PRG_TestsCip.xDone AND PRG_TestsScreen.xDone;
END_PROGRAM
