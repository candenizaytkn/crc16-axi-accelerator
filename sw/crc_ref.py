#!/usr/bin/env python3
"""CRC16 CCITT FALSE reference: poly 0x1021, init 0xFFFF, no reflection, xorout 0."""
def crc16(data, crc=0xFFFF):
    for b in data:
        crc ^= b << 8
        for _ in range(8):
            crc = ((crc << 1) ^ 0x1021) if (crc & 0x8000) else (crc << 1)
            crc &= 0xFFFF
    return crc
def table():
    return [crc16(bytes([i]), 0) if False else _t(i) for i in range(256)]
def _t(i):
    c = i << 8
    for _ in range(8):
        c = ((c << 1) ^ 0x1021) if (c & 0x8000) else (c << 1)
        c &= 0xFFFF
    return c
if __name__ == "__main__":
    assert crc16(b"123456789") == 0x29B1, hex(crc16(b"123456789"))
    print("check 123456789 ->", hex(crc16(b"123456789")))
