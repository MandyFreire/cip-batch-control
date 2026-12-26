// Recipe parameters of the pre-rinse phase.
TYPE ST_PreRinseParams :
STRUCT
    rFillLevel_L : REAL := 200.0;       // tank volume before the rinse starts
    rTopUpLow_L : REAL := 150.0;        // start topping up below this volume
    rTopUpHigh_L : REAL := 250.0;       // stop topping up above this volume
    rRinseVolume_L : REAL := 300.0;     // volume to send through the vessel
    rPumpSpeed_pct : REAL := 80.0;
    rMinFlow_Lmin : REAL := 70.0;       // below this the spray ball does not cover the wall
    rLowFlowDelay_s : REAL := 10.0;
    rFillTimeout_s : REAL := 180.0;
    rPathTimeout_s : REAL := 15.0;
    rDrainTime_s : REAL := 45.0;        // vessel drain-down after the pump stops
END_STRUCT
END_TYPE
