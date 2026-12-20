// Directed corner cases that random stimulus almost never reaches.
// Each case sets a delay-line history x[] and coefficients h[], pushes the
// history into the DUT, and checks the output against BOTH the golden model
// and a value calculated by hand (so a shared mistake in model and RTL is caught).
module test_corners;
  import fir_model_pkg::*;

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;

  logic in_valid = 0;
  logic signed [15:0] in_data = 0;
  logic out_valid;
  logic signed [15:0] out_data;

  logic signed [15:0] x [NTAPS];   // x[0] = newest sample, x[k] = sample k inputs ago
  logic signed [15:0] h [NTAPS];   // coefficients, driven straight into the DUT
  int errors = 0;

  fir_core #(.NTAPS(NTAPS)) dut (
    .clk, .rst_n,
    .in_valid_i(in_valid), .in_data_i(in_data),
    .coeff_i(h),
    .out_valid_o(out_valid), .out_data_o(out_data)
  );

  // Clear the delay line, push x[] oldest first, wait for the output, compare.
  task automatic run_case(input string name, input logic signed [15:0] y_hand);
    logic signed [15:0] y_model;
    y_model = fir_model(x, h);

    @(negedge clk) rst_n = 0;
    @(negedge clk) rst_n = 1;
    for (int k = NTAPS-1; k >= 0; k--) begin
      @(negedge clk);
      in_valid = 1; in_data = x[k];
    end
    @(negedge clk) in_valid = 0;
    repeat (2) @(negedge clk);   // output register settles and then holds

    if (out_data !== y_hand || y_model !== y_hand) errors++;
    $display("  %-26s dut=%6d model=%6d hand=%6d  %s", name, out_data, y_model, y_hand,
             (out_data === y_hand && y_model === y_hand) ? "ok" : "FAIL");
  endtask

  initial begin
    // Case 1: -1 x -1 on one tap.
    //   acc = (-32768)(-32768) = 2^30 = +1.0 in Q2.30
    //   rounded = (2^30 + 2^14) >>> 15 = 32768, which does not fit, so saturate -> 32767
    x = '{default: 0};  h = '{default: 0};
    x[0] = -16'sd32768;  h[0] = -16'sd32768;
    run_case("-1 x -1, one tap", 16'sd32767);

    // Case 2: exact +0.5 LSB tie must round up.
    //   16384 * 1 = 2^14 = half of one output LSB -> rounds to 1
    x = '{default: 0};  h = '{default: 0};
    x[0] = 16'sd16384;  h[0] = 16'sd1;
    run_case("+0.5 tie rounds up", 16'sd1);

    // Case 3: exact -0.5 LSB tie. Round half up means toward +infinity -> 0, not -1
    x = '{default: 0};  h = '{default: 0};
    x[0] = -16'sd16384;  h[0] = 16'sd1;
    run_case("-0.5 tie rounds up to 0", 16'sd0);

    // Case 4: -1 x -1 on all 16 taps.
    //   acc = 16 * 2^30 = 2^34: exercises the 4 guard bits of the 36-bit accumulator
    x = '{default: -16'sd32768};  h = '{default: -16'sd32768};
    run_case("-1 x -1, all 16 taps", 16'sd32767);

    // Case 5: rounding pushes the result into saturation.
    //   acc = 32767 * 32768 + 16384 = 32767.5 output LSBs -> rounds to 32768 -> clamp to 32767
    x = '{default: 0};  h = '{default: 0};
    x[0] = -16'sd32767;  h[0] = -16'sd32768;
    x[1] = 16'sd16384;   h[1] = 16'sd1;
    run_case("rounding pushes into saturation", 16'sd32767);

    $display("%s", (errors == 0) ? "CORNERS PASS" : "CORNERS FAIL");
    $finish;
  end
endmodule
