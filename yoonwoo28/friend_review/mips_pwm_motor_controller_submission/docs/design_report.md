# Design Report — Pipelined MIPS PWM Motor Controller

## 1. Introduction

This project integrates a 5-stage pipelined MIPS processor, memory-mapped I/O, and an 8-bit PWM peripheral into one software-controlled motor system. The processor executes a MIPS assembly program from `memfile.dat`; ordinary `sw` instructions update PWM duty and enable registers at fixed MMIO addresses. The resulting square wave changes its pulse width according to the software-generated motor profile. This demonstrates the complete path from an assembly instruction through the processor pipeline and address decoder to a physical-style hardware output.

## 2. System architecture

```text
motor_profile.asm
       |
       | tools/assemble.py
       v
  memfile.dat
       |
       v
+----------------------+       +----------------------+       +--------------------+
| Instruction memory   | ----> | 5-stage MIPS CPU     | ----> | Data memory + MMIO |
| 256 x 32-bit ROM     |       | IF ID EX MEM WB      |       | address decoder    |
+----------------------+       +----------------------+       +--------------------+
                                                                       |
                                                               duty[7:0], enable
                                                                       |
                                                                       v
                                                            +--------------------+
                                                            | PWM controller     |
                                                            | 8-bit counter      |
                                                            | counter < duty     |
                                                            +--------------------+
                                                                       |
                                                                       v
                                                                    pwm_out
```

### Module responsibilities

| Module | Job |
|---|---|
| `instruction_memory.v` | Loads `memfile.dat` and returns the instruction selected by the fetch PC |
| `datapath.v` | Implements the IF, ID, EX, MEM, and WB pipeline stages |
| `control_unit.v` | Decodes opcode and function fields into pipeline control signals |
| `hazard_unit.v` | Generates forwarding, load-use stalls, and branch-dependency stalls |
| `register_file.v` | Provides two combinational read ports and one synchronous write port |
| `alu.v` | Performs add, subtract, logic, XOR, and signed set-less-than operations |
| `data_memory.v` | Implements ordinary RAM and MMIO address decoding |
| `pwm_controller.v` | Generates the output by comparing a free-running counter against duty |
| `mips.v` | Connects the CPU, memories, MMIO registers, and PWM peripheral |
| `mips_tb.v` | Verifies the full ordered motor profile through the integrated design |
| `pwm_controller_tb.v` | Verifies PWM edge cases and the free-running counter requirement |
| `data_memory_tb.v` | Verifies the MMIO map, access directions, reset values, and ordinary RAM |

### Pipeline and hazard handling

The processor uses five stages:

```text
IF -> ID -> EX -> MEM -> WB
```

Branches are resolved in the ID stage. This reduces the branch penalty compared with waiting until EX or MEM, but it also means that branch operands may still be located in later pipeline stages. The hazard unit therefore provides:

- EX/MEM and MEM/WB forwarding into both EX-stage ALU operands
- MEM/WB forwarding into the ID-stage branch comparator
- one-cycle load-use stalling
- additional branch stalls when a branch depends on a value in EX or on load data in MEM

For store instructions, the forwarded version of the `rt` operand is saved as the MEM-stage write data. This is important because the motor program can calculate a new duty value and immediately execute `sw` without inserting software NOPs.

## 3. MMIO design

### Address map

| Address | Device | Direction | Notes |
|---|---|---|---|
| `0x0000+` | RAM | Read/write | Ordinary word-addressed memory |
| `0x0090` | Switch input | Read-only | Returns `{24'd0, switches}`; writes are ignored |
| `0x0098` | PWM duty | Write-only | Captures `write_data[7:0]`; reads return zero |
| `0x009C` | PWM enable | Write-only | Captures `write_data[0]`; reads return zero |

### Address decoding

The address presented to `data_memory.v` is the MEM-stage ALU result. A store computes its effective address in EX and carries both that address and the forwarded store value into MEM.

The synchronous write decoder is conceptually:

```verilog
case (address)
    32'h0000_0090: ;
    32'h0000_0098: pwm_duty   <= write_data[7:0];
    32'h0000_009C: pwm_enable <= write_data[0];
    default:        ram[address[9:2]] <= write_data;
endcase
```

Writes are synchronous because the peripheral registers represent flip-flops and must update at a defined clock edge. Reads are combinational so that `lw` data is available during the MEM stage and can be captured into the MEM/WB register on the next edge.

### Full `sw` path to PWM duty

