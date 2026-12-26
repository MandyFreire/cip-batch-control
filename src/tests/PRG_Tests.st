// Acceptance tests of the pre-rinse phase, run against the simulated skid.
// Works on the soft PLC and in tools/run_tests.py. Finished when xDone is TRUE;
// the result is in fbCheck.iPassed, fbCheck.iFailed and fbCheck.sFirstFailed.
PROGRAM PRG_Tests
VAR
    fbControl : FB_CipControl;
    fbSim : FB_CipSim;
    fbCheck : FB_Check;
    iScansPerCycle : INT := 100;
    iScenario : INT := 1;
    iStep : INT;
    rTimer_s : REAL;            // simulated time in the current step
    rMark : REAL;
    xNext : BOOL;
    xDone : BOOL;
    xStuckStart : BOOL;
    xCmdStart : BOOL;
    xCmdHold : BOOL;
    xCmdRestart : BOOL;
    xCmdStop : BOOL;
    xCmdAbort : BOOL;
    xCmdReset : BOOL;
    i : INT;
END_VAR

FOR i := 1 TO iScansPerCycle DO
    IF NOT xDone THEN
        fbSim(stOut := fbControl.stOut);
        fbSim.xInit := FALSE;
        fbControl(
            xStart := xCmdStart OR xStuckStart,
            xHold := xCmdHold,
            xRestart := xCmdRestart,
            xStop := xCmdStop,
            xAbort := xCmdAbort,
            xReset := xCmdReset,
            stIn := fbSim.stIn);
        // Commands are one-scan pulses.
        xCmdStart := FALSE;
        xCmdHold := FALSE;
        xCmdRestart := FALSE;
        xCmdStop := FALSE;
        xCmdAbort := FALSE;
        xCmdReset := FALSE;

        rTimer_s := rTimer_s + GVL_Const.rDt_s;
        xNext := FALSE;

        CASE iScenario OF
            1:  // Normal run
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.eState = E_PhaseState.COMPLETE OR rTimer_s > 600.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.COMPLETE,
                                sName := 'Normal run: completes');
                            xNext := TRUE;
                        END_IF
                    2:
                        fbCheck(xOk := fbSim.rDrained_L > 285.0 AND fbSim.rDrained_L < 310.0,
                            sName := 'Normal run: sends the target volume to drain');
                        xNext := TRUE;
                    3:
                        fbCheck(xOk := fbSim.rSoil < 0.05,
                            sName := 'Normal run: removes 95 % of the loose soil');
                        xNext := TRUE;
                    4:
                        fbCheck(xOk := NOT fbControl.stOut.xP100_Run AND NOT fbControl.stOut.xXV101 AND NOT fbControl.stOut.xXV110 AND NOT fbControl.stOut.xXV120 AND NOT fbControl.stOut.xXV121,
                            sName := 'Normal run: ends with everything off');
                        xNext := TRUE;
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            2:  // Hold and restart
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.fbPreRinse.rRinsed_L > 100.0 OR rTimer_s > 400.0 THEN
                            fbCheck(xOk := fbControl.fbPreRinse.rRinsed_L > 100.0,
                                sName := 'Hold and restart: reaches the rinse');
                            xNext := TRUE;
                        END_IF
                    2:
                        xCmdHold := TRUE;
                        xNext := TRUE;
                    3:
                        IF fbControl.eState = E_PhaseState.HELD OR rTimer_s > 15.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.HELD,
                                sName := 'Hold and restart: reaches HELD');
                            xNext := TRUE;
                        END_IF
                    4:
                        fbCheck(xOk := NOT fbControl.stOut.xP100_Run AND NOT fbControl.stOut.xXV101 AND NOT fbControl.stOut.xXV110 AND NOT fbControl.stOut.xXV120 AND NOT fbControl.stOut.xXV121,
                            sName := 'Hold and restart: HELD has everything off');
                        xNext := TRUE;
                    5:
                        rMark := fbControl.fbPreRinse.rRinsed_L;
                        xNext := TRUE;
                    6:
                        xNext := rTimer_s >= 60.0;
                    7:
                        fbCheck(xOk := fbControl.fbPreRinse.rRinsed_L = rMark,
                            sName := 'Hold and restart: total is frozen while held');
                        xNext := TRUE;
                    8:
                        xCmdRestart := TRUE;
                        xNext := TRUE;
                    9:
                        IF fbControl.eState = E_PhaseState.RUNNING OR rTimer_s > 15.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.RUNNING,
                                sName := 'Hold and restart: returns to RUNNING');
                            xNext := TRUE;
                        END_IF
                    10:
                        fbCheck(xOk := fbControl.fbPreRinse.iStep = 20 AND fbControl.fbPreRinse.rRinsed_L >= rMark,
                            sName := 'Hold and restart: resumes the same step and total');
                        xNext := TRUE;
                    11:
                        IF fbControl.eState = E_PhaseState.COMPLETE OR rTimer_s > 600.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.COMPLETE,
                                sName := 'Hold and restart: completes after the hold');
                            xNext := TRUE;
                        END_IF
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            3:  // Stop
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.fbPreRinse.rRinsed_L > 100.0 OR rTimer_s > 400.0 THEN
                            fbCheck(xOk := fbControl.fbPreRinse.rRinsed_L > 100.0,
                                sName := 'Stop: reaches the rinse');
                            xNext := TRUE;
                        END_IF
                    2:
                        xCmdStop := TRUE;
                        xNext := TRUE;
                    3:
                        xNext := rTimer_s >= 5.0;
                    4:
                        fbCheck(xOk := NOT fbControl.stOut.xP100_Run AND fbControl.stOut.xXV120,
                            sName := 'Stop: pump off, drain still open');
                        xNext := TRUE;
                    5:
                        IF fbControl.eState = E_PhaseState.STOPPED OR rTimer_s > 90.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.STOPPED,
                                sName := 'Stop: reaches STOPPED');
                            xNext := TRUE;
                        END_IF
                    6:
                        fbCheck(xOk := fbSim.rVessel_L < 1.0,
                            sName := 'Stop: vessel is drained');
                        xNext := TRUE;
                    7:
                        fbCheck(xOk := NOT fbControl.stOut.xP100_Run AND NOT fbControl.stOut.xXV101 AND NOT fbControl.stOut.xXV110 AND NOT fbControl.stOut.xXV120 AND NOT fbControl.stOut.xXV121,
                            sName := 'Stop: STOPPED has everything off');
                        xNext := TRUE;
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            4:  // Abort
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.fbPreRinse.rRinsed_L > 100.0 OR rTimer_s > 400.0 THEN
                            fbCheck(xOk := fbControl.fbPreRinse.rRinsed_L > 100.0,
                                sName := 'Abort: reaches the rinse');
                            xNext := TRUE;
                        END_IF
                    2:
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    3:
                        xNext := rTimer_s >= 0.3;
                    4:
                        fbCheck(xOk := NOT fbControl.stOut.xP100_Run AND NOT fbControl.stOut.xXV101 AND NOT fbControl.stOut.xXV110 AND NOT fbControl.stOut.xXV120 AND NOT fbControl.stOut.xXV121,
                            sName := 'Abort: outputs off within 0.3 s');
                        xNext := TRUE;
                    5:
                        IF fbControl.eState = E_PhaseState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.ABORTED,
                                sName := 'Abort: reaches ABORTED');
                            xNext := TRUE;
                        END_IF
                    6:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    7:
                        xNext := rTimer_s >= 1.0;
                    8:
                        fbCheck(xOk := fbControl.eState = E_PhaseState.ABORTED,
                            sName := 'Abort: start is ignored before a reset');
                        xNext := TRUE;
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            5:  // Command priority
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.fbPreRinse.rRinsed_L > 100.0 OR rTimer_s > 400.0 THEN
                            fbCheck(xOk := fbControl.fbPreRinse.rRinsed_L > 100.0,
                                sName := 'Command priority: reaches the rinse');
                            xNext := TRUE;
                        END_IF
                    2:
                        xCmdHold := TRUE;
                        xCmdStop := TRUE;
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    3:
                        xNext := rTimer_s >= 0.2;
                    4:
                        fbCheck(xOk := fbControl.eState = E_PhaseState.ABORTING,
                            sName := 'Command priority: abort wins over stop and hold');
                        xNext := TRUE;
                    5:
                        IF fbControl.eState = E_PhaseState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.ABORTED,
                                sName := 'Command priority: reaches ABORTED');
                            xNext := TRUE;
                        END_IF
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            6:  // Illegal commands
                CASE iStep OF
                    0:
                        xCmdRestart := TRUE;
                        xNext := TRUE;
                    1:
                        xNext := rTimer_s >= 0.5;
                    2:
                        fbCheck(xOk := fbControl.eState = E_PhaseState.IDLE,
                            sName := 'Illegal commands: restart is ignored in IDLE');
                        xNext := TRUE;
                    3:
                        xCmdHold := TRUE;
                        xNext := TRUE;
                    4:
                        xNext := rTimer_s >= 0.5;
                    5:
                        fbCheck(xOk := fbControl.eState = E_PhaseState.IDLE,
                            sName := 'Illegal commands: hold is ignored in IDLE');
                        xNext := TRUE;
                    6:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    7:
                        IF fbControl.fbPreRinse.rRinsed_L > 100.0 OR rTimer_s > 400.0 THEN
                            fbCheck(xOk := fbControl.fbPreRinse.rRinsed_L > 100.0,
                                sName := 'Illegal commands: reaches the rinse');
                            xNext := TRUE;
                        END_IF
                    8:
                        xCmdReset := TRUE;
                        xNext := TRUE;
                    9:
                        xNext := rTimer_s >= 0.5;
                    10:
                        fbCheck(xOk := fbControl.eState = E_PhaseState.RUNNING,
                            sName := 'Illegal commands: reset is ignored in RUNNING');
                        xNext := TRUE;
                    11:
                        xCmdHold := TRUE;
                        xNext := TRUE;
                    12:
                        IF fbControl.eState = E_PhaseState.HELD OR rTimer_s > 15.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.HELD,
                                sName := 'Illegal commands: reaches HELD');
                            xNext := TRUE;
                        END_IF
                    13:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    14:
                        xNext := rTimer_s >= 0.5;
                    15:
                        fbCheck(xOk := fbControl.eState = E_PhaseState.HELD,
                            sName := 'Illegal commands: start is ignored in HELD');
                        xNext := TRUE;
                    16:
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    17:
                        IF fbControl.eState = E_PhaseState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.ABORTED,
                                sName := 'Illegal commands: aborts from HELD');
                            xNext := TRUE;
                        END_IF
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            7:  // Stuck start button
                CASE iStep OF
                    0:
                        xStuckStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.eState = E_PhaseState.COMPLETE OR rTimer_s > 600.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.COMPLETE,
                                sName := 'Stuck start button: completes');
                            xNext := TRUE;
                        END_IF
                    2:
                        xCmdReset := TRUE;
                        xNext := TRUE;
                    3:
                        xNext := rTimer_s >= 5.0;
                    4:
                        fbCheck(xOk := fbControl.eState = E_PhaseState.IDLE,
                            sName := 'Stuck start button: does not start again by itself');
                        xNext := TRUE;
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            8:  // Low flow
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.fbPreRinse.rRinsed_L > 100.0 OR rTimer_s > 400.0 THEN
                            fbCheck(xOk := fbControl.fbPreRinse.rRinsed_L > 100.0,
                                sName := 'Low flow: reaches the rinse');
                            xNext := TRUE;
                        END_IF
                    2:
                        fbSim.xBlockedLine := TRUE;
                        xNext := TRUE;
                    3:
                        IF fbControl.eState = E_PhaseState.HELD OR rTimer_s > 30.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.HELD,
                                sName := 'Low flow: holds by itself');
                            xNext := TRUE;
                        END_IF
                    4:
                        fbCheck(xOk := fbControl.eFault = E_FaultCode.LOW_FLOW,
                            sName := 'Low flow: reports LOW_FLOW');
                        xNext := TRUE;
                    5:
                        xCmdRestart := TRUE;
                        xNext := TRUE;
                    6:
                        xNext := rTimer_s >= 0.1;
                    7:
                        fbCheck(xOk := fbControl.eState = E_PhaseState.HELD,
                            sName := 'Low flow: restart is refused with the fault active');
                        xNext := TRUE;
                    8:
                        fbSim.xBlockedLine := FALSE;
                        xNext := TRUE;
                    9:
                        xCmdReset := TRUE;
                        xNext := TRUE;
                    10:
                        xNext := rTimer_s >= 0.5;
                    11:
                        xCmdRestart := TRUE;
                        xNext := TRUE;
                    12:
                        IF fbControl.eState = E_PhaseState.COMPLETE OR rTimer_s > 600.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.COMPLETE,
                                sName := 'Low flow: completes after the repair');
                            xNext := TRUE;
                        END_IF
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            9:  // Supply valve jammed closed
                CASE iStep OF
                    0:
                        fbSim.xJamXV110 := TRUE;
                        xNext := TRUE;
                    1:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    2:
                        IF fbControl.eState = E_PhaseState.HELD OR rTimer_s > 300.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.HELD,
                                sName := 'Supply valve jammed closed: holds by itself');
                            xNext := TRUE;
                        END_IF
                    3:
                        fbCheck(xOk := fbControl.eFault = E_FaultCode.VALVE_FAULT,
                            sName := 'Supply valve jammed closed: reports VALVE_FAULT');
                        xNext := TRUE;
                    4:
                        fbCheck(xOk := fbSim.rDrained_L = 0.0,
                            sName := 'Supply valve jammed closed: the pump never ran');
                        xNext := TRUE;
                    5:
                        fbSim.xJamXV110 := FALSE;
                        xNext := TRUE;
                    6:
                        xCmdReset := TRUE;
                        xNext := TRUE;
                    7:
                        xNext := rTimer_s >= 0.5;
                    8:
                        xCmdRestart := TRUE;
                        xNext := TRUE;
                    9:
                        IF fbControl.eState = E_PhaseState.COMPLETE OR rTimer_s > 600.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.COMPLETE,
                                sName := 'Supply valve jammed closed: completes after the repair');
                            xNext := TRUE;
                        END_IF
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            10:  // Drain valve jammed open
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.fbPreRinse.rRinsed_L > 100.0 OR rTimer_s > 400.0 THEN
                            fbCheck(xOk := fbControl.fbPreRinse.rRinsed_L > 100.0,
                                sName := 'Drain valve jammed open: reaches the rinse');
                            xNext := TRUE;
                        END_IF
                    2:
                        fbSim.xJamXV120 := TRUE;
                        xNext := TRUE;
                    3:
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    4:
                        IF fbControl.eState = E_PhaseState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.ABORTED,
                                sName := 'Drain valve jammed open: abort ends with a stuck valve');
                            xNext := TRUE;
                        END_IF
                    5:
                        fbCheck(xOk := fbControl.fbXV120.xFault,
                            sName := 'Drain valve jammed open: the valve fault is reported');
                        xNext := TRUE;
                    6:
                        fbSim.xJamXV120 := FALSE;
                        xNext := TRUE;
                    7:
                        xNext := rTimer_s >= 3.0;
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            11:  // Pump trip
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.fbPreRinse.rRinsed_L > 100.0 OR rTimer_s > 400.0 THEN
                            fbCheck(xOk := fbControl.fbPreRinse.rRinsed_L > 100.0,
                                sName := 'Pump trip: reaches the rinse');
                            xNext := TRUE;
                        END_IF
                    2:
                        fbSim.xPumpTrip := TRUE;
                        xNext := TRUE;
                    3:
                        IF fbControl.eState = E_PhaseState.HELD OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.HELD,
                                sName := 'Pump trip: holds by itself');
                            xNext := TRUE;
                        END_IF
                    4:
                        fbCheck(xOk := fbControl.eFault = E_FaultCode.PUMP_FAULT,
                            sName := 'Pump trip: reports PUMP_FAULT');
                        xNext := TRUE;
                    5:
                        fbSim.xPumpTrip := FALSE;
                        xNext := TRUE;
                    6:
                        xCmdStop := TRUE;
                        xNext := TRUE;
                    7:
                        IF fbControl.eState = E_PhaseState.STOPPED OR rTimer_s > 90.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.STOPPED,
                                sName := 'Pump trip: stops from HELD');
                            xNext := TRUE;
                        END_IF
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            12:  // Water supply lost
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.fbPreRinse.rRinsed_L > 100.0 OR rTimer_s > 400.0 THEN
                            fbCheck(xOk := fbControl.fbPreRinse.rRinsed_L > 100.0,
                                sName := 'Water supply lost: reaches the rinse');
                            xNext := TRUE;
                        END_IF
                    2:
                        fbSim.xNoWater := TRUE;
                        fbControl.stParams.rRinseVolume_L := 2000.0;
                        xNext := TRUE;
                    3:
                        IF fbControl.eState = E_PhaseState.HELD OR rTimer_s > 400.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.HELD,
                                sName := 'Water supply lost: holds by itself');
                            xNext := TRUE;
                        END_IF
                    4:
                        fbCheck(xOk := fbSim.stIn.rLT100_L > 20.0,
                            sName := 'Water supply lost: the tank is not pumped dry');
                        fbCheck(xOk := fbControl.eFault = E_FaultCode.PUMP_INTERLOCK,
                            sName := 'Water supply lost: reports PUMP_INTERLOCK');
                        xNext := TRUE;
                    5:
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    6:
                        IF fbControl.eState = E_PhaseState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.ABORTED,
                                sName := 'Water supply lost: aborts from HELD');
                            xNext := TRUE;
                        END_IF
                    7:
                        fbSim.xNoWater := FALSE;
                        fbControl.stParams.rRinseVolume_L := 300.0;
                        xNext := TRUE;
                    8:
                        xNext := rTimer_s >= 3.0;
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            13:  // Fill timeout
                CASE iStep OF
                    0:
                        fbControl.stParams.rFillLevel_L := 440.0;
                        fbControl.stParams.rFillTimeout_s := 60.0;
                        xNext := TRUE;
                    1:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    2:
                        IF fbControl.eState = E_PhaseState.HELD OR rTimer_s > 90.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.HELD,
                                sName := 'Fill timeout: holds by itself');
                            xNext := TRUE;
                        END_IF
                    3:
                        fbCheck(xOk := fbControl.eFault = E_FaultCode.FILL_TIMEOUT,
                            sName := 'Fill timeout: reports FILL_TIMEOUT');
                        xNext := TRUE;
                    4:
                        xCmdReset := TRUE;
                        xNext := TRUE;
                    5:
                        xNext := rTimer_s >= 0.5;
                    6:
                        xCmdRestart := TRUE;
                        xNext := TRUE;
                    7:
                        xNext := rTimer_s >= 5.0;
                    8:
                        fbCheck(xOk := fbControl.eState = E_PhaseState.RUNNING,
                            sName := 'Fill timeout: resumes filling');
                        xNext := TRUE;
                    9:
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    10:
                        IF fbControl.eState = E_PhaseState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.ABORTED,
                                sName := 'Fill timeout: aborts');
                            xNext := TRUE;
                        END_IF
                    11:
                        fbControl.stParams.rFillLevel_L := 200.0;
                        fbControl.stParams.rFillTimeout_s := 180.0;
                        xNext := TRUE;
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            14:  // Fill valve jammed open
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbSim.stIn.xXV101_Open AND fbControl.fbPreRinse.iStep = 20 OR rTimer_s > 400.0 THEN
                            fbCheck(xOk := fbSim.stIn.xXV101_Open AND fbControl.fbPreRinse.iStep = 20,
                                sName := 'Fill valve jammed open: tops up during the rinse');
                            xNext := TRUE;
                        END_IF
                    2:
                        fbSim.xJamXV101 := TRUE;
                        fbControl.stParams.rRinseVolume_L := 2000.0;
                        xNext := TRUE;
                    3:
                        IF fbControl.eState = E_PhaseState.HELD OR rTimer_s > 400.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.HELD,
                                sName := 'Fill valve jammed open: holds by itself');
                            xNext := TRUE;
                        END_IF
                    4:
                        fbCheck(xOk := fbControl.eFault = E_FaultCode.VALVE_FAULT,
                            sName := 'Fill valve jammed open: reports VALVE_FAULT');
                        xNext := TRUE;
                    5:
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    6:
                        IF fbControl.eState = E_PhaseState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.ABORTED,
                                sName := 'Fill valve jammed open: aborts from HELD');
                            xNext := TRUE;
                        END_IF
                    7:
                        fbSim.xJamXV101 := FALSE;
                        fbControl.stParams.rRinseVolume_L := 300.0;
                        xNext := TRUE;
                    8:
                        xNext := rTimer_s >= 3.0;
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            15:  // Supply valve closes during the rinse
                CASE iStep OF
                    0:
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.fbPreRinse.rRinsed_L > 100.0 OR rTimer_s > 400.0 THEN
                            fbCheck(xOk := fbControl.fbPreRinse.rRinsed_L > 100.0,
                                sName := 'Supply valve loses air: reaches the rinse');
                            xNext := TRUE;
                        END_IF
                    2:
                        fbSim.xNoAirXV110 := TRUE;
                        xNext := TRUE;
                    3:
                        xNext := rTimer_s >= 0.5;
                    4:
                        fbCheck(xOk := NOT fbControl.stOut.xP100_Run,
                            sName := 'Supply valve loses air: pump stops within 0.5 s');
                        xNext := TRUE;
                    5:
                        IF fbControl.eState = E_PhaseState.HELD OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.HELD,
                                sName := 'Supply valve loses air: holds by itself');
                            xNext := TRUE;
                        END_IF
                    6:
                        fbCheck(xOk := fbControl.eFault = E_FaultCode.PUMP_INTERLOCK,
                            sName := 'Supply valve loses air: reports PUMP_INTERLOCK');
                        xNext := TRUE;
                    7:
                        fbSim.xNoAirXV110 := FALSE;
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    8:
                        IF fbControl.eState = E_PhaseState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.ABORTED,
                                sName := 'Supply valve loses air: aborts from HELD');
                            xNext := TRUE;
                        END_IF
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            16:  // Recipe asks for more than the tank can hold
                CASE iStep OF
                    0:
                        fbControl.stParams.rFillLevel_L := 480.0;
                        fbControl.stParams.rFillTimeout_s := 300.0;
                        xCmdStart := TRUE;
                        xNext := TRUE;
                    1:
                        IF fbControl.eState = E_PhaseState.HELD OR rTimer_s > 400.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.HELD,
                                sName := 'Overfill: holds by itself');
                            xNext := TRUE;
                        END_IF
                    2:
                        fbCheck(xOk := fbSim.stIn.rLT100_L < 460.0,
                            sName := 'Overfill: level stays below 460 L');
                        xNext := TRUE;
                    3:
                        xCmdAbort := TRUE;
                        xNext := TRUE;
                    4:
                        IF fbControl.eState = E_PhaseState.ABORTED OR rTimer_s > 20.0 THEN
                            fbCheck(xOk := fbControl.eState = E_PhaseState.ABORTED,
                                sName := 'Overfill: aborts from HELD');
                            xNext := TRUE;
                        END_IF
                    5:
                        fbControl.stParams.rFillLevel_L := 200.0;
                        fbControl.stParams.rFillTimeout_s := 180.0;
                        xNext := TRUE;
                ELSE
                    IF iStep < 1000 THEN
                        iStep := 1000;
                    END_IF
                END_CASE
            ELSE
                xDone := TRUE;
        END_CASE

        // Common end of a scenario: back to IDLE with a clean plant.
        IF iStep = 1000 THEN
            xStuckStart := FALSE;
            xCmdReset := TRUE;
            iStep := 1001;
            rTimer_s := 0.0;
        ELSIF iStep = 1001 THEN
            IF rTimer_s > 1.0 THEN
                fbCheck(xOk := fbControl.eState = E_PhaseState.IDLE AND fbControl.eFault = E_FaultCode.NONE,
                    sName := 'Reset returns to IDLE without faults');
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
