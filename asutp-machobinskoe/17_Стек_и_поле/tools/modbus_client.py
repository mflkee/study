#!/usr/bin/env python3
"""Tiny Modbus TCP client for the lab (simulator or CODESYS Siemens).

Examples (port is optional, default 5020):
  python modbus_client.py 127.0.0.1 1 read 0 5
  python modbus_client.py 127.0.0.1 2 coils 0 8
  python modbus_client.py 127.0.0.1 3 write 10 55

  python modbus_client.py 192.168.122.146 1 input 0 5 502
  python modbus_client.py 192.168.122.146 1 discrete 0 8 502
  python modbus_client.py 192.168.122.146 1 coil 0 1 502
"""
import socket
import struct
import sys


def request(host, unit, pdu, port=5020, timeout=2.0):
    s = socket.create_connection((host, port), timeout=timeout)
    tx = 1
    s.sendall(struct.pack(">HHHB", tx, 0, len(pdu) + 1, unit) + pdu)
    header = s.recv(7)
    tx2, proto, length, unit2 = struct.unpack(">HHHB", header)
    data = b""
    while len(data) < length - 1:
        data += s.recv(length - 1 - len(data))
    s.close()
    return data


def main():
    if len(sys.argv) < 6:
        print(__doc__)
        return 1
    host = sys.argv[1]
    unit = int(sys.argv[2])
    kind = sys.argv[3]
    a = int(sys.argv[4])
    b = int(sys.argv[5])
    port = int(sys.argv[6]) if len(sys.argv) > 6 else 5020

    if kind == "read":
        pdu = struct.pack(">BHH", 3, a, b)
        r = request(host, unit, pdu, port)
        if r[0] & 0x80:
            print("exception", r[1])
            return 2
        count = r[1]
        vals = struct.unpack(">" + "H" * (count // 2), r[2:2 + count])
        print(list(vals))
    elif kind == "input":
        pdu = struct.pack(">BHH", 4, a, b)
        r = request(host, unit, pdu, port)
        count = r[1]
        vals = struct.unpack(">" + "H" * (count // 2), r[2:2 + count])
        print(list(vals))
    elif kind == "coils":
        pdu = struct.pack(">BHH", 1, a, b)
        r = request(host, unit, pdu, port)
        print(bin(r[2]) if len(r) > 2 else r.hex())
    elif kind == "discrete":
        pdu = struct.pack(">BHH", 2, a, b)
        r = request(host, unit, pdu, port)
        print(bin(r[2]) if len(r) > 2 else r.hex())
    elif kind == "write":
        pdu = struct.pack(">BHH", 6, a, b)
        r = request(host, unit, pdu, port)
        print("ok" if r[0] == 6 else r.hex())
    elif kind == "coil":
        # single coil write: 0/1 -> 0x0000/0xFF00
        pdu = struct.pack(">BHH", 5, a, 0xFF00 if b else 0x0000)
        r = request(host, unit, pdu, port)
        print("ok" if r[0] == 5 else r.hex())
    else:
        print("unknown kind:", kind)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
