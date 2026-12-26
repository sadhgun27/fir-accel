# fir-accel

A 16-tap fixed-point FIR filter in SystemVerilog, with a class-based testbench
and a UVM testbench that check it bit-exact against a golden model. Functional coverage shows the
hard cases were reached, assertions check timing on every clock, and every check
was proven by injecting a bug on purpose and watching it fail.

## Design

```
            ┌──────────── delay line ────────────┐
in_data_i ─▶ x_q[0] ─▶ x_q[1] ─▶ ... ─▶ x_q[15]
               │         │                 │
               × h[0]    × h[1]            × h[15]
               └─────────┴───────┬─────────┘
                                 + (36-bit accumulator)
                                 │
                         round half up, saturate
                                 │
                         output register ─▶ out_data_o
```

| Item | Value |
|---|---|
| Taps (`NTAPS`) | 16 (parameter) |
| Sample and coefficient format | signed Q1.15, 16 bits (`DATA_W`) |
| Product format | Q2.30, 32 bits |
| Accumulator | 36 bits (32 + log2(16)), so the sum of 16 products cannot overflow |
| Output conversion | round half up (`(acc + 2^14) >>> 15`), then saturate to [-32768, 32767] |
| Latency | 2 clocks from `in_valid_i` to `out_valid_o` (delay line + output register) |
| Reset | `rst_n`, active low, asynchronous |

### Ports

| Port | Direction | Width | Description |
|---|---|---|---|
| `clk` | in | 1 | clock |
| `rst_n` | in | 1 | active-low reset |
| `in_valid_i` | in | 1 | a new sample is on `in_data_i` this cycle |
| `in_data_i` | in | 16 | input sample, Q1.15 |
| `coeff_i[16]` | in | 16 each | coefficients h[0]..h[15], Q1.15 |
| `out_valid_o` | out | 1 | `out_data_o` holds a new output sample |
| `out_data_o` | out | 16 | filtered output sample, Q1.15 |

**Why round and saturate:** the 36-bit sum has to shrink to 16 bits. Truncating
would always round down (an average error of -½ LSB), and wrapping on overflow
would flip the sign of large outputs. Full precision is kept through the whole
sum and reduced only once, at the end.

## Verification

```
 fir_txn ─▶ driver ─▶ [ fir_core ] ─▶ monitor ─▶ scoreboard ◀─ golden model
                           │                         │
                     assertions (bound)          coverage
```

| Part | What it does |
|---|---|
| Golden model | software version of the filter (`tb/fir_model_pkg.sv`), gives the exact expected 16-bit output |
| Transaction + constraint | random samples with -32768, 32767 and 0 forced to about 10% each, since plain random almost never hits them |
| Interface + clocking blocks | driver changes inputs just after the clock edge, monitor samples just before it, so there are no races |
| Monitor | watches the pins only and passes inputs and outputs to the scoreboard through mailboxes |
| Scoreboard | queues one prediction per input, compares every output with the oldest prediction (`!==`), and fails on a wrong value, an extra output or a missing output |
| Coverage | input values, the -1 × -1 product on any tap, and output saturation at both limits |
| Assertions | 6 rules bound into the design with `bind`, checked every clock |
| Corner cases | 5 directed cases, each checked against the golden model **and** a hand-worked value |

### Assertions (`sva/fir_sva.sv`)

| Name | Rule |
|---|---|
| `a_reset_idle` | during reset the output is idle and zero |
| `a_latency` | `out_valid_o` equals `in_valid_i` from 2 clocks earlier |
| `a_shift_in` | a valid input sample appears in `x_q[0]` on the next clock |
| `a_hold` | without a valid sample, the whole delay line keeps its values |
| `a_clamp_hi` | a rounded value above 32767 gives exactly 32767 |
| `a_clamp_lo` | a rounded value below -32768 gives exactly -32768 |

### Corner cases (`tests/test_corners.sv`)

| Case | Expected |
|---|---|
| -1 × -1 on one tap (the only product that overflows Q1.15) | 32767 |
| exact +0.5 LSB tie | rounds up to 1 |
| exact -0.5 LSB tie (round half up = toward +infinity) | 0 |
| -1 × -1 on all 16 taps (sum 2^34, tests the 4 guard bits) | 32767 |
| 32767.5 LSB, rounding pushes into saturation | 32767 |

### UVM testbench (`uvm/`)

