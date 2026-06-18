#!/usr/bin/env python3
"""Small two-pass assembler for the MIPS subset used by this project."""

from __future__ import annotations

import argparse
import re
from pathlib import Path

REGISTERS = {
    "$zero": 0, "$0": 0,
    "$at": 1,
    "$v0": 2, "$v1": 3,
    "$a0": 4, "$a1": 5, "$a2": 6, "$a3": 7,
    "$t0": 8, "$t1": 9, "$t2": 10, "$t3": 11,
    "$t4": 12, "$t5": 13, "$t6": 14, "$t7": 15,
    "$s0": 16, "$s1": 17, "$s2": 18, "$s3": 19,
    "$s4": 20, "$s5": 21, "$s6": 22, "$s7": 23,
    "$t8": 24, "$t9": 25,
    "$k0": 26, "$k1": 27,
    "$gp": 28, "$sp": 29, "$fp": 30, "$ra": 31,
}

OPCODES = {
    "addi": 0x08,
    "andi": 0x0C,
    "ori": 0x0D,
    "lw": 0x23,
    "sw": 0x2B,
    "beq": 0x04,
    "bne": 0x05,
    "j": 0x02,
}

FUNCTS = {
    "add": 0x20,
    "sub": 0x22,
    "and": 0x24,
    "or": 0x25,
    "xor": 0x26,
    "slt": 0x2A,
}


def number(text: str) -> int:
    return int(text, 0)


def reg(text: str) -> int:
    key = text.strip().lower()
    if key not in REGISTERS:
        raise ValueError(f"unknown register: {text}")
    return REGISTERS[key]


def clean_line(line: str) -> str:
    line = line.split("#", 1)[0].strip()
    return line


def tokenize(inst: str) -> list[str]:
    return [part for part in re.split(r"[\s,()]+", inst.strip()) if part]


def encode(inst: str, pc_word: int, labels: dict[str, int]) -> int:
    tokens = tokenize(inst)
    if not tokens:
        return 0
    op = tokens[0].lower()

    if op == "nop":
        return 0

    if op in FUNCTS:
        if len(tokens) != 4:
            raise ValueError(f"{op} requires rd, rs, rt")
        rd, rs, rt = reg(tokens[1]), reg(tokens[2]), reg(tokens[3])
        return (rs << 21) | (rt << 16) | (rd << 11) | FUNCTS[op]

    if op in ("addi", "andi", "ori"):
        if len(tokens) != 4:
            raise ValueError(f"{op} requires rt, rs, immediate")
        rt, rs, imm = reg(tokens[1]), reg(tokens[2]), number(tokens[3])
        return (OPCODES[op] << 26) | (rs << 21) | (rt << 16) | (imm & 0xFFFF)

    if op in ("lw", "sw"):
        if len(tokens) != 4:
            raise ValueError(f"{op} requires rt, offset(base)")
        rt, imm, rs = reg(tokens[1]), number(tokens[2]), reg(tokens[3])
        return (OPCODES[op] << 26) | (rs << 21) | (rt << 16) | (imm & 0xFFFF)

    if op in ("beq", "bne"):
        if len(tokens) != 4:
            raise ValueError(f"{op} requires rs, rt, label")
        rs, rt = reg(tokens[1]), reg(tokens[2])
        target = labels[tokens[3]]
        offset = target - (pc_word + 1)
        if not -32768 <= offset <= 32767:
            raise ValueError(f"branch target out of range: {tokens[3]}")
        return (OPCODES[op] << 26) | (rs << 21) | (rt << 16) | (offset & 0xFFFF)

    if op == "j":
        if len(tokens) != 2:
            raise ValueError("j requires a label")
        target = labels[tokens[1]]
        return (OPCODES[op] << 26) | (target & 0x03FFFFFF)

    raise ValueError(f"unsupported instruction: {inst}")


def assemble(source: Path, output: Path, words: int = 256) -> None:
    labels: dict[str, int] = {}
    instructions: list[tuple[int, str, int]] = []
    pc_word = 0

    for line_number, raw in enumerate(source.read_text(encoding="utf-8").splitlines(), 1):
        line = clean_line(raw)
        if not line:
            continue

        while ":" in line:
            label, remainder = line.split(":", 1)
            label = label.strip()
            if not label or not re.fullmatch(r"[A-Za-z_]\w*", label):
                raise ValueError(f"line {line_number}: invalid label {label!r}")
            if label in labels:
                raise ValueError(f"line {line_number}: duplicate label {label}")
            labels[label] = pc_word
            line = remainder.strip()
            if not line:
                break

        if line:
            instructions.append((pc_word, line, line_number))
            pc_word += 1

    encoded: list[int] = []
    for pc, inst, line_number in instructions:
        try:
            encoded.append(encode(inst, pc, labels))
        except (KeyError, ValueError) as exc:
            raise ValueError(f"line {line_number}: {exc}") from exc

    if len(encoded) > words:
        raise ValueError(f"program has {len(encoded)} words; memory holds only {words}")

    encoded.extend([0] * (words - len(encoded)))
    output.write_text("\n".join(f"{word:08X}" for word in encoded) + "\n", encoding="ascii")
    print(f"assembled {len(instructions)} instructions -> {output}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--words", type=int, default=256)
    args = parser.parse_args()
    assemble(args.source, args.output, args.words)


if __name__ == "__main__":
    main()
