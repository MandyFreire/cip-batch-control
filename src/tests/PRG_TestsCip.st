// Acceptance tests of the whole skid: recipe, phases, interlocks and alarms.
// Works on the soft PLC and in tools/run_tests.py.
PROGRAM PRG_TestsCip
VAR
    fbControl : FB_CipControl;
    fbDirect : FB_Equipment;    // for the interlock tests, without a phase
    fbSim : FB_CipSim;
    fbAlarms : FB_CipAlarms;
    fbCheck : FB_Check;
    iScansPerCycle : INT := 200;
    iScenario : INT := 1;
    iStep : INT;
    rTimer_s : REAL;            // simulated time in the current step
    rMark : REAL;
    rCausticTime_s : REAL;      // values seen while the phases were running
    rAcidTime_s : REAL;
    rLastCond : REAL;
    xMixed : BOOL;              // caustic and acid were in the tank together
    xBothReturns : BOOL;        // both return valves were off their closed switch
    xNext : BOOL;
    xDone : BOOL;
    xDirect : BOOL;
    stRequest : ST_SkidRequest;
    stNoRequest : ST_SkidRequest;
    xCmdStart : BOOL;
    xCmdHold : BOOL;
    xCmdRestart : BOOL;
    xCmdStop : BOOL;
    xCmdAbort : BOOL;
    xCmdReset : BOOL;
    xCmdAck : BOOL;
    i : INT;
END_VAR

