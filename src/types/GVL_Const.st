{attribute 'qualified_only'}
VAR_GLOBAL CONSTANT
    rDt_s : REAL := 0.1;                // duration of one control scan [s]
    rTankLowLow_L : REAL := 30.0;       // pump dry-run protection
    rTankEmpty_L : REAL := 3.0;         // tank counts as empty below this
    rHeaterCover_L : REAL := 100.0;     // steam needs this much liquid
    rTankHighHigh_L : REAL := 450.0;    // overfill protection
    rValveTravelTimeout_s : REAL := 5.0;
    rPumpFeedbackTimeout_s : REAL := 3.0;
END_VAR
