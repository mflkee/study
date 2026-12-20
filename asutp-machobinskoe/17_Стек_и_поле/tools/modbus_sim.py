#!/usr/bin/env python3
"""Minimal Modbus TCP simulator for the ASU TP lab.

Three unit IDs emulate three controllers so Alpha.SCADA can show them all:

  unit 1 -> ABAC
  unit 2 -> Siemens S7-1200
  unit 3 -> SUPCON (DCS/SIS emulation, not real software)

Registers (per unit):
  input registers 0..4  : level, pressure, temperature, flow, current
  holding registers 0..9: setpoints/commands (writable)
  coils 0..7            : commands/status
  discrete inputs 0..7  : status

Run:
  python modbus_sim.py            # 0.0.0.0:5020
  python modbus_sim.py 5021

No external dependencies. Lab only.
"""
import math
import socket
import struct
import sys
import threading
import time

PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 5020
UNITS = (1, 2, 3)
LOCK = threading.Lock()

# unit -> arrays
STATE = {
    u: {
        "ir": [0] * 64,
        "hr": [0] * 64,
        "coils": [0] * 16,
        "di": [0] * 16,
    }
    for u in UNITS
}


def simulate() -> None:
    while True:
        t = time.time()
        with LOCK:
            for i, u in enumerate(UNITS):
                s = STATE[u]
                phase = i * 1.7
                s["ir"][0] = int(50 + 35 * math.sin(t / 20 + phase))      # level, %
                s["ir"][1] = int((8 + 4 * math.sin(t / 13 + phase)) * 100)  # pressure, x100 bar
                s["ir"][2] = int(60 + 25 * math.sin(t / 31 + phase))      # temperature, C
                s["ir"][3] = int(40 + 30 * math.sin(t / 17 + phase))      # flow, m3/h
                s["ir"][4] = int(20 + 15 * math.sin(t / 9 + phase))       # current, A
                s["di"][0] = 1 if s["coils"][0] else 0                    # pump run
                s["di"][1] = 1 if s["coils"][1] else 0                    # valve open
                s["di"][2] = 1 if s["ir"][0] > 85 else 0                  # LSHH
                s["di"][3] = 1 if s["ir"][1] > 1200 else 0                # PSHH
                s["di"][4] = 0                                            # ESD
                s["coils"][8] = 1 if (s["di"][2] or s["di"][3]) else 0    # alarm lamp
        time.sleep(0.5)


def exception(fc: int, code: int) -> bytes:
    return bytes([fc | 0x80, code])


def pack_bits(values):
    out = bytearray()
    byte = 0
    for i, v in enumerate(values):
        if v:
            byte |= 1 << (i % 8)
        if i % 8 == 7:
            out.append(byte)
            byte = 0
    if len(values) % 8:
        out.append(byte)
    return bytes(out)


def handle(unit: int, pdu: bytes) -> bytes:
    if unit not in STATE:
        return exception(pdu[0], 2)
    s = STATE[unit]
    fc = pdu[0]

    if fc in (3, 4):
        if len(pdu) < 5:
            return exception(fc, 3)
        start, qty = struct.unpack(">HH", pdu[1:5])
        arr = s["hr" if fc == 3 else "ir"]
        if start + qty > len(arr):
            return exception(fc, 2)
        data = b"".join(struct.pack(">H", v) for v in arr[start:start + qty])
        return bytes([fc, len(data)]) + data

    if fc == 6:
        addr, val = struct.unpack(">HH", pdu[1:5])
        if addr >= len(s["hr"]):
            return exception(fc, 2)
        s["hr"][addr] = val
        return pdu[:5]

    if fc == 16:
        addr, qty, bc = struct.unpack(">HHB", pdu[1:6])
        vals = struct.unpack(">" + "H" * qty, pdu[6:6 + 2 * qty])
        if addr + qty > len(s["hr"]) or bc != qty * 2:
            return exception(fc, 2)
        for i, v in enumerate(vals):
            s["hr"][addr + i] = v
        return pdu[:5]

    if fc in (1, 2):
        start, qty = struct.unpack(">HH", pdu[1:5])
        arr = s["coils" if fc == 1 else "di"]
        if start + qty > len(arr):
            return exception(fc, 2)
        data = pack_bits(arr[start:start + qty])
        return bytes([fc, len(data)]) + data

    if fc == 5:
        addr, val = struct.unpack(">HH", pdu[1:5])
        if addr >= len(s["coils"]):
            return exception(fc, 2)
        s["coils"][addr] = 1 if val == 0xFF00 else 0
        return pdu[:5]

    if fc == 15:
        addr, qty, bc = struct.unpack(">HHB", pdu[1:6])
        if addr + qty > len(s["coils"]):
            return exception(fc, 2)
        payload = pdu[6:6 + bc]
        for i in range(qty):
            s["coils"][addr + i] = (payload[i // 8] >> (i % 8)) & 1
        return pdu[:5]

    return exception(fc, 1)


def client(conn: socket.socket, addr) -> None:
    try:
        while True:
            header = conn.recv(7)
            if len(header) < 7:
                return
            tx, proto, length, unit = struct.unpack(">HHHB", header)
            pdu = b""
            need = length - 1
            while len(pdu) < need:
                chunk = conn.recv(need - len(pdu))
                if not chunk:
                    return
                pdu += chunk
            with LOCK:
                resp = handle(unit, pdu)
            out = struct.pack(">HHHB", tx, proto, len(resp) + 1, unit) + resp
            conn.sendall(out)
    except OSError:
        pass
    finally:
        conn.close()


def main() -> None:
    threading.Thread(target=simulate, daemon=True).start()
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("0.0.0.0", PORT))
    srv.listen(8)
    print(f"Modbus TCP simulator on 0.0.0.0:{PORT}, units {UNITS}")
    try:
        while True:
            conn, addr = srv.accept()
            print(f"connect {addr}")
            threading.Thread(target=client, args=(conn, addr), daemon=True).start()
    except KeyboardInterrupt:
        print("\nstop")


if __name__ == "__main__":
    main()
