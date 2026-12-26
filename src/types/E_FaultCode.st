{attribute 'qualified_only'}
{attribute 'strict'}
// First-out cause of an automatic hold.
TYPE E_FaultCode :
(
    NONE := 0,
    FILL_TIMEOUT := 1,
    PATH_TIMEOUT := 2,
    LOW_FLOW := 3,
    PUMP_FAULT := 4,
    VALVE_FAULT := 5,
    PUMP_INTERLOCK := 6,
    EMPTY_TIMEOUT := 7,
    NOT_CLEAN := 8,
    DOSE_TIMEOUT := 9,
    HEAT_TIMEOUT := 10,
    WASH_TIMEOUT := 11
) INT;
END_TYPE
