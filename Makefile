# fir-accel: build and run the tests with Verilator
#
#   make test        run every test and stop at the first failure
#   make test_mac    run one test (test_model, test_delay, test_mac, test_txn, test_drv, test_sb, test_corners)
#   make uvm         run the UVM testbench with 20 seeds (needs the UVM library, see HOW_TO_RUN.md)
#   make lint        lint the RTL with all warnings enabled
#   make clean       remove build output

VERILATOR ?= verilator
VFLAGS    := --binary --timing --assert -Wno-fatal
BUILD     := obj_dir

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

.PHONY: test uvm lint clean $(TESTS)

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

# UVM testbench. The first build takes a minute or two; after that only the runs repeat.
# -O0 is for the C++ compiler only: the build is slow and the runs are short.
UVM_HOME ?= $(HOME)/tools/uvm-verilator
SEEDS    ?= 20
JOBS     ?= $(shell nproc)
UVM_DIR  := $(BUILD)/uvm
UVM_SRC  := $(MODEL) $(IF) $(RTL) $(SVA) uvm/fir_uvm_pkg.sv uvm/fir_uvm_top.sv
UVM_FLAGS := $(VFLAGS) -Wno-lint -Wno-style +define+UVM_NO_DPI --coverage-line -j $(JOBS) \
  --output-split 20000 -CFLAGS -O0 -MAKEFLAGS "OPT_FAST=-O0 OPT_SLOW=-O0 OPT_GLOBAL=-O0" \
  +incdir+$(UVM_HOME)/src +incdir+uvm
SEED_LIST := $(shell seq 1 $(SEEDS))

$(UVM_DIR)/sim: Makefile $(UVM_SRC) $(wildcard uvm/*.sv)
	@test -f $(UVM_HOME)/src/uvm_pkg.sv || { echo "UVM library not found in $(UVM_HOME)"; exit 1; }
	@mkdir -p $(UVM_DIR)
	@printf '`verilator_config\ncoverage_off -file "*"\ncoverage_on -file "*fir_core.sv"\n' > $(UVM_DIR)/cov.vlt
	@echo "== building the UVM testbench"
	@$(VERILATOR) $(UVM_FLAGS) --top-module fir_uvm_top --Mdir $(UVM_DIR) -o sim \
	  $(UVM_DIR)/cov.vlt $(UVM_HOME)/src/uvm_pkg.sv $(UVM_SRC) > $(UVM_DIR)/build.log 2>&1 \
	  || { grep -A3 '%Error' $(UVM_DIR)/build.log; exit 1; }

# The simulator exits with 0 even after a UVM_ERROR, so every log is checked
uvm: $(UVM_DIR)/sim
	@echo $(SEED_LIST) | xargs -n 1 -P $(JOBS) sh -c '$(UVM_DIR)/sim +verilator+seed+$$0 \
	  +verilator+coverage+file+$(UVM_DIR)/seed_$$0.dat > $(UVM_DIR)/seed_$$0.log 2>&1' || true
	@bad=0; for i in $(SEED_LIST); do log=$(UVM_DIR)/seed_$$i.log; \
	  if grep -q 'ALL PASSED' $$log && grep -q 'UVM_ERROR : *0$$' $$log && ! grep -qE 'SVA|%Error' $$log; \
	  then echo "seed $$i PASS  $$(sed -n 's/.*\[COV\] //p' $$log)"; \
	  else echo "seed $$i FAIL  see $$log"; bad=1; fi; done; exit $$bad
	@verilator_coverage --annotate $(UVM_DIR)/annotated $(foreach i,$(SEED_LIST),$(UVM_DIR)/seed_$(i).dat)

lint:
	$(VERILATOR) --lint-only -Wall $(RTL)

clean:
	rm -rf $(BUILD)
