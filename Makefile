# fir-accel: build and run the tests with Verilator
#
#   make test        run every test and stop at the first failure
#   make test_mac    run one test (test_model, test_delay, test_mac, test_txn)
#   make lint        lint the RTL with all warnings enabled
#   make clean       remove build output

VERILATOR ?= verilator
VFLAGS    := --binary --timing -Wno-fatal
BUILD     := obj_dir

RTL   := rtl/fir_core.sv
MODEL := tb/fir_model_pkg.sv

TESTS := test_model test_delay test_mac test_txn

# Source files each test needs (package first, then RTL, then the testbench)
SRC_test_model := $(MODEL) tb/test_model.sv
SRC_test_delay := $(RTL) tb/test_delay.sv
SRC_test_mac   := $(MODEL) $(RTL) tb/test_mac.sv
SRC_test_txn   := tb/fir_tb_pkg.sv tb/test_txn.sv

.PHONY: test lint clean $(TESTS)

test: $(TESTS)
	@echo "All tests passed."

# Build each test in its own folder, run it, and fail if the log reports a failure
$(TESTS):
	@echo "== $@"
	@mkdir -p $(BUILD)/$@
	@$(VERILATOR) $(VFLAGS) --top-module $@ --Mdir $(BUILD)/$@ -o sim $(SRC_$@) \
	  > $(BUILD)/$@/build.log 2>&1 || { cat $(BUILD)/$@/build.log; exit 1; }
	@$(BUILD)/$@/sim | tee $(BUILD)/$@/run.log | grep -E 'PASS|FAIL|MISMATCH'
	@! grep -qE 'FAIL|MISMATCH' $(BUILD)/$@/run.log

lint:
	$(VERILATOR) --lint-only -Wall $(RTL)

clean:
	rm -rf $(BUILD)
