IVERILOG := iverilog
VVP := vvp
RISCV_PREFIX ?= riscv64-elf-

RTL := $(wildcard rtl/*.v rtl/*.sv)
BUILD := build

TARGET ?= register_file

.PHONY: sim wave clean

sim:
	mkdir -p $(BUILD)
	$(IVERILOG) -g2012 -Wall \
		-s $(TARGET)_tb \
		-o $(BUILD)/$(TARGET) \
		$(RTL) tb/$(TARGET)_tb.sv
	$(VVP) $(BUILD)/$(TARGET)

wave:
	gtkwave $(BUILD)/$(TARGET).vcd

clean:
	rm -rf $(BUILD)


.PHONY: program
program:
	mkdir -p build
	$(RISCV_PREFIX)gcc \
		-march=rv32i \
		-mabi=ilp32 \
		-O2 \
		-ffreestanding \
		-nostdlib \
		-fno-pic \
		-fno-stack-protector \
		-Wl,--no-relax \
		-T sw/linker.ld \
		sw/start.S sw/main.c \
		-o build/program.elf

	$(RISCV_PREFIX)objcopy \
		-O binary \
		--only-section=.text \
		build/program.elf build/program.bin

	od -An -v -tx4 -w4 --endian=little build/program.bin \
		| tr -d ' ' > program.hex