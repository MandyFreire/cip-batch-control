// Turns states, phases, steps and faults into the texts of the operator screen.
FUNCTION_BLOCK FB_OperatorTexts
VAR_INPUT
    eState : E_PackMLState := E_PackMLState.IDLE;
    eFault : E_FaultCode := E_FaultCode.NONE;
    iPhase : INT;               // as in FB_CipControl
    iStep : INT;                // step of the active phase
END_VAR
VAR_OUTPUT
    sState : STRING(80);
    sPhase : STRING(80);
    sStep : STRING(80);
    sFault : STRING(80);
END_VAR

CASE eState OF
    E_PackMLState.STOPPED: sState := 'STOPPED';
    E_PackMLState.IDLE: sState := 'IDLE';
    E_PackMLState.EXECUTE: sState := 'EXECUTE';
    E_PackMLState.STOPPING: sState := 'STOPPING';
    E_PackMLState.ABORTING: sState := 'ABORTING';
    E_PackMLState.ABORTED: sState := 'ABORTED';
    E_PackMLState.HOLDING: sState := 'HOLDING';
    E_PackMLState.HELD: sState := 'HELD';
    E_PackMLState.UNHOLDING: sState := 'UNHOLDING';
    E_PackMLState.COMPLETE: sState := 'COMPLETE';
ELSE
    sState := '?';
END_CASE

CASE iPhase OF
    0: sPhase := 'None';
    1: sPhase := 'Pre-rinse';
    2: sPhase := 'Caustic wash';
    3: sPhase := 'Intermediate rinse';
    4: sPhase := 'Acid wash';
    5: sPhase := 'Final rinse';
    6: sPhase := 'All phases done';
ELSE
    sPhase := '?';
END_CASE

sStep := '?';
IF iPhase = 0 OR iPhase = 6 THEN
    sStep := '-';
ELSE
    CASE iStep OF
        0: sStep := 'Empty the tank';
        5: sStep := 'Fill with water';
        10: sStep := 'Open the path';
    ELSE
        IF iPhase = 2 OR iPhase = 4 THEN
            CASE iStep OF
                20: sStep := 'Dose';
                25: sStep := 'Heat';
                30: sStep := 'Wash';
                40: sStep := 'Drain vessel and tank';
                50: sStep := 'Close the valves';
            END_CASE
        ELSE
            CASE iStep OF
                20: sStep := 'Rinse to drain';
                30: sStep := 'Drain the vessel';
                40: sStep := 'Close the valves';
            END_CASE
        END_IF
    END_CASE
END_IF

CASE eFault OF
    E_FaultCode.NONE: sFault := 'No fault';
    E_FaultCode.FILL_TIMEOUT: sFault := 'Tank fill took too long';
    E_FaultCode.PATH_TIMEOUT: sFault := 'Valve path did not open';
    E_FaultCode.LOW_FLOW: sFault := 'Low supply flow';
    E_FaultCode.PUMP_FAULT: sFault := 'Pump P-100 fault';
    E_FaultCode.VALVE_FAULT: sFault := 'Valve fault';
    E_FaultCode.PUMP_INTERLOCK: sFault := 'Pump interlock';
    E_FaultCode.EMPTY_TIMEOUT: sFault := 'Tank did not empty';
    E_FaultCode.NOT_CLEAN: sFault := 'Return water not clean';
    E_FaultCode.DOSE_TIMEOUT: sFault := 'Dosing took too long';
    E_FaultCode.HEAT_TIMEOUT: sFault := 'Heating took too long';
    E_FaultCode.WASH_TIMEOUT: sFault := 'Wash took too long';
ELSE
    sFault := '?';
END_CASE
END_FUNCTION_BLOCK
