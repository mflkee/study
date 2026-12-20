(* GVL_Modbus — обмен с Alpha через Modbus TCP Slave (Unit ID 1).
   Области и направления — по 16_Практика/CODESYS/02_Modbus_для_Альфы.md:
     %IW — Input Registers, пишет программа CODESYS, читает Alpha (3x)
     %IX — Discrete Inputs, пишет программа CODESYS, читает Alpha (1x)
     %QX — Coils, пишет Alpha, читает программа CODESYS (0x)
     %QW — Holding Registers, пишет Alpha, читает программа CODESYS (4x)

   Все аналоговые значения передаются INT с масштабом, чтобы не зависеть
   от порядка слов REAL в Alpha. *)
VAR_GLOBAL
    (* --- CODESYS -> Alpha: Input Registers (30001..30005) --- *)
    mwPT_101_PV     AT %IW0 : INT;   (* x1000, МПа (0..1600) *)
    mwLT_101_PV     AT %IW1 : INT;   (* x100, %) *)
    mwTT_101_PV     AT %IW2 : INT;   (* x10, °C *)
    mwFT_101_PV     AT %IW3 : INT;   (* x100, м3/ч *)
    mwP101_CUR      AT %IW4 : INT;   (* x100, А *)

    (* --- CODESYS -> Alpha: Discrete Inputs (10001..10008) --- *)
    mxP101_RUN      AT %IX0.0 : BOOL;
    mxP101_FAULT    AT %IX0.1 : BOOL;
    mxLV101_OPEN    AT %IX0.2 : BOOL;
    mxLV101_CLOSED  AT %IX0.3 : BOOL;
    mxLSHH_101      AT %IX0.4 : BOOL;
    mxPSHH_101      AT %IX0.5 : BOOL;
    mxHS_101_ESD    AT %IX0.6 : BOOL;
    mxALARM_LAMP    AT %IX0.7 : BOOL;

    (* --- Alpha -> CODESYS: Coils (00001..00003) --- *)
    mxP101_START    AT %QX0.0 : BOOL;  (* пуск насоса (импульс/уровень) *)
    mxRESET         AT %QX0.1 : BOOL;  (* квитирование/сброс аварии *)
    mxSIM_ESD       AT %QX0.2 : BOOL;  (* стендовая кнопка ESD *)

    (* --- Alpha -> CODESYS: Holding Registers (40001..40004) --- *)
    mwPT_101_HH     AT %QW0 : INT;   (* x1000, МПа; 0 = не задано *)
    mwLT_101_SP     AT %QW1 : INT;   (* x100, %;   0 = не задано *)
    mwP101_SPEED    AT %QW2 : INT;   (* x100, %, резерв *)
    mwLV101_AO      AT %QW3 : INT;   (* x100, %, резерв *)
END_VAR
