# Test Report

## Motor Profile Verification

Implemented option: **A, ramp-up -> hold max -> ramp-down -> hold zero**.

The simulation writes the following pattern into the PWM duty register:

```text
0 -> 32 -> 64 -> 96 -> 128 -> 160 -> 192 -> 224 -> 255
255 hold
223 -> 191 -> 159 -> 127 -> 95 -> 63 -> 31 -> 0
0 hold
```

Expected waveform screenshot:

```text
docs/waveform_profile.png
```

The waveform verifies that `pwm_duty` ramps from 0 to 255, holds briefly at maximum duty,
then ramps back down to 0. The `pwm_out` pulse width increases as `pwm_duty` increases
and decreases as `pwm_duty` decreases.

## Edge Cases Tested

### Duty equals 0

When `pwm_duty = 0`, the comparator condition `counter < duty` is never true. Therefore
`pwm_out` remains low.

### Duty equals 255

When `pwm_duty = 255`, the output is high for counter values `0` through `254` and low
for counter value `255`.

### Reset during ramp

If reset is asserted during a ramp, `pwm_duty` returns to `0`, `pwm_enable` returns to
`0`, and the PWM counter restarts. After reset is released, the profile begins again.

