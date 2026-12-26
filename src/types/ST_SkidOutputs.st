// Signals from the controller to the field (or to FB_CipSim).
// All valves are spring-return, fail-closed: FALSE is the safe state.
TYPE ST_SkidOutputs :
STRUCT
    xXV101 : BOOL;              // water fill
    xXV102 : BOOL;              // caustic concentrate dosing
    xXV103 : BOOL;              // acid concentrate dosing
    xXV104 : BOOL;              // steam to tank heater
    xXV105 : BOOL;              // tank bottom drain
    xXV110 : BOOL;              // supply to the vessel
    xXV120 : BOOL;              // return to drain
    xXV121 : BOOL;              // return to CIP tank
    xP100_Run : BOOL;           // supply pump
    rP100_Speed_pct : REAL;     // supply pump speed [%]
END_STRUCT
END_TYPE
