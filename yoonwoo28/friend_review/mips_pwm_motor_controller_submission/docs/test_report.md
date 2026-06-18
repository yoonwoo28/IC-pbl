# Test Report — Pipelined MIPS PWM Motor Controller

## 1. Test environment

The design was tested locally on Windows using PowerShell, Icarus Verilog, GNU Make, and GTKWave on June 18, 2026. The integrated simulation generated `wave.vcd`, and the screenshots below were captured from the actual run.

The build completed with zero errors. Icarus Verilog reported one non-critical warning stating that the combinational read block is sensitive to all 256 words of the RAM array.

## 2. Automated test results

![Terminal test results](test_results_terminal.png)

**Figure 1. Terminal output showing successful completion of the integrated MIPS profile test, PWM edge-case test, and MMIO test.**

The following final messages were observed:

```text
TEST PASS: ordered ramp-up, max hold, ramp-down, zero hold, and repeat were observed.
PROFILE SUMMARY: up transitions=15, down transitions=15
ALL PWM EDGE-CASE TESTS PASSED.
ALL MMIO TESTS PASSED.
```

## 3. Motor profile verification

### Implemented option

**Option A — ramp-up → hold at maximum → ramp-down → hold at zero → repeat**

The programmed duty sequence is:

```text
0, 17, 34, 51, 68, 85, 102, 119,
136, 153, 170, 187, 204, 221, 238, 255,
238, 221, 204, 187, 170, 153, 136, 119,
102, 85, 68, 51, 34, 17, 0, repeat
```

![Complete Option A motor profile](waveform_profile.png)

**Figure 2. Complete Option A motor-speed profile observed in GTKWave.**

The PWM duty value increases from 0 to 255 in steps of 17. It remains at the maximum value for a visible hold interval, then decreases from 255 to 0 in steps of 17. After a zero-duty hold interval, the profile begins again. The waveform therefore confirms ramp-up, maximum hold, ramp-down, zero hold, and repetition.

### How the assembly produces the pattern

The program first writes one to MMIO address `0x009C` to enable PWM. It then writes duty values to `0x0098`. A step value of 17 is added during ramp-up and subtracted during ramp-down. Delay loops separate each duty update, while longer loops create the maximum-duty and zero-duty hold regions. A jump instruction restarts the sequence after the zero hold.

## 4. PWM pulse-width verification

![PWM pulse-width detail](pwm_pulse_detail.png)

**Figure 3. PWM pulse-width variation according to the programmed duty value.**

As `pwm_duty` increases, the HIGH portion of `pwm_out` becomes longer. Near duty 255, the output remains HIGH for almost the entire 256-clock PWM period. As the duty value decreases, the HIGH pulse width becomes shorter. This confirms that the PWM controller correctly implements `pwm_out = enable && (counter < duty)`.

## 5. PWM edge cases

The standalone PWM testbench verified the following cases:

| Condition | Expected result | Recorded result |
|---|---:|---:|
| `enable = 0`, `duty = 128` | 0 HIGH clocks per 256 | PASS |
| `enable = 1`, `duty = 0` | 0 HIGH clocks per 256 | PASS |
| `enable = 1`, `duty = 64` | 64 HIGH clocks per 256 | PASS |
| `enable = 1`, `duty = 128` | 128 HIGH clocks per 256 | PASS |
| `enable = 1`, `duty = 255` | 255 HIGH clocks per 256 | PASS |

The test also confirmed that the internal 8-bit counter continues to run while PWM output is disabled.

## 6. MMIO verification

`data_memory_tb.v` verified:

- reset initializes PWM duty and enable to zero;
- reading `0x90` returns zero-extended `switches[7:0]`;
- writes to read-only address `0x90` are ignored;
- writing `0x98` captures only the low eight bits as duty;
- writing `0x9C` captures only the low bit as enable;
- reads from write-only addresses `0x98` and `0x9C` return zero;
- ordinary RAM read/write behavior remains functional.

All MMIO checks passed.

## 7. Final recorded results

| Item | Result |
|---|---|
| Icarus compile | PASS — 0 errors, 1 non-critical RAM sensitivity warning |
| Integrated profile test | PASS |
| PWM edge-case test | PASS |
| MMIO test | PASS |
| `wave.vcd` generated | YES |
| Actual GTKWave screenshots inserted | YES |
| Test date and environment | June 18, 2026 / Windows PowerShell / Icarus Verilog / GTKWave |
