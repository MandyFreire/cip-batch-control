// The whole CIP recipe. Setpoints are design assumptions, not validated values.
TYPE ST_CipRecipe :
STRUCT
    stPreRinse : ST_RinseParams;
    stCaustic : ST_WashParams;
    stInterRinse : ST_RinseParams := (rFillLevel_L := 100.0, rTopUpLow_L := 80.0,
        rTopUpHigh_L := 120.0, rRinseVolume_L := 200.0, rCondLimit_mScm := 1.0,
        rCondHold_s := 10.0);
    stAcid : ST_WashParams := (xAcid := TRUE, rCondMin_mScm := 26.0, rTempMin_C := 60.0,
        rTempStop_C := 63.0, rWashTime_s := 300.0);
    stFinalRinse : ST_RinseParams := (rFillLevel_L := 100.0, rTopUpLow_L := 80.0,
        rTopUpHigh_L := 120.0, rRinseVolume_L := 300.0, rCondLimit_mScm := 0.02,
        rCondHold_s := 60.0);
END_STRUCT
END_TYPE
