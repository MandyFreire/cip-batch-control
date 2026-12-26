// Simplified CIP process: tank, supply pump, vessel with spray ball, return line.
// Mass and energy balances with ideal mixing. Good enough to exercise the
// control logic, not to size equipment.
FUNCTION_BLOCK FB_CipSim
VAR_INPUT
    xInit : BOOL;               // reload the initial condition
    stOut : ST_SkidOutputs;     // from the controller
    xJamXV101 : BOOL;           // fault injection
    xJamXV110 : BOOL;
    xJamXV120 : BOOL;
    xNoAirXV110 : BOOL;         // actuator air lost: the spring closes the valve
    xNoCaustic : BOOL;          // concentrate drum empty
    xNoSteam : BOOL;
    xPumpTrip : BOOL;
    xNoWater : BOOL;            // site water supply lost
    xBlockedLine : BOOL;        // supply flow drops to 30 %
END_VAR
VAR_OUTPUT
    stIn : ST_SkidInputs;       // to the controller
    rVessel_L : REAL;
    rDrained_L : REAL;          // total sent to drain through the vessel
    rWaterIn_L : REAL;          // total water taken in
    rSoil : REAL := 1.0;        // loose soil left on the vessel wall, 1 = dirty
END_VAR
VAR
    fbXV101 : FB_SimValve;
    fbXV102 : FB_SimValve;
    fbXV103 : FB_SimValve;
    fbXV104 : FB_SimValve;
    fbXV105 : FB_SimValve;
    fbXV110 : FB_SimValve;
    fbXV120 : FB_SimValve;
    fbXV121 : FB_SimValve;
    rTank_L : REAL := 50.0;
    rTankT_C : REAL := 20.0;
    rTankCaustic_kg : REAL;
    rTankAcid_kg : REAL;
    rTankSoil : REAL;
    rVesselT_C : REAL := 20.0;
    rVesselCaustic_kg : REAL;
    rVesselAcid_kg : REAL;
    rVesselSoil : REAL;
    rFlow_Lmin : REAL;
    rFlowTarget_Lmin : REAL;
    rWater_L : REAL;            // volumes moved in this scan
    rCaustic_L : REAL;
    rAcid_L : REAL;
    rSupply_L : REAL;
    rReturn_L : REAL;
    rFrac : REAL;
    rMoved : REAL;
END_VAR
VAR CONSTANT
    rWaterRate_Lmin : REAL := 150.0;
    rTankDrain_Lmin : REAL := 200.0;
    rDoseRate_Lmin : REAL := 10.0;
    rDoseStrength_kgL : REAL := 0.5;        // kg of chemical per litre of concentrate
    rMaxFlow_Lmin : REAL := 125.0;          // at 100 % speed
    rFlowTau_s : REAL := 1.5;
    rReturnRate_1min : REAL := 5.0;         // gravity return per litre held in the vessel
    rHeater_kW : REAL := 150.0;
    rLoss_kWK : REAL := 0.2;                // heat lost to the room
    rCp_kJLK : REAL := 4.18;
    rAmbient_C : REAL := 20.0;
    rCondWater : REAL := 0.005;             // [mS/cm]
    rCondCaustic : REAL := 50.0;            // [mS/cm per % w/v]
    rCondAcid : REAL := 55.0;               // [mS/cm per % w/v]
    rCondSoil : REAL := 40.0;               // [mS/cm per soil unit per litre]
    rSoilRelease_1s : REAL := 0.02;         // at 100 L/min
END_VAR

IF xInit THEN
    rTank_L := 50.0;
    rTankT_C := rAmbient_C;
    rTankCaustic_kg := 0.0;
    rTankAcid_kg := 0.0;
    rTankSoil := 0.0;
    rVessel_L := 0.0;
    rVesselT_C := rAmbient_C;
    rVesselCaustic_kg := 0.0;
    rVesselAcid_kg := 0.0;
    rVesselSoil := 0.0;
    rFlow_Lmin := 0.0;
    rDrained_L := 0.0;
    rWaterIn_L := 0.0;
    rSoil := 1.0;
