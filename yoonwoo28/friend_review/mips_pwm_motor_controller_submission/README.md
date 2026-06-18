# PBL · MIPS PWM Motor Controller

A complete 5-stage pipelined MIPS system that executes an assembly motor-speed profile, writes PWM settings through memory-mapped I/O, and produces an 8-bit PWM waveform.

## System block diagram

```text
motor_profile.asm --assemble--> memfile.dat
                                      |
                                      v
+----------------------+   sw/lw   +----------------------+   duty/en   +--------------------+
| 5-stage MIPS CPU     | --------> | MMIO + data memory   | ---------> | PWM controller     |
| IF / ID / EX / MEM/WB|           | address decoder      |            | counter + compare  |
+----------------------+           +----------------------+            +--------------------+
                                             ^                                  |
                                             | switches[7:0]                    v
                                       testbench input                        pwm_out
```

The CPU includes early `beq`/`bne` resolution in ID, EX forwarding, branch-operand forwarding, load-use stalling, and branch-dependency stalling.

## MMIO address map

| Address | Device | Direction | Description |
|---|---|---|---|
| `0x0000+` | RAM | Read/write | Ordinary word-addressed data memory |
| `0x0090` | Switches | Read-only | Returns `{24'd0, switches}`; writes are ignored |
| `0x0098` | PWM duty | Write-only | Captures `write_data[7:0]`; reads return zero |
| `0x009C` | PWM enable | Write-only | Captures `write_data[0]`; reads return zero |

## Implemented motor profile

This repository implements **Option A**:

```text
0, 17, 34, ... , 238, 255
hold at 255
238, 221, ... , 17, 0
hold at 0
repeat
```

A step of 17 reaches 255 exactly and produces a smoother staircase than the earlier 32-step version.

## Prerequisites

Required:

- Icarus Verilog: `iverilog` and `vvp`
- GNU Make, or run the direct commands below
- GTKWave

Optional:

- Python 3 to regenerate `memfile.dat`, run the software reference check, and create PNG plots
- Python package `matplotlib` for `make plot`

## Build and run

From the project root:

```bash
make
```

This runs three self-checking RTL tests:

1. Full CPU + MMIO + PWM integration test
2. PWM edge-case and free-running-counter test
3. MMIO address-decoding test

Expected terminal endings:

```text
TEST PASS: ordered ramp-up, max hold, ramp-down, zero hold, and repeat were observed.
ALL PWM EDGE-CASE TESTS PASSED.
ALL MMIO TESTS PASSED.
```

Open the waveform:

```bash
make wave
```

Regenerate machine code after editing the assembly:

```bash
make program
```

Run the optional functional software sanity check:

```bash
make reference
```

Generate report PNGs from the actual `wave.vcd`:

```bash
make plot
```

## Direct commands without Make

```bash
iverilog -g2012 -Wall -s mips_tb -o sim.out mips_tb.v mips.v datapath.v control_unit.v hazard_unit.v register_file.v alu.v instruction_memory.v data_memory.v pwm_controller.v
vvp sim.out

iverilog -g2012 -Wall -s pwm_controller_tb -o pwm_test.out pwm_controller_tb.v pwm_controller.v
vvp pwm_test.out

iverilog -g2012 -Wall -s data_memory_tb -o mmio_test.out data_memory_tb.v data_memory.v
vvp mmio_test.out

gtkwave wave.vcd
```

## What you should see

In GTKWave, add:

```text
mips_tb.clk
mips_tb.rst_n
mips_tb.pwm_enable
mips_tb.pwm_duty
mips_tb.pwm_out
mips_tb.dut.mem_write
mips_tb.dut.data_address
mips_tb.dut.write_data
mips_tb.dut.cpu.pcF_reg
mips_tb.dut.cpu.instrD
mips_tb.dut.cpu.stallD
mips_tb.dut.cpu.forwardAE
mips_tb.dut.cpu.forwardBE
```

Expected behavior:

1. A store to `0x009C` with data `1` enables PWM.
2. Stores to `0x0098` create the 17-step ramp to 255.
3. Duty remains at 255 for a visible hold region.
4. Duty decreases by 17 back to zero.
5. Duty remains at zero and then the cycle repeats.
6. The HIGH width of `pwm_out` grows and shrinks with duty.

## PWM behavior

```verilog
pwm_out = pwm_enable && (counter < pwm_duty);
```

The 8-bit counter is free-running even when `pwm_enable = 0`; enable only gates the output.

```text
T_PWM = 256 * T_clk
f_PWM = f_clk / 256
```

| Duty | HIGH clocks per 256 | Approximate ratio |
|---:|---:|---:|
| 0 | 0 | 0% |
| 64 | 64 | 25% |
| 128 | 128 | 50% |
| 255 | 255 | 99.6% |

## File layout

```text
mips_pwm_motor_controller_submission_final/
├── README.md
├── Makefile
├── memfile.dat
├── motor_profile.asm
├── mips.v
├── mips_tb.v
├── datapath.v
├── control_unit.v
├── hazard_unit.v
├── register_file.v
├── alu.v
├── instruction_memory.v
├── data_memory.v
├── data_memory_tb.v
├── pwm_controller.v
├── pwm_controller_tb.v
├── docs/
│   ├── design_report.md
│   ├── test_report.md
│   ├── waveform_profile.png
│   ├── pwm_pulse_detail.png
│   └── test_results_terminal.png
└── tools/
    ├── assemble.py
    ├── reference_sim.py
    └── plot_vcd.py
```

## Recorded verification

The included screenshots were captured from an actual local Icarus Verilog and GTKWave run. The terminal image shows all three self-checking test suites passing, while the two waveform images show the complete Option A profile and PWM pulse-width tracking.
