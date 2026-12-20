// Checks fir_core outputs against the golden model, sample by sample.
//   Phase 1: impulse (0.5 then zeros)  -> output should be 0.5 * h[k] for each k
//   Phase 2: 200 random samples
module test_mac;
  import fir_model_pkg::*;

  logic clk = 0, rst_n = 0;
  logic in_valid = 0;
  logic signed [15:0] in_data = 0;
  logic signed [15:0] coeff [NTAPS];
  logic out_valid;
  logic signed [15:0] out_data;

  logic signed [15:0] hist [NTAPS] = '{default: 0};   // model's copy of the delay line
  logic signed [15:0] expected [$];                    // queue of expected outputs
  int n_checked = 0, errors = 0;

  always #5 clk = ~clk;

  fir_core #(.NTAPS(NTAPS)) dut (
    .clk, .rst_n,
    .in_valid_i(in_valid), .in_data_i(in_data),
    .coeff_i(coeff),
    .out_valid_o(out_valid), .out_data_o(out_data)
  );

  // push one sample: drive it into the DUT and predict the output with the model
  task automatic push(input logic signed [15:0] s);
    @(negedge clk);
    in_valid = 1; in_data = s;
    for (int k = NTAPS-1; k > 0; k--) hist[k] = hist[k-1];
    hist[0] = s;
    expected.push_back(fir_model(hist, coeff));
  endtask

  // scoreboard: every valid output is compared with the oldest prediction
  always @(posedge clk) begin
    if (rst_n && out_valid) begin
      logic signed [15:0] exp_v;
      exp_v = expected.pop_front();
      n_checked++;
      if (out_data !== exp_v) begin
        errors++;
        if (errors <= 5) $display("  MISMATCH #%0d: got %0d, expected %0d", n_checked, out_data, exp_v);
      end
    end
  end

  initial begin
    for (int k = 0; k < NTAPS; k++) coeff[k] = 16'((k % 2 == 0 ? 1 : -1) * (k + 1) * 1500);
    repeat (2) @(negedge clk);
    rst_n = 1;

    push(16'sd16384);                                   // impulse: 0.5
    for (int i = 1; i < NTAPS; i++) push(16'sd0);
    for (int i = 0; i < 200; i++) push(16'($urandom));  // random samples

    @(negedge clk); in_valid = 0;
    repeat (4) @(negedge clk);                          // let the pipeline drain
    $display("%s: %0d outputs checked, %0d mismatches",
             (errors == 0 && n_checked == NTAPS + 200) ? "MAC PASS" : "MAC FAIL", n_checked, errors);
    $finish;
  end
endmodule
