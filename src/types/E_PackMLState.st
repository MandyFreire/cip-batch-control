{attribute 'qualified_only'}
{attribute 'strict'}
// Skid states, with the PackML (ISA-TR88.00.02) names and numbers.
// Only the states this skid uses are listed.
TYPE E_PackMLState :
(
    STOPPED := 2,
    IDLE := 4,
    EXECUTE := 6,
    STOPPING := 7,
    ABORTING := 8,
    ABORTED := 9,
    HOLDING := 10,
    HELD := 11,
    UNHOLDING := 12,
    COMPLETE := 17
) INT;
END_TYPE
