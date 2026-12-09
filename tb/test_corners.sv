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
    // Case 1 (example): -1 x -1 on one tap.
    //   acc = (-32768)(-32768) = 2^30 = +1.0 in Q2.30
    //   rounded = (2^30 + 2^14) >>> 15 = 32768, which does not fit, so saturate -> 32767
    x = '{default: 0};  h = '{default: 0};
    x[0] = -16'sd32768;  h[0] = -16'sd32768;
    run_case("-1 x -1, one tap", 16'sd32767);

    // TODO (DV6a) Case 2: exact +0.5 LSB tie, which must round UP.
    //   Use h[0] = 1, the smallest coefficient. Pick x[0] so that acc = 2^14 exactly
    //   (half of one output LSB), then work out y_hand.
     x = '{default: 0};  h = '{default: 0};
     x[0] = 16'sd16384;  h[0] = 16'sd1;
     run_case("+0.5 tie rounds up", 16'sd1);
    // TODO (DV6b) Case 3: exact -0.5 LSB tie. Same as case 2 but negative.
    //   Round half UP means toward +infinity: is -0.5 LSB -> -1 or 0?
       x='{default:0}; h= '{default:0};
       x[0]=-16'sd16384; h[0] = 16'sd1;
       run_case("-0.5 tie rounds up to 0", 16'sd0);
    // TODO (DV6c) Case 4: -1 x -1 on ALL 16 taps.
    //   acc = 16 * 2^30 = 2^34: this tests the 4 guard bits in the 36-bit accumulator.
    //   Hint: '{default: ...} sets every element.
         x = '{default: -16'sd32768};  h = '{default:  -16'sd32768};
       run_case("-1 x -1, all 16 taps",  16'sd32767);

    // TODO (DV6d) Case 5: rounding pushes the result into saturation.
    //   Goal: acc = 32767 * 32768 + 16384 (= 32767.5 output LSBs).
    //   Tap 0 gives 32767 * 32768 with h[0] = -32768 and x[0] = ?
    //   Tap 1 adds the extra 16384 the same way as case 2.
       x = '{default: 0};  h = '{default: 0};
      x[0] = -16'sd32767;  h[0] = -16'sd32768;
      x[1] = 16'sd16384;  h[1] = 16'sd1;
      run_case("rounding pushes into saturation", 16'sd32767);

    $display("%s", (errors == 0) ? "CORNERS PASS" : "CORNERS FAIL");
    $finish;
  end
endmodule