```
 fir_test ─▶ fir_env
              ├─ fir_agent:  sequencer ─▶ driver ─▶ [ fir_core ] ─▶ monitor
              ├─ fir_scoreboard  ◀─ inputs, outputs, reset ─────────┤
              └─ fir_coverage    ◀─ inputs, outputs, reset ─────────┘
```

It uses the same golden model and assertions as the tests above, and adds situations
they do not cover:

- **Spacing:** samples arrive back-to-back or with random gaps of 1 to 8 clocks.
- **Reset in the middle:** each run sends 4 blocks of 300 samples, with a reset before
  each block, usually while samples are still inside the filter.
- **Two kinds of filter:** small coefficients that never saturate, so every rounding
  error is visible, and large ones that saturate often.

Coverage records input values, spacing, the -1 × -1 product, output saturation and
a reset while the filter is busy.

## Results

| Check | Result |
|---|---|
| Tests | 7 / 7 pass |
| Random test (`test_sb`) | 300 of 300 outputs checked, 0 mismatches, 0 left over |
| Coverage | input values 100%, -1 × -1 event 100%, output saturation 100% |
| UVM testbench | 20 of 20 seeds pass, all 5 coverage groups 100% in every seed |
| Assertions | 6 active, none fire on the correct design |
| Lint | 0 warnings (Verilator `-Wall`) |

## Bugs found and checks proven

Each check was proven by breaking the design on purpose and confirming it fails.

| Bug | Caught by | Result |
|---|---|---|
| Rounding removed | scoreboard | 89 of 300 outputs wrong, each exactly 1 LSB low |
| Output valid path shortened (latency 2 → 1) | `a_latency` | fired at sim time 35, the first output |
| Delay line stores 0 instead of the new sample | `a_shift_in` | fired at sim time 35, naming `x_q[0]` |
| Clamp removed | scoreboard + `a_clamp_hi` | 29 of 216 outputs wrapped negative (e.g. -19827 instead of 32767); assertion fired at sim time 115 |
| -1 × -1 never reached with uniform random coefficients | coverage | 0% → 100% after biasing coefficients to -32768 one time in four |

The UVM testbench was tested the same way. Each bug was run with 5 seeds and caught in
all 5; the correct design passed the same 5.

| Bug | Caught by | Result (seed 1) |
|---|---|---|
| Rounding removed | scoreboard | 432 of 1196 outputs wrong |
| Output lost when samples are back-to-back | `a_latency` | fired at sim time 95 |
| Reset does not clear the delay line | scoreboard | 33 of 1196 outputs wrong, starting after a mid-run reset |
| Bottom clamp removed | `a_clamp_lo` | fired at sim time 6095 |
| Delay line shifts without a valid sample | `a_hold` | fired at sim time 55 |

Two real findings along the way:
- When rounding was added to the golden model before the RTL, the scoreboard
  reported 129 mismatches, each off by exactly 1 LSB.
- A corner-case hand value written as `16'sd32768` wrapped to -32768. The DUT and
  the model agreed with each other, which pointed at the test, not the design.

## Repository layout

```
rtl/    fir_core.sv                         the design
tb/     fir_if.sv                           interface + clocking blocks
        fir_model_pkg.sv                    golden model
        fir_tb_pkg.sv                       transaction, driver, monitor, coverage, scoreboard
sva/    fir_sva.sv                          assertions, bound into fir_core
tests/  test_model.sv  test_delay.sv  test_mac.sv  test_txn.sv
        test_drv.sv    test_sb.sv     test_corners.sv
uvm/    fir_uvm_top.sv  fir_uvm_pkg.sv      top module and package
        fir_test.sv  fir_env.sv  fir_agent.sv  fir_item.sv  fir_rand_seq.sv
        fir_driver.sv  fir_monitor.sv  fir_scoreboard.sv  fir_coverage.sv
Makefile
HOW_TO_RUN.md                               setup and troubleshooting
```

## Running it

Needs Verilator 5 (developed with 5.052). Setup steps are in `HOW_TO_RUN.md`.

```
make test        # build and run all 7 tests
make test_sb     # run one test
make uvm         # UVM testbench, 20 seeds (needs the UVM library, see HOW_TO_RUN.md)
make lint        # Verilator lint, all warnings on
make clean
```

## What I would add next

A ready/valid handshake on the output. The filter currently has no `ready`
input, so it cannot wait if the block receiving its output is busy.
