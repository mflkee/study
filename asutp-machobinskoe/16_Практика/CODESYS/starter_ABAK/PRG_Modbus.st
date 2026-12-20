(* PRG_Modbus — раскладка величин процесса в регистры Modbus TCP Slave.
   Вызывается после PRG_Main в PLC_PRG. *)
PROGRAM PRG_Modbus
VAR
END_VAR

(* Input Registers: REAL -> INT с масштабом *)
GVL_Modbus.mwPT_101_PV := REAL_TO_INT(GVL_IO.rPT_101_PV * 1000.0);
GVL_Modbus.mwLT_101_PV := REAL_TO_INT(GVL_IO.rLT_101_PV * 100.0);
GVL_Modbus.mwTT_101_PV := REAL_TO_INT(GVL_IO.rTT_101_PV * 10.0);
GVL_Modbus.mwFT_101_PV := REAL_TO_INT(GVL_IO.rFT_101_PV * 100.0);
GVL_Modbus.mwP101_CUR  := REAL_TO_INT(GVL_IO.rP101_CUR  * 100.0);

(* Discrete Inputs *)
GVL_Modbus.mxP101_RUN     := GVL_IO.xP101_RUN;
GVL_Modbus.mxP101_FAULT   := GVL_IO.xP101_FAULT;
GVL_Modbus.mxLV101_OPEN   := GVL_IO.xLV101_OPEN;
GVL_Modbus.mxLV101_CLOSED := GVL_IO.xLV101_CLOSED;
GVL_Modbus.mxLSHH_101     := GVL_IO.xLSHH_101;
GVL_Modbus.mxPSHH_101     := GVL_IO.xPSHH_101;
GVL_Modbus.mxHS_101_ESD   := GVL_IO.xHS_101_ESD;
GVL_Modbus.mxALARM_LAMP   := GVL_IO.xALARM_LAMP;
END_PROGRAM
