(* PRG_Main — учебная модель ДНС-1 для soft-PLC.
   Сейчас: заглушка процесса (треугольник давления/уровня), FB_AI,
   насос с самоблокировкой, простые защиты PSHH/LSHH/ESD с фиксацией. *)
PROGRAM PRG_Main
VAR
    fbAI_PT       : FB_AI;
    fbAI_LT       : FB_AI;
    fbPump        : FB_Pump;
    rPhase        : REAL := 0.0;
    rFrac         : REAL;
    rRawPT        : REAL;
    rRawLT        : REAL;
    rSP_PT_HH     : REAL;
    xESD          : BOOL;
    xTripLatch    : BOOL;
END_VAR

(* --- 1. Заглушка поля: давление 0..1.6 МПа, уровень 100..0 % --- *)
rPhase := rPhase + 0.002;   (* при MainTask 20 мс период ~10 с *)
IF rPhase >= 1.0 THEN
    rPhase := rPhase - 1.0;
END_IF;

IF rPhase <= 0.5 THEN
    rFrac := rPhase * 2.0;
ELSE
    rFrac := (1.0 - rPhase) * 2.0;
END_IF;

rRawPT := 5530.0 + rFrac * (27648.0 - 5530.0);
rRawLT := 27648.0 - rFrac * (27648.0 - 5530.0);

fbAI_PT(
    Raw := REAL_TO_INT(rRawPT),
    RawMin := 5530,
    RawMax := 27648,
    PVMin := 0.0,
    PVMax := 1.6
);
fbAI_LT(
    Raw := REAL_TO_INT(rRawLT),
    RawMin := 5530,
    RawMax := 27648,
    PVMin := 0.0,
    PVMax := 100.0
);
GVL_IO.rPT_101_PV := fbAI_PT.PV;
GVL_IO.rLT_101_PV := fbAI_LT.PV;
GVL_IO.rTT_101_PV := 80.0;
GVL_IO.rFT_101_PV := GVL_IO.rLT_101_PV;
IF GVL_IO.xP101_RUN THEN
    GVL_IO.rP101_CUR := 22.5;
ELSE
    GVL_IO.rP101_CUR := 0.0;
END_IF;

(* --- 2. Уставка HH из Alpha (HR0, x1000). 0 = не задано --- *)
IF GVL_Modbus.mwPT_101_HH > 0 THEN
    GVL_Setpoints.rPT_101_HH := INT_TO_REAL(GVL_Modbus.mwPT_101_HH) / 1000.0;
END_IF;
rSP_PT_HH := GVL_Setpoints.rPT_101_HH;

(* --- 3. Защиты и фиксация --- *)
xESD := GVL_Modbus.mxSIM_ESD;
GVL_IO.xHS_101_ESD := xESD;
GVL_IO.xPSHH_101 := GVL_IO.rPT_101_PV > rSP_PT_HH;
GVL_IO.xLSHH_101 := GVL_IO.rLT_101_PV > 90.0;

IF GVL_IO.xPSHH_101 OR GVL_IO.xLSHH_101 OR xESD THEN
    xTripLatch := TRUE;
END_IF;
IF GVL_Modbus.mxRESET AND NOT GVL_IO.xPSHH_101
   AND NOT GVL_IO.xLSHH_101 AND NOT xESD THEN
    xTripLatch := FALSE;
END_IF;

(* --- 4. Насос --- *)
fbPump(
    xStart := GVL_Modbus.mxP101_START,
    xStop := FALSE,
    xReset := GVL_Modbus.mxRESET,
    xInterlock := NOT xTripLatch,
    xRunFb := GVL_IO.xP101_RUN
);
GVL_IO.xP101_RUN := fbPump.xRunCmd;
GVL_IO.xP101_FAULT := fbPump.xFault;
GVL_IO.xALARM_LAMP := xTripLatch OR fbPump.xFault;
GVL_IO.xESD_OUT := xTripLatch;

(* --- 5. Заглушки клапана (появятся с FB_Valve) --- *)
GVL_IO.xLV101_OPEN := FALSE;
GVL_IO.xLV101_CLOSED := FALSE;
END_PROGRAM
