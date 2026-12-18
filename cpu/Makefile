IVERILOG := iverilog
VVP := vvp

RTL := $(wildcard rtl/*.v)
BUILD := build

TARGET ?= register_file

.PHONY: sim wave clean

sim:
	mkdir -p $(BUILD)
	$(IVERILOG) -Wall \
		-s $(TARGET)_tb \
		-o $(BUILD)/$(TARGET) \
		$(RTL) tb/$(TARGET)_tb.v
	$(VVP) $(BUILD)/$(TARGET)

wave:
	gtkwave $(BUILD)/$(TARGET).vcd

clean:
	rm -rf $(BUILD)