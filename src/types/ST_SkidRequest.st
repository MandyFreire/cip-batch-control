// What a phase asks the equipment to do. Interlocks are applied afterwards.
TYPE ST_SkidRequest :
STRUCT
    xFill : BOOL;
    xCaustic : BOOL;
    xAcid : BOOL;
    xSteam : BOOL;
    xEmptyTank : BOOL;
    xSupply : BOOL;
    xDrain : BOOL;
    xRecirc : BOOL;
    rPumpSpeed_pct : REAL;      // 0 = stopped
END_STRUCT
END_TYPE
