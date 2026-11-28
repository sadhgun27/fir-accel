// Quick directed check of the golden model against hand-calculated answers.
module test_model;
  import fir_model_pkg::*;

  logic signed [15:0] x [NTAPS];
  logic signed [15:0] h [NTAPS];
  logic signed [15:0] y;

  initial begin
    // Test 1: your hand calculation, 0.75 x 0.5 = 0.375, on tap 0 only
    x = '{default: 0};  h = '{default: 0};
    x[0] = 16'sd24576;  h[0] = 16'sd16384;
    y = fir_model(x, h);
    $display("Test 1: y = %0d (expect 12288)  %s", y, (y == 12288) ? "PASS" : "FAIL");

    // Test 2: two taps, 0.5*0.5 + 0.25*0.5 = 0.375
    x = '{default: 0};  h = '{default: 0};
    x[0] = 16'sd16384;  h[0] = 16'sd16384;
    x[1] = 16'sd8192;   h[1] = 16'sd16384;
    y = fir_model(x, h);
    $display("Test 2: y = %0d (expect 12288)  %s", y, (y == 12288) ? "PASS" : "FAIL");

    $finish;
  end
endmodule
