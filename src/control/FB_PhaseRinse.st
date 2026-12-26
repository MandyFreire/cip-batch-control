// Rinse: empty the tank, fill it with water and send it once through the vessel to
// drain. Ends on volume, or on volume and return conductivity.
// Used for the pre-rinse, the intermediate rinse and the final rinse.
FUNCTION_BLOCK FB_PhaseRinse
VAR_INPUT
    xStart : BOOL;
    xHold : BOOL;
    xRestart : BOOL;
    xStop : BOOL;
    xAbort : BOOL;
    xReset : BOOL;
    stParams : ST_RinseParams;
    stStatus : ST_SkidStatus;
END_VAR
VAR_OUTPUT
    eState : E_PhaseState := E_PhaseState.IDLE;
    eFault : E_FaultCode := E_FaultCode.NONE;
    stRequest : ST_SkidRequest;
    iStep : INT;                // step inside RUNNING, kept during a hold
    rRinsed_L : REAL;           // volume sent through the vessel
END_VAR
VAR
    fbCore : FB_PhaseCore;
    fbReset : R_TRIG;
    xDone : BOOL;
    xTopUp : BOOL;
    rStep_s : REAL;             // time in the current step
    rState_s : REAL;            // time in the current state
    rLowFlow_s : REAL;
    rCondOk_s : REAL;           // time with the return water below the limit
END_VAR

fbReset(CLK := xReset);
IF fbReset.Q OR eState = E_PhaseState.IDLE THEN
    eFault := E_FaultCode.NONE;
END_IF

// Equipment faults hold the phase from any step. The first cause is kept.
// Not in the reset scan: the equipment modules clear their own latch after this.
IF eFault = E_FaultCode.NONE AND NOT fbReset.Q THEN
    IF stStatus.xValveFault THEN
        eFault := E_FaultCode.VALVE_FAULT;
    ELSIF stStatus.xPumpFault THEN
        eFault := E_FaultCode.PUMP_FAULT;
    END_IF
END_IF

fbCore(
    xStart := xStart,
    xHold := xHold,
    xRestart := xRestart,
    xStop := xStop,
    xAbort := xAbort,
    xReset := xReset,
    xFault := eFault <> E_FaultCode.NONE,
    xStateDone := xDone);
eState := fbCore.eState;

// Every request is rebuilt in each scan: what a state does not ask for is off.
xDone := FALSE;
stRequest.xFill := FALSE;
stRequest.xCaustic := FALSE;
stRequest.xAcid := FALSE;
stRequest.xSteam := FALSE;
stRequest.xEmptyTank := FALSE;
stRequest.xSupply := FALSE;
stRequest.xDrain := FALSE;
stRequest.xRecirc := FALSE;
stRequest.rPumpSpeed_pct := 0.0;

IF fbCore.xEntry THEN
    rState_s := 0.0;
ELSE
    rState_s := rState_s + GVL_Const.rDt_s;
END_IF

