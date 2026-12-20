(* FB_AI — масштабирование аналогового входа 4..20 мА.
   RawMin/RawMax — сырые коды АЦП для 4 и 20 мА (5530..27648),
   PVMin/PVMax — диапазон измеряемой величины.
   Raw < WireBreakRaw означает обрыв линии. *)
FUNCTION_BLOCK FB_AI
VAR_INPUT
    Raw         : INT;
    RawMin      : INT := 5530;
    RawMax      : INT := 27648;
    PVMin       : REAL := 0.0;
    PVMax       : REAL := 10.0;
    WireBreakRaw: INT := 5000;
    SimEnable   : BOOL := FALSE;
    SimValue    : REAL := 0.0;
END_VAR
VAR_OUTPUT
    PV          : REAL;
    Bad         : BOOL;
END_VAR
VAR
    rRaw        : REAL;
    iRawClamped : INT;
END_VAR

IF SimEnable THEN
    PV := SimValue;
    Bad := FALSE;
    RETURN;
END_IF;

Bad := Raw < WireBreakRaw;

IF RawMax <= RawMin THEN
    PV := PVMin;
    Bad := TRUE;
    RETURN;
END_IF;

iRawClamped := LIMIT(RawMin, Raw, RawMax);
rRaw := INT_TO_REAL(iRawClamped - RawMin);
PV := PVMin + rRaw / INT_TO_REAL(RawMax - RawMin) * (PVMax - PVMin);
END_FUNCTION_BLOCK
