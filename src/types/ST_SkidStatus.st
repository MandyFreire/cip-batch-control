// What a phase can see of the equipment.
TYPE ST_SkidStatus :
STRUCT
    rLevel_L : REAL;
    rFlow_Lmin : REAL;
    rTankTemp_C : REAL;
    rReturnTemp_C : REAL;
    rReturnCond_mScm : REAL;
    xPumpStopped : BOOL;
    xPumpPermit : BOOL;         // all pump interlocks healthy
    xPumpFault : BOOL;
    xValveFault : BOOL;
    xAllClosed : BOOL;          // every valve confirmed closed
    xSupplyOpen : BOOL;
    xDrainOpen : BOOL;
    xRecircOpen : BOOL;
END_STRUCT
END_TYPE