END_IF

fbXV101(xCmd := stOut.xXV101, xJam := xJamXV101);
fbXV102(xCmd := stOut.xXV102);
fbXV103(xCmd := stOut.xXV103);
fbXV104(xCmd := stOut.xXV104);
fbXV105(xCmd := stOut.xXV105);
fbXV110(xCmd := stOut.xXV110 AND NOT xNoAirXV110, xJam := xJamXV110);
fbXV120(xCmd := stOut.xXV120, xJam := xJamXV120);
fbXV121(xCmd := stOut.xXV121);

// Pump and supply flow
stIn.xP100_Running := stOut.xP100_Run AND NOT xPumpTrip;
rFlowTarget_Lmin := 0.0;
IF stIn.xP100_Running AND rTank_L > 1.0 THEN
    rFlowTarget_Lmin := rMaxFlow_Lmin * stOut.rP100_Speed_pct / 100.0 * fbXV110.rPos;
    IF xBlockedLine THEN
        rFlowTarget_Lmin := rFlowTarget_Lmin * 0.3;
    END_IF
END_IF
rFlow_Lmin := rFlow_Lmin + (rFlowTarget_Lmin - rFlow_Lmin) * GVL_Const.rDt_s / rFlowTau_s;

// Tank: water, concentrates and steam in
rWater_L := rWaterRate_Lmin / 60.0 * GVL_Const.rDt_s * fbXV101.rPos;
IF xNoWater THEN
    rWater_L := 0.0;
END_IF
rCaustic_L := rDoseRate_Lmin / 60.0 * GVL_Const.rDt_s * fbXV102.rPos;
IF xNoCaustic THEN
    rCaustic_L := 0.0;
END_IF
rAcid_L := rDoseRate_Lmin / 60.0 * GVL_Const.rDt_s * fbXV103.rPos;
rMoved := rWater_L + rCaustic_L + rAcid_L;
rTankT_C := (rTankT_C * rTank_L + rAmbient_C * rMoved) / (rTank_L + rMoved + 0.001);
rTank_L := rTank_L + rMoved;
rWaterIn_L := rWaterIn_L + rWater_L;
rTankCaustic_kg := rTankCaustic_kg + rCaustic_L * rDoseStrength_kgL;
rTankAcid_kg := rTankAcid_kg + rAcid_L * rDoseStrength_kgL;
IF NOT xNoSteam THEN
    rTankT_C := MIN(95.0, rTankT_C
        + rHeater_kW * fbXV104.rPos * GVL_Const.rDt_s / (rCp_kJLK * MAX(rTank_L, 20.0)));
END_IF

rTankT_C := rTankT_C - (rTankT_C - rAmbient_C) * rLoss_kWK * GVL_Const.rDt_s
    / (rCp_kJLK * MAX(rTank_L, 20.0));

// Tank bottom drain
rReturn_L := MIN(rTank_L, rTankDrain_Lmin / 60.0 * GVL_Const.rDt_s * fbXV105.rPos);
rFrac := rReturn_L / MAX(rTank_L, 0.001);
rTank_L := rTank_L - rReturn_L;
rTankCaustic_kg := rTankCaustic_kg * (1.0 - rFrac);
rTankAcid_kg := rTankAcid_kg * (1.0 - rFrac);
rTankSoil := rTankSoil * (1.0 - rFrac);