CASE eState OF
    E_PhaseState.IDLE:
        iStep := 0;
        rRinsed_L := 0.0;
        rStep_s := 0.0;
        rLowFlow_s := 0.0;
        rCondOk_s := 0.0;
        xTopUp := FALSE;

    E_PhaseState.RUNNING:
        rStep_s := rStep_s + GVL_Const.rDt_s;
        CASE iStep OF
            0:  // get rid of what a previous phase or an abort left in the tank
                stRequest.xEmptyTank := TRUE;
                IF stStatus.rLevel_L < GVL_Const.rTankEmpty_L THEN
                    iStep := 5;
                    rStep_s := 0.0;
                ELSIF rStep_s > stParams.rEmptyTimeout_s THEN
                    eFault := E_FaultCode.EMPTY_TIMEOUT;
                    rStep_s := 0.0;
                END_IF

            5:  // fill the tank
                stRequest.xFill := TRUE;
                IF stStatus.rLevel_L >= stParams.rFillLevel_L THEN
                    iStep := 10;
                    rStep_s := 0.0;
                ELSIF rStep_s > stParams.rFillTimeout_s THEN
                    eFault := E_FaultCode.FILL_TIMEOUT;
                    rStep_s := 0.0;
                END_IF

            10: // open the path through the vessel to drain
                stRequest.xSupply := TRUE;
                stRequest.xDrain := TRUE;
                IF stStatus.xSupplyOpen AND stStatus.xDrainOpen THEN
                    iStep := 20;
                    rStep_s := 0.0;
                ELSIF rStep_s > stParams.rPathTimeout_s THEN
                    eFault := E_FaultCode.PATH_TIMEOUT;
                    rStep_s := 0.0;
                END_IF

            20: // rinse until the volume has passed and the water comes back clean
                stRequest.xSupply := TRUE;
                stRequest.xDrain := TRUE;
                stRequest.rPumpSpeed_pct := stParams.rPumpSpeed_pct;

                IF stStatus.rLevel_L < stParams.rTopUpLow_L THEN
                    xTopUp := TRUE;
                ELSIF stStatus.rLevel_L > stParams.rTopUpHigh_L THEN
                    xTopUp := FALSE;
                END_IF
                stRequest.xFill := xTopUp;

                rRinsed_L := rRinsed_L + stStatus.rFlow_Lmin / 60.0 * GVL_Const.rDt_s;

                IF stStatus.rFlow_Lmin < stParams.rMinFlow_Lmin THEN
                    rLowFlow_s := rLowFlow_s + GVL_Const.rDt_s;
                ELSE
                    rLowFlow_s := 0.0;
                END_IF

                IF stParams.rCondLimit_mScm <= 0.0
                    OR stStatus.rReturnCond_mScm < stParams.rCondLimit_mScm THEN
                    rCondOk_s := rCondOk_s + GVL_Const.rDt_s;
                ELSE
                    rCondOk_s := 0.0;
                END_IF

                IF NOT stStatus.xPumpPermit THEN
                    eFault := E_FaultCode.PUMP_INTERLOCK;
                ELSIF rLowFlow_s > stParams.rLowFlowDelay_s THEN
                    eFault := E_FaultCode.LOW_FLOW;
                ELSIF rRinsed_L >= stParams.rRinseVolume_L AND rCondOk_s >= stParams.rCondHold_s THEN
                    iStep := 30;
                    rStep_s := 0.0;
                ELSIF rRinsed_L > stParams.rMaxVolume_L THEN
                    eFault := E_FaultCode.NOT_CLEAN;
                    rRinsed_L := 0.0;   // a restart allows one more maximum volume
                END_IF

            30: // pump off, let the vessel drain
                stRequest.xDrain := TRUE;
                IF rStep_s >= stParams.rDrainTime_s THEN
                    iStep := 40;
                    rStep_s := 0.0;
                END_IF

            40: // complete only with every valve confirmed closed
                xDone := stStatus.xAllClosed;
        END_CASE

    E_PhaseState.HOLDING:
        // Pump first; the path closes only after the pump has stopped.
        stRequest.xSupply := NOT stStatus.xPumpStopped;
        stRequest.xDrain := NOT stStatus.xPumpStopped;
        rLowFlow_s := 0.0;
        rCondOk_s := 0.0;
        // A stuck valve must not trap the phase here: it ends HELD with the fault shown.
        xDone := (stStatus.xPumpStopped AND stStatus.xAllClosed)
            OR rState_s > stParams.rPathTimeout_s;

    E_PhaseState.HELD:
        ; // everything off, step and totals kept

    E_PhaseState.RESTARTING:
        // Rebuild the path that the interrupted step needs, then resume it.
        CASE iStep OF
            0, 5, 40:
                xDone := TRUE;
            10, 20:
                stRequest.xSupply := TRUE;
                stRequest.xDrain := TRUE;
                xDone := stStatus.xSupplyOpen AND stStatus.xDrainOpen;
            30:
                stRequest.xDrain := TRUE;
                xDone := stStatus.xDrainOpen;
        END_CASE
        IF NOT xDone AND rState_s > stParams.rPathTimeout_s THEN
            eFault := E_FaultCode.PATH_TIMEOUT;
        END_IF

    E_PhaseState.STOPPING:
        // Controlled end: pump off, drain the vessel, then close.
        stRequest.xSupply := NOT stStatus.xPumpStopped;
        stRequest.xDrain := rState_s < stParams.rDrainTime_s;
        xDone := (rState_s >= stParams.rDrainTime_s AND stStatus.xPumpStopped
            AND stStatus.xAllClosed)
            OR rState_s > stParams.rDrainTime_s + stParams.rPathTimeout_s;

    E_PhaseState.ABORTING:
        // Everything off at once.
        xDone := (stStatus.xPumpStopped AND stStatus.xAllClosed)
            OR rState_s > stParams.rPathTimeout_s;
END_CASE
END_FUNCTION_BLOCK
