// Checks fir_driver: sends 100 random transactions through the interface and
// counts the outputs. Every accepted input must produce exactly one output.
module test_drv;
  import fir_tb_pkg::*;
  import fir_model_pkg::NTAPS;

  logic clk = 0;
  always #5 clk = ~clk;

  fir_if vif (clk);
  logic signed [15:0] coeff [NTAPS] = '{default: 16'sd1000};

  fir_core #(.NTAPS(NTAPS)) dut (
    .clk         (clk),
    .rst_n       (vif.rst_n),
    .in_valid_i  (vif.in_valid),
    .in_data_i   (vif.in_data),
    .coeff_i     (coeff),
    .out_valid_o (vif.out_valid),
    .out_data_o  (vif.out_data)
  );

  int n_in = 0, n_out = 0;
  always @(posedge clk) begin
    if (vif.rst_n && vif.in_valid)  n_in++;
    if (vif.rst_n && vif.out_valid) n_out++;
  end

  initial begin
    static fir_driver drv = new(vif);
    fir_txn t;
    static int N = 100;

    vif.rst_n = 0; vif.in_valid = 0; vif.in_data = 0;
    repeat (2) @(posedge clk);
    vif.rst_n = 1;

    repeat (N) begin
      t = new();
      if (t.randomize() == 0) $fatal(1, "randomize failed");
      drv.drive(t);
    end
    drv.idle();
    repeat (5) @(posedge clk);

    $display("inputs seen %0d, outputs seen %0d (expected %0d each)", n_in, n_out, N);
    $display("%s", (n_in == N && n_out == N) ? "DRV PASS" : "DRV FAIL");
    $finish;
  end
endmodule
