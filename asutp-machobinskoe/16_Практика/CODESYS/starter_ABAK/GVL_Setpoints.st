(* GVL_Setpoints — уставки, которые должны переживать перезапуск ПЛК. *)
VAR_GLOBAL RETAIN
    rPT_101_HH      : REAL := 1.2;    (* уставка PAHH, МПа *)
    rLT_101_SP      : REAL := 50.0;   (* уставка уровня, % *)
END_VAR
