// Recipe parameters of a chemical wash phase.
TYPE ST_WashParams :
STRUCT
    xAcid : BOOL;                       // FALSE = caustic, TRUE = acid
    rFillLevel_L : REAL := 200.0;
    rCondMin_mScm : REAL := 48.0;       // concentration, read as return conductivity
    rTempMin_C : REAL := 75.0;          // return temperature
    rTempStop_C : REAL := 78.0;         // tank temperature that closes the steam
    rWashTime_s : REAL := 600.0;        // counts only while everything is in range
    rPumpSpeed_pct : REAL := 80.0;
    rMinFlow_Lmin : REAL := 70.0;
    rLowFlowDelay_s : REAL := 10.0;
    rDosePulse_s : REAL := 5.0;         // dose, then wait for mixing and measure
    rDoseWait_s : REAL := 25.0;
    rFillTimeout_s : REAL := 180.0;
    rPathTimeout_s : REAL := 15.0;
    rDoseTimeout_s : REAL := 900.0;
    rHeatTimeout_s : REAL := 1500.0;
    rWashTimeout_s : REAL := 1800.0;
    rDrainTime_s : REAL := 45.0;
    rEmptyTimeout_s : REAL := 300.0;
END_STRUCT
END_TYPE
