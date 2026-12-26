// Signals from the field (or from FB_CipSim) to the controller.
TYPE ST_SkidInputs :
STRUCT
    rLT100_L : REAL;            // CIP tank volume [L]
    rTT100_C : REAL;            // CIP tank temperature [degC]
    rTT101_C : REAL;            // return temperature [degC]
    rFT100_Lmin : REAL;         // supply flow [L/min]
    rAT100_mScm : REAL;         // return conductivity [mS/cm]
    xP100_Running : BOOL;       // supply pump run feedback
    xXV101_Open : BOOL;         // water fill valve, open limit switch
    xXV101_Closed : BOOL;
    xXV102_Open : BOOL;         // caustic dosing
    xXV102_Closed : BOOL;
    xXV103_Open : BOOL;         // acid dosing
    xXV103_Closed : BOOL;
    xXV104_Open : BOOL;         // steam
    xXV104_Closed : BOOL;
    xXV105_Open : BOOL;         // tank bottom drain
    xXV105_Closed : BOOL;
    xXV110_Open : BOOL;         // supply valve to the vessel
    xXV110_Closed : BOOL;
    xXV120_Open : BOOL;         // return valve to drain
    xXV120_Closed : BOOL;
    xXV121_Open : BOOL;         // return valve to CIP tank
    xXV121_Closed : BOOL;
END_STRUCT
END_TYPE
