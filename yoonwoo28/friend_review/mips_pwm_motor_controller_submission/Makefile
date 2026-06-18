IVERILOG ?= iverilog
VVP      ?= vvp
GTKWAVE  ?= gtkwave
ifeq ($(OS),Windows_NT)
PYTHON   ?= python
CLEAN_CMD = powershell -NoProfile -Command "Remove-Item -Force -ErrorAction SilentlyContinue 'sim.out','pwm_test.out','mmio_test.out','wave.vcd'"
else
PYTHON   ?= python3
CLEAN_CMD = rm -f sim.out pwm_test.out mmio_test.out wave.vcd
endif

CPU_SOURCES = \
	mips.v \
	datapath.v \
	control_unit.v \
	hazard_unit.v \
	register_file.v \
	alu.v \
	instruction_memory.v \
	data_memory.v \
	pwm_controller.v

.PHONY: all sim pwm-test mmio-test wave program reference plot clean

all: sim pwm-test mmio-test

sim: sim.out
	$(VVP) sim.out

sim.out: mips_tb.v $(CPU_SOURCES) memfile.dat
	$(IVERILOG) -g2012 -Wall -s mips_tb -o $@ mips_tb.v $(CPU_SOURCES)

pwm-test: pwm_test.out
	$(VVP) pwm_test.out

pwm_test.out: pwm_controller_tb.v pwm_controller.v
	$(IVERILOG) -g2012 -Wall -s pwm_controller_tb -o $@ pwm_controller_tb.v pwm_controller.v

mmio-test: mmio_test.out
	$(VVP) mmio_test.out

mmio_test.out: data_memory_tb.v data_memory.v
	$(IVERILOG) -g2012 -Wall -s data_memory_tb -o $@ data_memory_tb.v data_memory.v

wave: sim
	$(GTKWAVE) wave.vcd

program:
	$(PYTHON) tools/assemble.py motor_profile.asm memfile.dat

reference: program
	$(PYTHON) tools/reference_sim.py memfile.dat

plot: sim
	$(PYTHON) tools/plot_vcd.py wave.vcd docs/waveform_profile.png

clean:
	$(CLEAN_CMD)
