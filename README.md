# fir-accel

A 16-tap fixed-point FIR filter in SystemVerilog, verified bit-exact against a
golden model with a self-checking scoreboard.

This is milestone 1 of a larger DSP accelerator: the filter core on its own,
with no bus interface yet.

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
| Accumulator | 36 bits (32 + log2(16)), so the sum cannot overflow |
| Output conversion | round half up (`(acc + 2^14) >>> 15`), then saturate to [-32768, 32767] |
| Latency | 2 clock cycles from `in_valid_i` to `out_valid_o` |
| Reset | `rst_n`, active low, asynchronous assert |

### Ports

| Port | Direction | Width | Description |
|---|---|---|---|
| `clk` | in | 1 | clock |
| `rst_n` | in | 1 | active-low reset |
| `in_valid_i` | in | 1 | a new sample is on `in_data_i` this cycle |
| `in_data_i` | in | 16 | input sample, Q1.15 |
| `coeff_i[16]` | in | 16 each | filter coefficients h[0]..h[15], Q1.15 |
| `out_valid_o` | out | 1 | `out_data_o` holds a new output sample |
| `out_data_o` | out | 16 | filtered output sample, Q1.15 |

Why round and saturate: the 36-bit sum has to shrink to 16 bits at the output.
Truncating would always round down (a DC bias), and wrapping on overflow would
flip the sign of large outputs. Precision is kept in full through the whole sum
and reduced only once, at the end.

## Verification

| Test | What it checks |
|---|---|
| `test_model` | the golden model against hand-calculated results (0.75 × 0.5 = 12288) |
| `test_delay` | the delay line: pushes 1, 2, 3, 4 and checks every register after each push |
| `test_mac` | the full filter against the golden model through a scoreboard |

`test_mac` feeds an impulse (0.5 followed by zeros, so the output equals 0.5·h[k])
and then 200 random full-scale samples. Each input is also sent to the golden
model, whose prediction goes into a queue; each valid output is compared with
the oldest prediction. The coefficients sum to about 6 in magnitude, so random
inputs regularly drive the output into saturation.

Results:

```
test_model   Test 1 PASS, Test 2 PASS
test_delay   DELAY LINE PASS (0 errors)
test_mac     MAC PASS: 216 outputs checked, 0 mismatches
lint         0 warnings (Verilator -Wall)
```

When rounding was added, the golden model was updated first. The scoreboard
reported 129 mismatches, each off by exactly one LSB, which showed it detects a
one-bit rounding difference. Updating the RTL brought it back to 0 mismatches.

## Running it

Needs Verilator 5 (developed with 5.052).

```
make test        # all tests
make test_mac    # one test
make lint        # Verilator lint, all warnings on
make clean
```

## Repository layout

```
rtl/   fir_core.sv           synthesizable design
tb/    fir_model_pkg.sv      golden model
       test_model.sv         golden model check
       test_delay.sv         delay line test
       test_mac.sv           scoreboard test against the golden model
Makefile
```

## Next steps

- Class-based constrained-random testbench with functional coverage and SVA
- Directed corner cases: -1 × -1, exact rounding halves, both saturation limits
- Synthesis area and timing report
- AXI-Stream interface with back-pressure