// Tank to vessel
rSupply_L := MIN(rTank_L, rFlow_Lmin / 60.0 * GVL_Const.rDt_s);
rFrac := rSupply_L / MAX(rTank_L, 0.001);
rVesselT_C := (rVesselT_C * rVessel_L + rTankT_C * rSupply_L) / MAX(rVessel_L + rSupply_L, 0.001);
rVessel_L := rVessel_L + rSupply_L;
rTank_L := rTank_L - rSupply_L;
rMoved := rTankCaustic_kg * rFrac;
rTankCaustic_kg := rTankCaustic_kg - rMoved;
rVesselCaustic_kg := rVesselCaustic_kg + rMoved;
rMoved := rTankAcid_kg * rFrac;
rTankAcid_kg := rTankAcid_kg - rMoved;
rVesselAcid_kg := rVesselAcid_kg + rMoved;
rMoved := rTankSoil * rFrac;
rTankSoil := rTankSoil - rMoved;
rVesselSoil := rVesselSoil + rMoved;

// The spray washes loose soil from the wall
rMoved := rSoil * rSoilRelease_1s * rFlow_Lmin / 100.0 * GVL_Const.rDt_s;
rSoil := rSoil - rMoved;
rVesselSoil := rVesselSoil + rMoved;

// Vessel to drain or back to the tank
rReturn_L := MIN(rVessel_L, rVessel_L * rReturnRate_1min / 60.0 * GVL_Const.rDt_s
    * MAX(fbXV120.rPos, fbXV121.rPos));
rFrac := rReturn_L / MAX(rVessel_L, 0.001);
IF fbXV121.rPos > fbXV120.rPos THEN
    rTankT_C := (rTankT_C * rTank_L + rVesselT_C * rReturn_L) / MAX(rTank_L + rReturn_L, 0.001);
    rTank_L := rTank_L + rReturn_L;
    rTankCaustic_kg := rTankCaustic_kg + rVesselCaustic_kg * rFrac;
    rTankAcid_kg := rTankAcid_kg + rVesselAcid_kg * rFrac;
    rTankSoil := rTankSoil + rVesselSoil * rFrac;
ELSE
    rDrained_L := rDrained_L + rReturn_L;
END_IF
rVessel_L := rVessel_L - rReturn_L;
rVesselCaustic_kg := rVesselCaustic_kg * (1.0 - rFrac);
rVesselAcid_kg := rVesselAcid_kg * (1.0 - rFrac);
rVesselSoil := rVesselSoil * (1.0 - rFrac);

// Instruments
stIn.rLT100_L := rTank_L;
stIn.rTT100_C := rTankT_C;
stIn.rTT101_C := rVesselT_C;
stIn.rFT100_Lmin := rFlow_Lmin;
IF rVessel_L > 0.5 THEN
    stIn.rAT100_mScm := rCondWater
        + (rCondCaustic * rVesselCaustic_kg + rCondAcid * rVesselAcid_kg) * 100.0 / rVessel_L
        + rCondSoil * rVesselSoil / rVessel_L;
ELSE
    stIn.rAT100_mScm := 0.0;    // dry probe
END_IF
stIn.xXV101_Open := fbXV101.xLsOpen;
stIn.xXV101_Closed := fbXV101.xLsClosed;
stIn.xXV102_Open := fbXV102.xLsOpen;
stIn.xXV102_Closed := fbXV102.xLsClosed;
stIn.xXV103_Open := fbXV103.xLsOpen;
stIn.xXV103_Closed := fbXV103.xLsClosed;
stIn.xXV104_Open := fbXV104.xLsOpen;
stIn.xXV104_Closed := fbXV104.xLsClosed;
stIn.xXV105_Open := fbXV105.xLsOpen;
stIn.xXV105_Closed := fbXV105.xLsClosed;
stIn.xXV110_Open := fbXV110.xLsOpen;
stIn.xXV110_Closed := fbXV110.xLsClosed;
stIn.xXV120_Open := fbXV120.xLsOpen;
stIn.xXV120_Closed := fbXV120.xLsClosed;
stIn.xXV121_Open := fbXV121.xLsOpen;
stIn.xXV121_Closed := fbXV121.xLsClosed;
END_FUNCTION_BLOCK
