// Chemical wash in recirculation: fill, dose, heat, wash, then empty the skid.
// Used for the caustic wash and the acid wash.
FUNCTION_BLOCK FB_PhaseWash
VAR_INPUT
    xStart : BOOL;
    xHold : BOOL;
    xRestart : BOOL;
    xStop : BOOL;
    xAbort : BOOL;
    xReset : BOOL;
    stParams : ST_WashParams;
    stStatus : ST_SkidStatus;
END_VAR
VAR_OUTPUT
    eState : E_PhaseState := E_PhaseState.IDLE;
    eFault : E_FaultCode := E_FaultCode.NONE;
    stRequest : ST_SkidRequest;
    iStep : INT;                // step inside RUNNING, kept during a hold
    rWashed_s : REAL;           // valid wash time so far
    xInRange : BOOL;            // temperature, concentration and flow are all good
END_VAR
VAR
    fbCore : FB_PhaseCore;
    fbReset : R_TRIG;
    xDone : BOOL;
    xHeat : BOOL;
    xDose : BOOL;
    rDose_s : REAL;             // position in the dose-and-wait cycle
    rStep_s : REAL;             // time in the current step
    rState_s : REAL;            // time in the current state
    rLowFlow_s : REAL;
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
xInRange := FALSE;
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
        rWashed_s := 0.0;
        rStep_s := 0.0;
        rDose_s := 0.0;
        rLowFlow_s := 0.0;
        xHeat := FALSE;

    E_PhaseState.RUNNING:
        rStep_s := rStep_s + GVL_Const.rDt_s;
        CASE iStep OF
            0:  // empty the tank
                stRequest.xEmptyTank := TRUE;
                IF stStatus.rLevel_L < GVL_Const.rTankEmpty_L THEN
                    iStep := 5;
                    rStep_s := 0.0;
                ELSIF rStep_s > stParams.rEmptyTimeout_s THEN
                    eFault := E_FaultCode.EMPTY_TIMEOUT;
                    rStep_s := 0.0;
                END_IF

            5:  // fill with water
                stRequest.xFill := TRUE;
                IF stStatus.rLevel_L >= stParams.rFillLevel_L THEN
                    iStep := 10;
                    rStep_s := 0.0;
                ELSIF rStep_s > stParams.rFillTimeout_s THEN
                    eFault := E_FaultCode.FILL_TIMEOUT;
                    rStep_s := 0.0;
                END_IF

            10: // open the loop: tank, vessel and back
                stRequest.xSupply := TRUE;
                stRequest.xRecirc := TRUE;
                IF stStatus.xSupplyOpen AND stStatus.xRecircOpen THEN
                    iStep := 20;
                    rStep_s := 0.0;
                ELSIF rStep_s > stParams.rPathTimeout_s THEN
                    eFault := E_FaultCode.PATH_TIMEOUT;
                    rStep_s := 0.0;
                END_IF

            20, 25, 30: // 20 = dose, 25 = heat, 30 = wash. The loop runs in all three
                stRequest.xSupply := TRUE;
                stRequest.xRecirc := TRUE;
                stRequest.rPumpSpeed_pct := stParams.rPumpSpeed_pct;

                // Concentration: short dose, wait for mixing, measure again.
                rDose_s := rDose_s + GVL_Const.rDt_s;
                IF rDose_s >= stParams.rDosePulse_s + stParams.rDoseWait_s THEN
                    rDose_s := 0.0;
                    xDose := stStatus.rReturnCond_mScm < stParams.rCondMin_mScm;
                END_IF
                IF xDose AND rDose_s < stParams.rDosePulse_s THEN
                    stRequest.xAcid := stParams.xAcid;
                    stRequest.xCaustic := NOT stParams.xAcid;
                END_IF

                // Temperature: on-off steam between the minimum and the stop value.
                IF stStatus.rTankTemp_C >= stParams.rTempStop_C THEN
                    xHeat := FALSE;
                ELSIF stStatus.rTankTemp_C < stParams.rTempMin_C + 1.0 THEN
                    xHeat := TRUE;
                END_IF
                stRequest.xSteam := xHeat;

                IF stStatus.rFlow_Lmin < stParams.rMinFlow_Lmin THEN
                    rLowFlow_s := rLowFlow_s + GVL_Const.rDt_s;
                ELSE
                    rLowFlow_s := 0.0;
                END_IF

                xInRange := stStatus.rReturnTemp_C >= stParams.rTempMin_C
                    AND stStatus.rReturnCond_mScm >= stParams.rCondMin_mScm
                    AND stStatus.rFlow_Lmin >= stParams.rMinFlow_Lmin;

                IF NOT stStatus.xPumpPermit THEN
                    eFault := E_FaultCode.PUMP_INTERLOCK;
                ELSIF rLowFlow_s > stParams.rLowFlowDelay_s THEN
                    eFault := E_FaultCode.LOW_FLOW;
                ELSIF iStep = 20 THEN
                    IF stStatus.rReturnCond_mScm >= stParams.rCondMin_mScm THEN
                        iStep := 25;
                        rStep_s := 0.0;
                    ELSIF rStep_s > stParams.rDoseTimeout_s THEN
                        eFault := E_FaultCode.DOSE_TIMEOUT;
                        rStep_s := 0.0;
                    END_IF
                ELSIF iStep = 25 THEN
                    IF xInRange THEN
                        iStep := 30;
                        rStep_s := 0.0;
                    ELSIF rStep_s > stParams.rHeatTimeout_s THEN
                        eFault := E_FaultCode.HEAT_TIMEOUT;
                        rStep_s := 0.0;
                    END_IF
                ELSE
                    IF xInRange THEN
                        rWashed_s := rWashed_s + GVL_Const.rDt_s;
                    END_IF
                    IF rWashed_s >= stParams.rWashTime_s THEN
                        iStep := 40;
                        rStep_s := 0.0;
                    ELSIF rStep_s > stParams.rWashTimeout_s THEN
                        eFault := E_FaultCode.WASH_TIMEOUT;
                        rStep_s := 0.0;
                    END_IF
                END_IF

            40: // pump off, send the vessel and the tank to drain
                stRequest.xDrain := TRUE;
                stRequest.xEmptyTank := TRUE;
                IF rStep_s >= stParams.rDrainTime_s
                    AND stStatus.rLevel_L < GVL_Const.rTankEmpty_L THEN
                    iStep := 50;
                    rStep_s := 0.0;
                ELSIF rStep_s > stParams.rEmptyTimeout_s THEN
                    eFault := E_FaultCode.EMPTY_TIMEOUT;
                    rStep_s := 0.0;
                END_IF

            50: // complete only with every valve confirmed closed
                xDone := stStatus.xAllClosed;
        END_CASE

    E_PhaseState.HOLDING:
        // Pump first; the loop closes only after the pump has stopped.
        stRequest.xSupply := NOT stStatus.xPumpStopped;
        stRequest.xRecirc := NOT stStatus.xPumpStopped;
        rLowFlow_s := 0.0;
        rDose_s := 0.0;
        xDose := FALSE;
        // A stuck valve must not trap the phase here: it ends HELD with the fault shown.
        xDone := (stStatus.xPumpStopped AND stStatus.xAllClosed)
            OR rState_s > stParams.rPathTimeout_s;

    E_PhaseState.HELD:
        ; // everything off, step and wash time kept

    E_PhaseState.RESTARTING:
        // Rebuild the path that the interrupted step needs, then resume it.
        CASE iStep OF
            0, 5, 50:
                xDone := TRUE;
            10, 20, 25, 30:
                stRequest.xSupply := TRUE;
                stRequest.xRecirc := TRUE;
                xDone := stStatus.xSupplyOpen AND stStatus.xRecircOpen;
            40:
                stRequest.xDrain := TRUE;
                xDone := stStatus.xDrainOpen;
        END_CASE
        IF NOT xDone AND rState_s > stParams.rPathTimeout_s THEN
            eFault := E_FaultCode.PATH_TIMEOUT;
        END_IF

    E_PhaseState.STOPPING:
        // Controlled end: pump off, drain the vessel and the chemical, then close.
        stRequest.xDrain := rState_s < stParams.rDrainTime_s;
        stRequest.xEmptyTank := stStatus.rLevel_L > GVL_Const.rTankEmpty_L;
        xDone := (rState_s >= stParams.rDrainTime_s AND stStatus.xPumpStopped
            AND stStatus.xAllClosed)
            OR rState_s > stParams.rEmptyTimeout_s;

    E_PhaseState.ABORTING:
        // Everything off at once.
        xDone := (stStatus.xPumpStopped AND stStatus.xAllClosed)
            OR rState_s > stParams.rPathTimeout_s;
END_CASE
END_FUNCTION_BLOCK
