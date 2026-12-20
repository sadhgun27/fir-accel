# fir-accel: build and run the tests with Verilator
#
#   make test        run every test and stop at the first failure
#   make test_mac    run one test (test_model, test_delay, test_mac, test_txn, test_drv, test_sb, test_corners)
#   make lint        lint the RTL with all warnings enabled
#   make clean       remove build output

VERILATOR ?= verilator
VFLAGS    := --binary --timing --assert -Wno-fatal
BUILD     := obj_dir
# idea: run test_sb with several seeds, each seed = a new coefficient set

RTL   := rtl/fir_core.sv
MODEL := tb/fir_model_pkg.sv
IF    := tb/fir_if.sv
TBPKG := tb/fir_tb_pkg.sv
SVA   := sva/fir_sva.sv

TESTS := test_model test_delay test_mac test_txn test_drv test_sb test_corners

# Source files each test needs (packages first, then RTL, then assertions, then the test)
SRC_test_model   := $(MODEL) tests/test_model.sv
SRC_test_delay   := $(RTL) tests/test_delay.sv
SRC_test_mac     := $(MODEL) $(RTL) tests/test_mac.sv
SRC_test_txn     := $(MODEL) $(IF) $(TBPKG) tests/test_txn.sv
SRC_test_drv     := $(MODEL) $(IF) $(TBPKG) $(RTL) tests/test_drv.sv
SRC_test_sb      := $(MODEL) $(IF) $(TBPKG) $(RTL) $(SVA) tests/test_sb.sv
SRC_test_corners := $(MODEL) $(RTL) $(SVA) tests/test_corners.sv

.PHONY: test lint clean $(TESTS)

test: $(TESTS)
	@echo "All tests passed."

# Build each test in its own folder, run it, and fail if the log reports a failure
$(TESTS):
	@echo "== $@"
	@mkdir -p $(BUILD)/$@
	@$(VERILATOR) $(VFLAGS) --top-module $@ --Mdir $(BUILD)/$@ -o sim $(SRC_$@) \
	  > $(BUILD)/$@/build.log 2>&1 || { cat $(BUILD)/$@/build.log; exit 1; }
	@$(BUILD)/$@/sim | tee $(BUILD)/$@/run.log | grep -E 'PASS|FAIL|MISMATCH|Assertion failed'
	@! grep -qE 'FAIL|MISMATCH|Assertion failed' $(BUILD)/$@/run.log

lint:
	$(VERILATOR) --lint-only -Wall $(RTL)

clean:
	rm -rf $(BUILD)
