(* FB_Pump — пуск/стоп насоса с самоблокировкой, разрешением и таймаутом ОС.
   xStart — по фронту (R_TRIG); xStop — пока TRUE, сбрасывает пуск;
   xReset — снимает xFault, если причина ушла. *)
FUNCTION_BLOCK FB_Pump
VAR_INPUT
    xStart        : BOOL;
    xStop         : BOOL;
    xReset        : BOOL;
    xInterlock    : BOOL := TRUE;   (* TRUE = пуск разрешён *)
    xRunFb        : BOOL;           (* обратная связь «работает» *)
    tStartTimeout : TIME := T#5S;
END_VAR
VAR_OUTPUT
    xRunCmd       : BOOL;
    xRunning      : BOOL;
    xFault        : BOOL;
END_VAR
VAR
    xLatch        : BOOL;
    rtrStart      : R_TRIG;
    tonStart      : TON;
END_VAR

rtrStart(CLK := xStart);
IF rtrStart.Q THEN
    xLatch := TRUE;
END_IF;
IF xStop THEN
    xLatch := FALSE;
END_IF;
IF xReset THEN
    xFault := FALSE;
END_IF;

xRunCmd := xLatch AND xInterlock AND NOT xFault;
tonStart(IN := xRunCmd AND NOT xRunFb, PT := tStartTimeout);
IF tonStart.Q THEN
    xFault := TRUE;
    xRunCmd := FALSE;
END_IF;

xRunning := xRunFb;
END_FUNCTION_BLOCK
