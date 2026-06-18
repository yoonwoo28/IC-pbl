#!/usr/bin/env python3
"""Functional sanity check for memfile.dat.

This is not an RTL or pipeline simulator. It only verifies that the assembled
software writes the intended ordered duty values to the MMIO registers.
"""

from __future__ import annotations

import argparse
from pathlib import Path


def signed32(value: int) -> int:
    value &= 0xFFFFFFFF
    return value - 0x100000000 if value & 0x80000000 else value


def sign_extend_16(value: int) -> int:
    return value - 0x10000 if value & 0x8000 else value


def load_words(path: Path) -> list[int]:
    words: list[int] = []
    for raw in path.read_text(encoding="ascii").splitlines():
        text = raw.strip()
        if text:
            words.append(int(text, 16))
    return words


def simulate(words: list[int], max_steps: int) -> tuple[list[int], bool]:
    registers = [0] * 32
    ram: dict[int, int] = {}
    pc = 0
    pwm_enable = False
    duty_writes: list[int] = []

    for _ in range(max_steps):
        if not 0 <= pc < len(words):
            raise RuntimeError(f"PC left instruction memory: word index {pc}")

        word = words[pc]
        opcode = (word >> 26) & 0x3F
        rs = (word >> 21) & 0x1F
        rt = (word >> 16) & 0x1F
        rd = (word >> 11) & 0x1F
        funct = word & 0x3F
        immediate = word & 0xFFFF
        simm = sign_extend_16(immediate)
        next_pc = pc + 1

        if opcode == 0x00:
            a, b = registers[rs], registers[rt]
            result: int | None
            if funct == 0x20:      # add
                result = (a + b) & 0xFFFFFFFF
            elif funct == 0x22:    # sub
                result = (a - b) & 0xFFFFFFFF
            elif funct == 0x24:    # and
                result = a & b
            elif funct == 0x25:    # or
                result = a | b
            elif funct == 0x26:    # xor
                result = a ^ b
            elif funct == 0x2A:    # slt
                result = int(signed32(a) < signed32(b))
            elif word == 0:        # nop
                result = None
            else:
                raise RuntimeError(f"unsupported R-type funct 0x{funct:02X} at PC {pc}")
            if result is not None and rd != 0:
                registers[rd] = result

        elif opcode == 0x08:       # addi
            if rt != 0:
                registers[rt] = (registers[rs] + simm) & 0xFFFFFFFF
        elif opcode == 0x0C:       # andi
            if rt != 0:
                registers[rt] = registers[rs] & immediate
        elif opcode == 0x0D:       # ori
            if rt != 0:
                registers[rt] = registers[rs] | immediate
        elif opcode == 0x23:       # lw
            address = (registers[rs] + simm) & 0xFFFFFFFF
            value = 0 if address in (0x90, 0x98, 0x9C) else ram.get(address, 0)
            if rt != 0:
                registers[rt] = value
        elif opcode == 0x2B:       # sw
            address = (registers[rs] + simm) & 0xFFFFFFFF
            value = registers[rt]
            if address == 0x98:
                duty = value & 0xFF
                if not duty_writes or duty_writes[-1] != duty:
                    duty_writes.append(duty)
            elif address == 0x9C:
                pwm_enable = bool(value & 1)
            elif address != 0x90:
                ram[address] = value
        elif opcode == 0x04:       # beq
            if registers[rs] == registers[rt]:
                next_pc = pc + 1 + simm
        elif opcode == 0x05:       # bne
            if registers[rs] != registers[rt]:
                next_pc = pc + 1 + simm
        elif opcode == 0x02:       # j
            next_pc = word & 0x03FFFFFF
        else:
            raise RuntimeError(f"unsupported opcode 0x{opcode:02X} at PC {pc}")

        registers[0] = 0
        pc = next_pc

        expected = list(range(0, 256, 17)) + list(range(238, -1, -17))
        if duty_writes[:len(expected)] == expected and len(duty_writes) > len(expected):
            return duty_writes, pwm_enable

    return duty_writes, pwm_enable


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("memfile", type=Path)
    parser.add_argument("--max-steps", type=int, default=200_000)
    args = parser.parse_args()

    writes, enabled = simulate(load_words(args.memfile), args.max_steps)
    expected = list(range(0, 256, 17)) + list(range(238, -1, -17))

    if not enabled:
        raise SystemExit("REFERENCE FAIL: PWM enable was never set")
    if writes[:len(expected)] != expected:
        raise SystemExit(
            "REFERENCE FAIL: unexpected duty sequence\n"
            f"expected: {expected}\n"
            f"observed: {writes[:len(expected)]}"
        )
    if len(writes) <= len(expected) or writes[len(expected)] != 17:
        raise SystemExit("REFERENCE FAIL: profile did not repeat after zero hold")

    print("REFERENCE PASS: assembly writes the complete ordered Option A profile.")
    print("Duty sequence:", expected)
    print("Repeat begins with:", writes[len(expected)])


if __name__ == "__main__":
    main()
