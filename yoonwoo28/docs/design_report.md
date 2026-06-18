# Design Report

## Introduction

This project adds a memory-mapped PWM motor controller to a MIPS CPU system. The CPU
uses ordinary store instructions to control motor speed through MMIO registers, which is
the same style used by embedded processors to communicate with hardware peripherals.

## System Architecture

```text
MIPS top level
  datapath -> address/write_data/mem_write
                    |
                    v
             data_memory.v
             | RAM access
             | MMIO decode
             v
        pwm_controller.v -> pwm_out
```

The top-level module exposes `switches[7:0]` and `pwm_out`. The data-memory module
decodes ordinary RAM accesses and three MMIO addresses. The PWM controller receives the
MMIO duty and enable registers and turns them into a pulse-width-modulated output.

## MMIO Design

| Address | Device | Direction | Notes |
| --- | --- | --- | --- |
| `0x00000090` | switches | read-only | Returns `{24'b0, switches}`. |
| `0x00000098` | PWM duty | write-only | Updates `pwm_duty[7:0]`. |
| `0x0000009C` | PWM enable | write-only | Updates `pwm_enable`. |

The data-memory module uses a Verilog `case` statement for address decoding. Writes are
synchronous so hardware registers update on the clock edge. Reads are combinational so
load instructions can observe MMIO data during the memory stage.

## PWM Controller Design

The PWM controller is an 8-bit counter plus a comparator. The output is high when:

```text
enable == 1 and counter < duty
```

The counter wraps after 256 clock cycles, so the PWM frequency is:

```text
pwm_frequency = clock_frequency / 256
```

`duty = 0` is always low, `duty = 128` is about 50 percent duty, and `duty = 255` is high
for 255 out of 256 counts.

## Software Algorithm

I chose option A: ramp-up, hold at maximum, ramp-down, hold at zero, repeat.

```text
enable_pwm()
loop forever:
    for duty from 0 to 255:
        write duty to 0x98
        delay
    hold 255
    for duty from 255 down to 0:
        write duty to 0x98
        delay
    hold 0
```

The assembly source is in `software/motor_control.asm`, and its machine-code image is
provided as `memfile.dat`.

## Reflection

The hardest part was keeping the software address map and the hardware address decoder
consistent. With more time, I would add a switch-controlled profile and compare it
against the ramp profile in the same testbench.

