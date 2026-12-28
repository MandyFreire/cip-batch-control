// Tests of what the operator screen shows: texts, step and wash time.
PROGRAM PRG_TestsScreen
VAR
    fbTexts : FB_OperatorTexts;
    fbControl : FB_CipControl;
    fbSim : FB_CipSim;
    fbCheck : FB_Check;
    iScansPerCycle : INT := 200;
    iStep : INT;
    i : INT;
    rTimer_s : REAL;            // simulated time in the current step
    xOk : BOOL;
    xNext : BOOL;
    xDone : BOOL;
END_VAR

FOR i := 1 TO iScansPerCycle DO
    IF NOT xDone THEN
        rTimer_s := rTimer_s + GVL_Const.rDt_s;
        xNext := TRUE;
        CASE iStep OF
            0:
                fbTexts(eState := E_PackMLState.EXECUTE, eFault := E_FaultCode.NONE,
                    iPhase := 2, iStep := 30);
                fbCheck(xOk := fbTexts.sState = 'EXECUTE' AND fbTexts.sPhase = 'Caustic wash'
                    AND fbTexts.sStep = 'Wash' AND fbTexts.sFault = 'No fault',
                    sName := 'Texts: running caustic wash');
            1:
                fbTexts(eState := E_PackMLState.HELD, eFault := E_FaultCode.PUMP_FAULT,
                    iPhase := 5, iStep := 20);
                fbCheck(xOk := fbTexts.sState = 'HELD' AND fbTexts.sPhase = 'Final rinse'
                    AND fbTexts.sStep = 'Rinse to drain' AND fbTexts.sFault = 'Pump P-100 fault',
                    sName := 'Texts: final rinse held by a pump fault');
            2:
                fbTexts(eState := E_PackMLState.IDLE, eFault := E_FaultCode.NONE,
                    iPhase := 0, iStep := 0);
                fbCheck(xOk := fbTexts.sState = 'IDLE' AND fbTexts.sPhase = 'None'
                    AND fbTexts.sStep = '-',
                    sName := 'Texts: idle');
            3:
                fbTexts(eState := E_PackMLState.EXECUTE, eFault := E_FaultCode.NONE,
                    iPhase := 9, iStep := 99);
                fbCheck(xOk := fbTexts.sPhase = '?' AND fbTexts.sStep = '?',
                    sName := 'Texts: an unknown value shows a question mark');
            4:  // follow one CIP up to the caustic wash
                IF rTimer_s < 0.2 THEN
                    xOk := TRUE;
                END_IF
                fbSim(stOut := fbControl.stOut);
                fbControl(xStart := rTimer_s < 0.5, stIn := fbSim.stIn);
                fbTexts(eState := fbControl.eState, eFault := fbControl.eFault,
                    iPhase := fbControl.iPhase, iStep := fbControl.iStep);
                xOk := xOk AND fbTexts.sState <> '?' AND fbTexts.sPhase <> '?'
                    AND fbTexts.sStep <> '?'
                    AND (fbControl.iPhase = 2 OR fbControl.rWashTarget_s = 0.0);
                xNext := fbControl.rWashed_s > 60.0 OR rTimer_s > 3000.0;
            5:
                fbCheck(xOk := xOk, sName := 'Screen: every step up to the wash has a text');
            6:
                fbCheck(xOk := fbControl.iPhase = 2 AND fbControl.iStep = 30
                    AND fbControl.rWashed_s = fbControl.fbCaustic.rWashed_s
                    AND fbControl.rWashTarget_s = 600.0,
                    sName := 'Screen: wash time and target of the active phase');
        ELSE
            xDone := TRUE;
        END_CASE
        IF xNext THEN
            iStep := iStep + 1;
            rTimer_s := 0.0;
        END_IF
    END_IF
END_FOR
END_PROGRAM
