// Full stimulus -> DUT -> monitor -> scoreboard loop.
// 300 random samples; every output must match the golden model and none may be lost.
module fir_uvm_top;
  import uvm_pkg::*;
  import fir_uvm_pkg::*;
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
    for (int k = 0; k < NTAPS; k++)
      coeff[k] = ($urandom_range(0,3)==0) ? -16'sd32768 : 16'($urandom);

    uvm_config_db #(virtual fir_if)::set(null, "*", "vif", vif);
    uvm_config_db #(coeff_t)::set(null, "*", "coeff", coeff);
    run_test("fir_test");
  end

  initial begin
    vif.rst_n = 0; vif.in_valid = 0; vif.in_data = 0;
    repeat (2) @(posedge clk);
    vif.rst_n = 1;
  end
endmodule