// What a phase can see of the equipment.
TYPE ST_SkidStatus :
STRUCT
    rLevel_L : REAL;
    rFlow_Lmin : REAL;
    rReturnCond_mScm : REAL;
    xPumpStopped : BOOL;
    xPumpPermit : BOOL;         // all pump interlocks healthy
    xPumpFault : BOOL;
    xValveFault : BOOL;
    xFillClosed : BOOL;
    xSupplyOpen : BOOL;
    xSupplyClosed : BOOL;
    xDrainOpen : BOOL;
    xDrainClosed : BOOL;
    xRecircClosed : BOOL;
END_STRUCT
END_TYPE