FOR i := 1 TO iScansPerCycle DO
    IF NOT xDone THEN
        IF xDirect THEN
            fbSim(stOut := fbDirect.stOut);
            fbDirect(stRequest := stRequest, stIn := fbSim.stIn);
        ELSE
            fbSim(stOut := fbControl.stOut);
            fbControl(
                xStart := xCmdStart,
                xHold := xCmdHold,
                xRestart := xCmdRestart,
                xStop := xCmdStop,
                xAbort := xCmdAbort,
                xReset := xCmdReset,
                stIn := fbSim.stIn);
        END_IF
        fbSim.xInit := FALSE;
        fbAlarms(eFault := fbControl.eFault, rLevel_L := fbSim.stIn.rLT100_L, xAck := xCmdAck);
        // Commands are one-scan pulses.
        xCmdStart := FALSE;
        xCmdHold := FALSE;
        xCmdRestart := FALSE;
        xCmdStop := FALSE;
        xCmdAbort := FALSE;
        xCmdReset := FALSE;
        xCmdAck := FALSE;

        rCausticTime_s := MAX(rCausticTime_s, fbControl.fbCaustic.rWashed_s);
        rAcidTime_s := MAX(rAcidTime_s, fbControl.fbAcid.rWashed_s);
        IF fbControl.iPhase = 5 AND fbControl.fbFinalRinse.iStep = 20 THEN
            rLastCond := fbSim.stIn.rAT100_mScm;
        END_IF
        IF fbSim.rTankCaustic_kg > 0.05 AND fbSim.rTankAcid_kg > 0.05 THEN
            xMixed := TRUE;
        END_IF
        IF NOT fbSim.stIn.xXV120_Closed AND NOT fbSim.stIn.xXV121_Closed THEN
            xBothReturns := TRUE;
        END_IF

        rTimer_s := rTimer_s + GVL_Const.rDt_s;
        xNext := FALSE;

        CASE iScenario OF
            1:  // Full CIP
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.iPhase = 2 OR rTimer_s > 900.0 THEN
                            fbCheck(xOk := fbControl.iPhase = 2,
                                sName := 'Full CIP: pre-rinse done');
                            xNext := TRUE;
                        END_IF
                    2:
                        IF fbControl.iPhase = 3 OR rTimer_s > 3600.0 THEN
                            fbCheck(xOk := fbControl.iPhase = 3,
                                sName := 'Full CIP: caustic wash done');
                            xNext := TRUE;
                        END_IF
                    3:
                        fbCheck(xOk := rCausticTime_s >= 600.0,
                            sName := 'Full CIP: caustic wash lasted 600 valid seconds');
                        xNext := TRUE;
                    4:
                        IF fbControl.iPhase = 4 OR rTimer_s > 1800.0 THEN
                            fbCheck(xOk := fbControl.iPhase = 4,
                                sName := 'Full CIP: intermediate rinse done');
                            xNext := TRUE;
                        END_IF
                    5:
                        IF fbControl.iPhase = 5 OR rTimer_s > 3600.0 THEN
                            fbCheck(xOk := fbControl.iPhase = 5,
                                sName := 'Full CIP: acid wash done');
                            xNext := TRUE;
                        END_IF
                    6:
                        fbCheck(xOk := rAcidTime_s >= 300.0,
                            sName := 'Full CIP: acid wash lasted 300 valid seconds');
                        xNext := TRUE;
                    7:
                        IF fbControl.eState = E_PackMLState.COMPLETE OR rTimer_s > 1800.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.COMPLETE,
                                sName := 'Full CIP: completes');
                            xNext := TRUE;
                        END_IF
                    8:
                        fbCheck(xOk := rLastCond < 0.02,
                            sName := 'Full CIP: final rinse water is below 0.02 mS/cm');
                        xNext := TRUE;
                    9:
                        fbCheck(xOk := fbSim.rSoil < 0.001,
                            sName := 'Full CIP: soil is gone');
                        xNext := TRUE;
                    10:
                        fbCheck(xOk := NOT fbControl.stOut.xP100_Run AND NOT fbControl.stOut.xXV104 AND fbControl.fbEquipment.stStatus.xAllClosed,
                            sName := 'Full CIP: ends with everything off');
                        xNext := TRUE;
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            2:  // Hold in the wash
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.iPhase = 2 AND fbControl.fbCaustic.rWashed_s > 60.0 OR rTimer_s > 3000.0 THEN
                            fbCheck(xOk := fbControl.iPhase = 2 AND fbControl.fbCaustic.rWashed_s > 60.0,
                                sName := 'Hold in the wash: reaches the caustic wash');
                            xNext := TRUE;
                        END_IF
                    2:
                        xCmdHold := TRUE;
                        xNext := TRUE;
                    3:
                        IF fbControl.eState = E_PackMLState.HELD OR rTimer_s > 15.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.HELD,
                                sName := 'Hold in the wash: reaches HELD');
                            xNext := TRUE;
                        END_IF
                    4:
                        fbCheck(xOk := NOT fbControl.stOut.xP100_Run AND NOT fbControl.stOut.xXV104 AND fbControl.fbEquipment.stStatus.xAllClosed,
                            sName := 'Hold in the wash: pump, steam and valves are off');
                        xNext := TRUE;
                    5:
                        rMark := fbControl.fbCaustic.rWashed_s;
                        xNext := TRUE;
                    6:
                        xNext := rTimer_s >= 60.0;
                    7:
                        fbCheck(xOk := fbControl.fbCaustic.rWashed_s = rMark,
                            sName := 'Hold in the wash: wash time is frozen');
                        xNext := TRUE;
                    8:
                        xCmdRestart := TRUE;
                        xNext := TRUE;
                    9:
                        IF fbControl.eState = E_PackMLState.EXECUTE OR rTimer_s > 15.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.EXECUTE,
                                sName := 'Hold in the wash: resumes');
                            xNext := TRUE;
                        END_IF
                    10:
                        IF fbControl.fbCaustic.rWashed_s > rMark + 10.0 OR rTimer_s > 300.0 THEN
                            fbCheck(xOk := fbControl.fbCaustic.rWashed_s > rMark + 10.0,
                                sName := 'Hold in the wash: wash time continues');
                            xNext := TRUE;
                        END_IF
                    11:
                        IF fbControl.iPhase = 3 OR rTimer_s > 1800.0 THEN
                            fbCheck(xOk := fbControl.iPhase = 3,
                                sName := 'Hold in the wash: finishes the wash');
                            xNext := TRUE;
                        END_IF
                    12:
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    13:
                        IF fbControl.eState = E_PackMLState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.ABORTED,
                                sName := 'Hold in the wash: aborts');
                            xNext := TRUE;
                        END_IF
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            3:  // Steam lost in the wash
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.iPhase = 2 AND fbControl.fbCaustic.rWashed_s > 60.0 OR rTimer_s > 3000.0 THEN
                            fbCheck(xOk := fbControl.iPhase = 2 AND fbControl.fbCaustic.rWashed_s > 60.0,
                                sName := 'Steam lost in the wash: reaches the caustic wash');
                            xNext := TRUE;
                        END_IF
                    2:
                        fbSim.xNoSteam := TRUE;
                        xNext := TRUE;
                    3:
                        IF fbControl.fbCaustic.iStep = 30 AND NOT fbControl.fbCaustic.xInRange OR rTimer_s > 600.0 THEN
                            fbCheck(xOk := fbControl.fbCaustic.iStep = 30 AND NOT fbControl.fbCaustic.xInRange,
                                sName := 'Steam lost in the wash: goes out of range');
                            xNext := TRUE;
                        END_IF
                    4:
                        rMark := fbControl.fbCaustic.rWashed_s;
                        xNext := TRUE;
                    5:
                        xNext := rTimer_s >= 60.0;
                    6:
                        fbCheck(xOk := fbControl.fbCaustic.rWashed_s = rMark,
                            sName := 'Steam lost in the wash: cold time does not count');
                        xNext := TRUE;
                    7:
                        fbSim.xNoSteam := FALSE;
                        xNext := TRUE;
                    8:
                        IF fbControl.iPhase = 3 OR rTimer_s > 1800.0 THEN
                            fbCheck(xOk := fbControl.iPhase = 3,
                                sName := 'Steam lost in the wash: finishes after the steam is back');
                            xNext := TRUE;
                        END_IF
                    9:
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    10:
                        IF fbControl.eState = E_PackMLState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.ABORTED,
                                sName := 'Steam lost in the wash: aborts');
                            xNext := TRUE;
                        END_IF
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            4:  // No steam
                CASE iStep OF
                    0:
                        fbSim.xNoSteam := TRUE;
                        xNext := TRUE;
                    1:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    2:
                        IF fbControl.eState = E_PackMLState.HELD OR rTimer_s > 4000.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.HELD,
                                sName := 'No steam: holds by itself');
                            xNext := TRUE;
                        END_IF
                    3:
                        fbCheck(xOk := fbControl.eFault = E_FaultCode.HEAT_TIMEOUT,
                            sName := 'No steam: reports HEAT_TIMEOUT');
                        xNext := TRUE;
                    4:
                        fbSim.xNoSteam := FALSE;
                        xNext := TRUE;
                    5:
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    6:
                        IF fbControl.eState = E_PackMLState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.ABORTED,
                                sName := 'No steam: aborts');
                            xNext := TRUE;
                        END_IF
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            5:  // No caustic
                CASE iStep OF
                    0:
                        fbSim.xNoCaustic := TRUE;
                        xNext := TRUE;
                    1:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    2:
                        IF fbControl.eState = E_PackMLState.HELD OR rTimer_s > 3000.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.HELD,
                                sName := 'No caustic: holds by itself');
                            xNext := TRUE;
                        END_IF
                    3:
                        fbCheck(xOk := fbControl.eFault = E_FaultCode.DOSE_TIMEOUT,
                            sName := 'No caustic: reports DOSE_TIMEOUT');
                        xNext := TRUE;
                    4:
                        fbSim.xNoCaustic := FALSE;
                        xNext := TRUE;
                    5:
                        xCmdReset := TRUE;
                        xNext := TRUE;
                    6:
                        xNext := rTimer_s >= 0.5;
                    7:
                        xCmdRestart := TRUE;
                        xNext := TRUE;
                    8:
                        IF fbControl.fbCaustic.iStep = 30 OR rTimer_s > 1800.0 THEN
                            fbCheck(xOk := fbControl.fbCaustic.iStep = 30,
                                sName := 'No caustic: goes on after the drum is changed');
                            xNext := TRUE;
                        END_IF
                    9:
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    10:
                        IF fbControl.eState = E_PackMLState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.ABORTED,
                                sName := 'No caustic: aborts');
                            xNext := TRUE;
                        END_IF
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            6:  // Stop in the wash
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.iPhase = 2 AND fbControl.fbCaustic.rWashed_s > 60.0 OR rTimer_s > 3000.0 THEN
                            fbCheck(xOk := fbControl.iPhase = 2 AND fbControl.fbCaustic.rWashed_s > 60.0,
                                sName := 'Stop in the wash: reaches the caustic wash');
                            xNext := TRUE;
                        END_IF
                    2:
                        xCmdStop := TRUE;
                        xNext := TRUE;
                    3:
                        IF fbControl.eState = E_PackMLState.STOPPED OR rTimer_s > 300.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.STOPPED,
                                sName := 'Stop in the wash: reaches STOPPED');
                            xNext := TRUE;
                        END_IF
                    4:
                        fbCheck(xOk := fbSim.stIn.rLT100_L < 3.0 AND fbSim.rVessel_L < 1.0,
                            sName := 'Stop in the wash: chemical is drained');
                        xNext := TRUE;
                    5:
                        fbCheck(xOk := NOT fbControl.stOut.xP100_Run AND NOT fbControl.stOut.xXV104 AND fbControl.fbEquipment.stStatus.xAllClosed,
                            sName := 'Stop in the wash: everything is off');
                        xNext := TRUE;
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            7:  // Start after an abort
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.iPhase = 2 AND fbControl.fbCaustic.rWashed_s > 60.0 OR rTimer_s > 3000.0 THEN
                            fbCheck(xOk := fbControl.iPhase = 2 AND fbControl.fbCaustic.rWashed_s > 60.0,
                                sName := 'Start after an abort: reaches the caustic wash');
                            xNext := TRUE;
                        END_IF
                    2:
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    3:
                        IF fbControl.eState = E_PackMLState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.ABORTED,
                                sName := 'Start after an abort: aborts');
                            xNext := TRUE;
                        END_IF
                    4:
                        fbCheck(xOk := fbSim.rTankCaustic_kg > 1.0,
                            sName := 'Start after an abort: caustic is still in the tank');
                        xNext := TRUE;
                    5:
                        xCmdReset := TRUE;
                        xNext := TRUE;
                    6:
                        xNext := rTimer_s >= 1.0;
                    7:
                        fbCheck(xOk := fbControl.eState = E_PackMLState.IDLE,
                            sName := 'Start after an abort: resets to IDLE');
                        xNext := TRUE;
                    8:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    9:
                        IF fbControl.fbPreRinse.iStep = 20 OR rTimer_s > 600.0 THEN
                            fbCheck(xOk := fbControl.fbPreRinse.iStep = 20,
                                sName := 'Start after an abort: starts again');
                            xNext := TRUE;
                        END_IF
                    10:
                        fbCheck(xOk := fbSim.rTankCaustic_kg < 0.1,
                            sName := 'Start after an abort: the tank was emptied before the rinse');
                        xNext := TRUE;
                    11:
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    12:
                        IF fbControl.eState = E_PackMLState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.ABORTED,
                                sName := 'Start after an abort: aborts again');
                            xNext := TRUE;
                        END_IF
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            8:  // Rinse never clean
                CASE iStep OF
                    0:
                        fbControl.stRecipe.stFinalRinse.rCondLimit_mScm := 0.001;
                        xNext := TRUE;
                    1:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    2:
                        IF fbControl.eState = E_PackMLState.HELD OR rTimer_s > 9000.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.HELD,
                                sName := 'Rinse never clean: holds by itself');
                            xNext := TRUE;
                        END_IF
                    3:
                        fbCheck(xOk := fbControl.eFault = E_FaultCode.NOT_CLEAN AND fbControl.iPhase = 5,
                            sName := 'Rinse never clean: reports NOT_CLEAN in the final rinse');
                        xNext := TRUE;
                    4:
                        fbControl.stRecipe.stFinalRinse.rCondLimit_mScm := 0.02;
                        xNext := TRUE;
                    5:
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    6:
                        IF fbControl.eState = E_PackMLState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.ABORTED,
                                sName := 'Rinse never clean: aborts');
                            xNext := TRUE;
                        END_IF
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            9:  // Abort between two phases
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.fbPreRinse.eState = E_PhaseState.COMPLETE OR rTimer_s > 900.0 THEN
                            fbCheck(xOk := fbControl.fbPreRinse.eState = E_PhaseState.COMPLETE,
                                sName := 'Abort between two phases: catches the gap');
                            xNext := TRUE;
                        END_IF
                    2:
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    3:
                        IF fbControl.eState = E_PackMLState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.ABORTED,
                                sName := 'Abort between two phases: the abort is not lost');
                            xNext := TRUE;
                        END_IF
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            10:  // Alarm
                CASE iStep OF
                    0:
                        fbSim.xJamXV110 := TRUE;
                        xNext := TRUE;
                    1:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    2:
                        IF fbControl.eState = E_PackMLState.HELD OR rTimer_s > 400.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.HELD,
                                sName := 'Alarm: holds by itself');
                            xNext := TRUE;
                        END_IF
                    3:
                        fbCheck(xOk := fbAlarms.fbValve.xActive AND fbAlarms.xHorn,
                            sName := 'Alarm: valve alarm and horn');
                        xNext := TRUE;
                    4:
                        xCmdAck := TRUE;
                        xNext := TRUE;
                    5:
                        xNext := rTimer_s >= 0.2;
                    6:
                        fbCheck(xOk := fbAlarms.fbValve.xActive AND NOT fbAlarms.xHorn,
                            sName := 'Alarm: acknowledge stops the horn, the alarm stays');
                        xNext := TRUE;
                    7:
                        fbSim.xJamXV110 := FALSE;
                        xCmdReset := TRUE;
                        xNext := TRUE;
                    8:
                        xNext := rTimer_s >= 0.5;
                    9:
                        fbCheck(xOk := NOT fbAlarms.xAnyActive,
                            sName := 'Alarm: alarm clears after the reset');
                        xNext := TRUE;
                    10:
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    11:
                        IF fbControl.eState = E_PackMLState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PackMLState.ABORTED,
                                sName := 'Alarm: aborts');
                            xNext := TRUE;
                        END_IF
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            11:  // Interlock: chemicals
                CASE iStep OF
                    0:
                        xDirect := TRUE;
                        stRequest.xFill := TRUE;
                        xNext := TRUE;
                    1:
                        xNext := rTimer_s >= 60.0;
                    2:
                        stRequest.xFill := FALSE;
                        stRequest.xCaustic := TRUE;
                        xNext := TRUE;
                    3:
                        xNext := rTimer_s >= 10.0;
                    4:
                        stRequest.xCaustic := FALSE;
                        stRequest.xAcid := TRUE;
                        xNext := TRUE;
                    5:
                        xNext := rTimer_s >= 10.0;
                    6:
                        fbCheck(xOk := fbSim.rTankAcid_kg = 0.0 AND fbSim.rTankCaustic_kg > 0.1,
                            sName := 'Interlock: chemicals: acid is locked out while caustic is in the tank');
                        xNext := TRUE;
                    7:
                        stRequest.xAcid := FALSE;
                        stRequest.xEmptyTank := TRUE;
                        xNext := TRUE;
                    8:
                        xNext := rTimer_s >= 90.0;
                    9:
                        stRequest.xEmptyTank := FALSE;
                        stRequest.xAcid := TRUE;
                        xNext := TRUE;
                    10:
                        xNext := rTimer_s >= 10.0;
                    11:
                        fbCheck(xOk := fbSim.rTankAcid_kg > 0.1,
                            sName := 'Interlock: chemicals: acid is free again after the tank is emptied');
                        xNext := TRUE;
                    12:
                        stRequest.xAcid := FALSE;
                        stRequest.xCaustic := TRUE;
                        xNext := TRUE;
                    13:
                        xNext := rTimer_s >= 10.0;
                    14:
                        fbCheck(xOk := fbSim.rTankCaustic_kg < 0.05,
                            sName := 'Interlock: chemicals: caustic is locked out while acid is in the tank');
                        xNext := TRUE;
                    15:
                        stRequest.xCaustic := FALSE;
                        xDirect := FALSE;
                        xNext := TRUE;
                    16:
                        xNext := rTimer_s >= 3.0;
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            12:  // Interlock: return valves
                CASE iStep OF
                    0:
                        xDirect := TRUE;
                        stRequest.xRecirc := TRUE;
                        xNext := TRUE;
                    1:
                        xNext := rTimer_s >= 4.0;
                    2:
                        stRequest.xDrain := TRUE;
                        xNext := TRUE;
                    3:
                        xNext := rTimer_s >= 4.0;
                    4:
                        fbCheck(xOk := fbSim.stIn.xXV121_Open AND fbSim.stIn.xXV120_Closed,
                            sName := 'Interlock: return valves: drain stays closed while the return to tank is open');
                        xNext := TRUE;
                    5:
                        stRequest.xRecirc := FALSE;
                        xNext := TRUE;
                    6:
                        xNext := rTimer_s >= 6.0;
                    7:
                        fbCheck(xOk := fbSim.stIn.xXV120_Open AND fbSim.stIn.xXV121_Closed,
                            sName := 'Interlock: return valves: drain opens after the other has closed');
                        xNext := TRUE;
                    8:
                        stRequest.xRecirc := TRUE;
                        xNext := TRUE;
                    9:
                        xNext := rTimer_s >= 4.0;
                    10:
                        fbCheck(xOk := fbSim.stIn.xXV121_Closed,
                            sName := 'Interlock: return valves: return to tank stays closed while the drain is open');
                        xNext := TRUE;
                    11:
                        stRequest.xDrain := FALSE;  // the drain starts to close, it is not closed yet
                        xNext := TRUE;
                    12:
                        xNext := rTimer_s >= 1.0;
                    13:
                        fbCheck(xOk := fbSim.stIn.xXV121_Closed AND NOT fbSim.stIn.xXV120_Closed,
                            sName := 'Interlock: return valves: return waits until the drain has closed');
                        xNext := TRUE;
                    14:
                        stRequest.xRecirc := FALSE;
                        stRequest.xDrain := FALSE;
                        xDirect := FALSE;
                        xNext := TRUE;
                    15:
                        xNext := rTimer_s >= 3.0;
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            13:  // Interlock: steam and fill
                CASE iStep OF
                    0:
                        xDirect := TRUE;
                        stRequest.xFill := TRUE;
                        stRequest.xSteam := TRUE;
                        xNext := TRUE;
                    1:
                        xNext := rTimer_s >= 80.0;
                    2:
                        fbCheck(xOk := fbSim.stIn.rLT100_L > 150.0 AND fbSim.stIn.xXV104_Closed,
                            sName := 'Interlock: steam and fill: no steam while the pump is stopped');
                        xNext := TRUE;
                    3:
                        stRequest.xEmptyTank := TRUE;
                        xNext := TRUE;
                    4:
                        xNext := rTimer_s >= 4.0;
                    5:
                        fbCheck(xOk := fbSim.stIn.xXV105_Closed,
                            sName := 'Interlock: steam and fill: tank drain stays closed while filling');
                        xNext := TRUE;
                    6:
                        stRequest.xFill := FALSE;
                        stRequest.xSteam := FALSE;
                        stRequest.xEmptyTank := FALSE;
                        xDirect := FALSE;
                        xNext := TRUE;
                    7:
                        xNext := rTimer_s >= 3.0;
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            14:  // Interlock: opposite requests in the same scan
                CASE iStep OF
                    0:
                        xDirect := TRUE;    // the tank drain clears the chemical lockout first
                        stRequest.xEmptyTank := TRUE;
                        xNext := TRUE;
                    1:
                        xNext := rTimer_s >= 30.0;
                    2:
                        stRequest.xEmptyTank := FALSE;
                        stRequest.xDrain := TRUE;
                        stRequest.xRecirc := TRUE;
                        stRequest.xCaustic := TRUE;
                        stRequest.xAcid := TRUE;
                        xNext := TRUE;
                    3:
                        xNext := rTimer_s >= 6.0;
                    4:
                        fbCheck(xOk := fbSim.stIn.xXV120_Open AND fbSim.stIn.xXV121_Closed,
                            sName := 'Interlock: same scan: only the drain opens');
                        xNext := TRUE;
                    5:
                        fbCheck(xOk := fbSim.stIn.xXV102_Open AND fbSim.stIn.xXV103_Closed,
                            sName := 'Interlock: same scan: only one chemical is dosed');
                        xNext := TRUE;
                    6:
                        stRequest := stNoRequest;
                        xNext := TRUE;
                    7:
                        xNext := rTimer_s >= 3.0;
                    8:
                        xDirect := FALSE;
                        xNext := TRUE;
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            ELSE
                fbCheck(xOk := NOT xMixed, sName := 'Always: caustic and acid never meet in the tank');
                fbCheck(xOk := NOT xBothReturns, sName := 'Always: the return valves are never both open');
                xDone := TRUE;
        END_CASE

        // Common end of a scenario: back to IDLE with a clean plant.
        IF iStep = 1000 THEN
            xCmdReset := TRUE;
            xCmdAck := TRUE;
            iStep := 1001;
            rTimer_s := 0.0;
        ELSIF iStep = 1001 THEN
            IF rTimer_s > 1.0 THEN
                fbCheck(xOk := fbControl.eState = E_PackMLState.IDLE AND fbControl.eFault = E_FaultCode.NONE,
                    sName := 'Reset returns the skid to IDLE without faults');
                fbSim.xInit := TRUE;
                iScenario := iScenario + 1;
                iStep := 0;
                rTimer_s := 0.0;
            END_IF
        ELSIF xNext THEN
            iStep := iStep + 1;
            rTimer_s := 0.0;
        END_IF
    END_IF
END_FOR
END_PROGRAM
