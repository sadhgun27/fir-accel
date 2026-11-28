// Directed check of the fir_core delay line: push 1,2,3,4 and compare x_q.
module test_delay;
  localparam int NTAPS = 16;

  logic clk = 0, rst_n = 0;
  logic in_valid = 0;
  logic signed [15:0] in_data = 0;
  logic signed [15:0] coeff [NTAPS] = '{default: 0};
  logic out_valid;
  logic signed [15:0] out_data;
  int errors = 0;

  always #5 clk = ~clk;

  fir_core #(.NTAPS(NTAPS)) dut (
    .clk, .rst_n,
    .in_valid_i(in_valid), .in_data_i(in_data),
    .coeff_i(coeff),
    .out_valid_o(out_valid), .out_data_o(out_data)
  );

  // After pushing sample s (s = 1..4), slot k must hold s-k (or 0 if not yet filled)
  task automatic check(input int s);
    for (int k = 0; k < 4; k++) begin
      int expect_v = (s - k > 0) ? s - k : 0;
      if (dut.x_q[k] !== 16'(expect_v)) begin
        $display("  FAIL after push %0d: x_q[%0d] = %0d, expected %0d", s, k, dut.x_q[k], expect_v);
        errors++;
      end
    end
    $display("after push %0d: x_q[0..3] = %0d %0d %0d %0d",
             s, dut.x_q[0], dut.x_q[1], dut.x_q[2], dut.x_q[3]);
  endtask

  initial begin
    // hold reset for two cycles; drive inputs on the falling edge (no race)
    repeat (2) @(negedge clk);
    rst_n = 1;
    for (int s = 1; s <= 4; s++) begin
      @(negedge clk); in_valid = 1; in_data = 16'(s);
      @(negedge clk); in_valid = 0;
      check(s);
    end
    $display("%s (%0d errors)", (errors == 0) ? "DELAY LINE PASS" : "DELAY LINE FAIL", errors);
    $finish;
  end
endmodule
