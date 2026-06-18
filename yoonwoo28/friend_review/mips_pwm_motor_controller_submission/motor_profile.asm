# Option A: smooth ramp-up -> hold at maximum -> ramp-down -> hold at zero -> repeat
# MMIO addresses:
#   0x0098 = PWM duty register
#   0x009C = PWM enable register
#
# Duty sequence:
#   0, 17, 34, ... , 238, 255, 238, ... , 17, 0, repeat

start:
    addi $t1, $zero, 17         # step = 17, so 15 steps reach 255 exactly
    addi $t2, $zero, 255        # maximum duty
    addi $t5, $zero, 1          # PWM enable value
    sw   $t5, 0x009C($zero)
    addi $t6, $zero, 120        # delay at each ramp level
    addi $t7, $zero, 600        # longer delay at max and zero

repeat:
    addi $t0, $zero, 0          # duty = 0

ramp_up:
    sw   $t0, 0x0098($zero)
    addi $t3, $t6, 0

delay_up:
    addi $t3, $t3, -1
    bne  $t3, $zero, delay_up
    beq  $t0, $t2, hold_max
    add  $t0, $t0, $t1         # duty += 17
    j    ramp_up

hold_max:
    addi $t4, $t7, 0

delay_max:
    addi $t4, $t4, -1
    bne  $t4, $zero, delay_max

ramp_down:
    sw   $t0, 0x0098($zero)
    addi $t3, $t6, 0

delay_down:
    addi $t3, $t3, -1
    bne  $t3, $zero, delay_down
    beq  $t0, $zero, hold_zero
    sub  $t0, $t0, $t1         # duty -= 17
    j    ramp_down

hold_zero:
    addi $t4, $t7, 0

delay_zero:
    addi $t4, $t4, -1
    bne  $t4, $zero, delay_zero
    j    repeat
    nop