For:

```mips
sw $t0, 0x0098($zero)
```

1. IF fetches the instruction from `memfile.dat`.
2. ID reads `$zero` as the base and `$t0` as the store value.
3. EX adds base zero and immediate `0x0098`.
4. EX forwarding supplies the newest `$t0` value if necessary.
5. EX/MEM registers capture address, write value, and `memwrite`.
6. MEM recognizes `0x0098` and updates `pwm_duty` on the clock edge.
7. The PWM comparator immediately uses the new duty value.

## 4. PWM controller design

The PWM peripheral contains an 8-bit free-running counter:

```text
0, 1, 2, ... , 254, 255, 0, ...
```

The output equation is:

```verilog
assign pwm_out = en && (counter < duty);
```

The counter continues to run even when `en = 0`. Enable only forces the external output low. This follows the project requirement for a free-running counter and prevents the phase from being reset every time the peripheral is disabled.

For a duty value `D`, the output is high for `D` clocks in every 256-clock period:

```text
high-time ratio = D / 256
```

| Duty | HIGH clocks | Ratio |
|---:|---:|---:|
| 0 | 0 | 0% |
| 64 | 64 | 25% |
| 128 | 128 | 50% |
| 192 | 192 | 75% |
| 255 | 255 | approximately 99.6% |

Because the required comparison is `counter < duty`, duty 255 leaves one low counter state and is not mathematically exact 100%.

The PWM timing is:

```text
T_PWM = 256 * T_clk
f_PWM = f_clk / 256
```

The testbench clock period is 10 ns, so the simulated clock is 100 MHz. Therefore the PWM period is 2.56 us and the PWM frequency is approximately 390.625 kHz.

## 5. Software algorithm

### Selected profile

The implementation uses **Option A: ramp-up, hold at maximum, ramp-down, hold at zero, repeat**.

The final merged version uses a step of 17. Since `17 x 15 = 255`, the program reaches both endpoints exactly and gives more visible intermediate levels than a step of 32.

### Pseudocode

```text
step = 17
maximum = 255
enable PWM

forever:
    duty = 0

    while true:
        write duty to 0x98
        delay
        if duty == maximum:
            break
        duty = duty + step

    hold at maximum

    while true:
        write duty to 0x98
        delay
        if duty == 0:
            break
        duty = duty - step

    hold at zero
```

The ordered duty sequence is:

```text
0, 17, 34, 51, 68, 85, 102, 119,
136, 153, 170, 187, 204, 221, 238, 255,
238, 221, 204, 187, 170, 153, 136, 119,
102, 85, 68, 51, 34, 17, 0
```

### Delay loops

Each ramp level reloads a counter with 120 and repeatedly executes a decrement followed by `bne`. The maximum and zero holds reload a longer delay value of 600. The exact number of CPU cycles is larger than twice the loop count because an early branch that depends on the immediately preceding decrement must stall until the new operand can be forwarded. This is acceptable in this project because the purpose of the loop is to create a clearly visible software-controlled rate rather than an exact real-time period.

For real hardware, a timer peripheral would be preferable to a busy-wait loop because it would provide precise timing independent of pipeline stalls and leave the CPU free to do other work.

## 6. Verification strategy

Three RTL testbenches are included:

1. `mips_tb.v` checks the exact order of the full profile, verifies visible maximum and zero holds, and confirms that the next cycle begins.
2. `pwm_controller_tb.v` measures HIGH clocks for duty 0, 64, 128, and 255, checks disabled output, and checks that the counter still advances while disabled.
3. `data_memory_tb.v` directly tests `0x90`, `0x98`, `0x9C`, reset behavior, ignored writes, write-only reads, and normal RAM.

A separate `tools/reference_sim.py` performs a non-RTL functional check of the assembled software. It is only a sanity check; the submission waveform must come from the RTL-generated `wave.vcd` or GTKWave.

## 7. Reflection

The most difficult part was coordinating early branch resolution with values still moving through the pipeline. The PWM comparator itself is small, but a wrong stall or forwarding decision can cause the assembly loop to skip values, repeat forever at one value, or write stale data to MMIO. The final testbench therefore checks the exact ordered sequence rather than merely checking that some increase and decrease occurred.

With more time, the system would be extended with a timer register, a readable PWM status register, and instruction-level assertions. A hardware board implementation would also require choosing a PWM frequency suitable for the motor driver rather than simply using `f_clk / 256`.
