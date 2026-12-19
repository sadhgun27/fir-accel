// Full stimulus -> DUT -> monitor -> scoreboard loop.
// 300 random samples; every output must match the golden model and none may be lost.
module test_sb;
  import fir_tb_pkg::*;
  import fir_model_pkg::NTAPS;

  logic clk = 0;
  always #5 clk = ~clk;

  fir_if vif (clk);
  logic signed [15:0] coeff [NTAPS];

  fir_core #(.NTAPS(NTAPS)) dut (
    .clk         (clk),
    .rst_n       (vif.rst_n),
    .in_valid_i  (vif.in_valid),
    .in_data_i   (vif.in_data),
    .coeff_i     (coeff),
    .out_valid_o (vif.out_valid),
    .out_data_o  (vif.out_data)
  );

  initial begin
    fir_driver     drv;
    fir_monitor    mon;
    fir_scoreboard sb;
    fir_txn        t;
    static int N = 300;

    for (int k = 0; k < NTAPS; k++)
     coeff[k] = ($urandom_range(0,3)==0) ?-16'sd32768 :16'($urandom);
    drv = new(vif);
    mon = new(vif);
    sb  = new(coeff);

    vif.rst_n = 0; vif.in_valid = 0; vif.in_data = 0;
    repeat (2) @(posedge clk);
    vif.rst_n = 1;

    fork
      mon.run();
    join_none
    sb.run(mon);

    repeat (N) begin
      t = new();
      if (t.randomize() == 0) $fatal(1, "randomize failed");
      drv.drive(t);
    end
    drv.idle();
    repeat (5) @(posedge clk);

    $display("checked %0d of %0d, %0d mismatches, %0d predictions left over",
             sb.n_checked, N, sb.errors, sb.expected.size());
    $display("%s", (sb.n_checked == N && sb.errors == 0 && sb.expected.size() == 0)
                   ? "SB PASS" : "SB FAIL");
    $display("COVERAGE input samples: %0.1f%%", sb.cov.cg_in.get_inst_coverage());
    $display("COVERAGE -1 x -1 event: %0.1f%%", sb.cov.cg_minmin.get_inst_coverage());
    $display("COVERAGE output: %0.1f%%", sb.cov.cg_out.get_inst_coverage());
    $finish;
  end
endmodule
