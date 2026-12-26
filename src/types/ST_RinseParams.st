// Recipe parameters of a rinse phase.
TYPE ST_RinseParams :
STRUCT
    rFillLevel_L : REAL := 200.0;       // tank volume before the rinse starts
    rTopUpLow_L : REAL := 150.0;        // start topping up below this volume
    rTopUpHigh_L : REAL := 250.0;       // stop topping up above this volume
    rRinseVolume_L : REAL := 300.0;     // minimum volume to send through the vessel
    rMaxVolume_L : REAL := 1500.0;      // still not clean after this volume: fault
    rCondLimit_mScm : REAL := 0.0;      // return conductivity to reach, 0 = not checked
    rCondHold_s : REAL := 0.0;          // time below the limit
    rEmptyTimeout_s : REAL := 300.0;
    rPumpSpeed_pct : REAL := 80.0;
    rMinFlow_Lmin : REAL := 70.0;       // below this the spray ball does not cover the wall
    rLowFlowDelay_s : REAL := 10.0;
    rFillTimeout_s : REAL := 180.0;
    rPathTimeout_s : REAL := 15.0;
    rDrainTime_s : REAL := 45.0;        // vessel drain-down after the pump stops
END_STRUCT
END_TYPE
