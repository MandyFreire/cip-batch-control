// Alarm list of the CIP skid.
FUNCTION_BLOCK FB_CipAlarms
VAR_INPUT
    eFault : E_FaultCode := E_FaultCode.NONE;
    rLevel_L : REAL;
    xAck : BOOL;                // acknowledges every alarm
END_VAR
VAR_OUTPUT
    xAnyActive : BOOL;
    xHorn : BOOL;               // something has not been acknowledged
END_VAR
VAR
    fbValve : FB_Alarm;
    fbPump : FB_Alarm;
    fbLowFlow : FB_Alarm;
    fbInterlock : FB_Alarm;
    fbNotClean : FB_Alarm;
    fbTimeout : FB_Alarm;
    fbTankHigh : FB_Alarm;
END_VAR

fbValve(xCondition := eFault = E_FaultCode.VALVE_FAULT, xAck := xAck);
fbPump(xCondition := eFault = E_FaultCode.PUMP_FAULT, xAck := xAck);
fbLowFlow(xCondition := eFault = E_FaultCode.LOW_FLOW, xAck := xAck);
fbInterlock(xCondition := eFault = E_FaultCode.PUMP_INTERLOCK, xAck := xAck);
fbNotClean(xCondition := eFault = E_FaultCode.NOT_CLEAN, xAck := xAck);
fbTimeout(xCondition := eFault = E_FaultCode.FILL_TIMEOUT OR eFault = E_FaultCode.PATH_TIMEOUT
    OR eFault = E_FaultCode.EMPTY_TIMEOUT OR eFault = E_FaultCode.DOSE_TIMEOUT
    OR eFault = E_FaultCode.HEAT_TIMEOUT OR eFault = E_FaultCode.WASH_TIMEOUT, xAck := xAck);
fbTankHigh(xCondition := rLevel_L >= GVL_Const.rTankHighHigh_L, xAck := xAck);

xAnyActive := fbValve.xActive
    OR fbPump.xActive
    OR fbLowFlow.xActive
    OR fbInterlock.xActive
    OR fbNotClean.xActive
    OR fbTimeout.xActive
    OR fbTankHigh.xActive;
xHorn := fbValve.xUnacked
    OR fbPump.xUnacked
    OR fbLowFlow.xUnacked
    OR fbInterlock.xUnacked
    OR fbNotClean.xUnacked
    OR fbTimeout.xUnacked
    OR fbTankHigh.xUnacked;
END_FUNCTION_BLOCK
