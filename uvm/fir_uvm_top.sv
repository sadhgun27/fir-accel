// Top of the UVM testbench: clock, interface, fir_core, and the call to run_test.
// The test itself (reset, coefficients, samples) is in fir_test.sv.
module fir_uvm_top;
  import uvm_pkg::*;
  import fir_uvm_pkg::*;
  import fir_model_pkg::NTAPS;

  logic clk = 0;
  always #5 clk = ~clk;

  fir_if vif (clk);

  fir_core #(.NTAPS(NTAPS)) dut (
    .clk         (clk),
    .rst_n       (vif.rst_n),
    .in_valid_i  (vif.in_valid),
    .in_data_i   (vif.in_data),
    .coeff_i     (vif.coeff),
    .out_valid_o (vif.out_valid),
    .out_data_o  (vif.out_data)
  );

  initial begin
    // start in reset; fir_test releases it
    vif.rst_n = 0; vif.in_valid = 0; vif.in_data = 0;
    for (int k = 0; k < NTAPS; k++) vif.coeff[k] = '0;

    uvm_config_db #(virtual fir_if)::set(null, "*", "vif", vif);
    run_test("fir_test");
  end
endmodule