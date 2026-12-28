// Runs the controller against the simulated skid.
// Call it from a cyclic task of 100 ms. iSpeedUp runs several complete scans
// per task cycle, so the plant goes faster while each scan still means 0.1 s.
PROGRAM PRG_Main
VAR
    fbControl : FB_CipControl;
    fbSim : FB_CipSim;
    fbAlarms : FB_CipAlarms;
    fbTexts : FB_OperatorTexts;
    iSpeedUp : INT := 10;
    i : INT;
    xCmdStart : BOOL;           // operator commands
    xCmdHold : BOOL;
    xCmdRestart : BOOL;
    xCmdStop : BOOL;
    xCmdAbort : BOOL;
    xCmdReset : BOOL;
    xCmdAck : BOOL;             // acknowledge alarms
END_VAR

FOR i := 1 TO LIMIT(1, iSpeedUp, 100) DO
    fbSim(stOut := fbControl.stOut);
    fbControl(
        xStart := xCmdStart,
        xHold := xCmdHold,
        xRestart := xCmdRestart,
        xStop := xCmdStop,
        xAbort := xCmdAbort,
        xReset := xCmdReset,
        stIn := fbSim.stIn);
    fbAlarms(
        eFault := fbControl.eFault,
        rLevel_L := fbSim.stIn.rLT100_L,
        xAck := xCmdAck);
END_FOR
fbTexts(
    eState := fbControl.eState,
    eFault := fbControl.eFault,
    iPhase := fbControl.iPhase,
    iStep := fbControl.iStep);
END_PROGRAM
