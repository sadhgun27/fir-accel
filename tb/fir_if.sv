// -----------------------------------------------------------------------------
// Interface   : fir_if
// Description : Bundle of fir_core stream signals, with clocking blocks that
//               fix when the testbench drives and samples them.
// -----------------------------------------------------------------------------
interface fir_if (input logic clk);
  logic               rst_n;
  logic               in_valid;
  logic signed [15:0] in_data;
  logic               out_valid;
  logic signed [15:0] out_data;
  logic signed [15:0] coeff [fir_model_pkg::NTAPS];   // used by the UVM testbench only

  // Driver side: outputs change 1 time unit after the clock edge (no race)
  clocking drv_cb @(posedge clk);
    default output #1;
    output in_valid, in_data;
  endclocking

  // Monitor side: inputs are sampled just before the clock edge
  clocking mon_cb @(posedge clk);
    default input #1step;
    input in_valid, in_data, out_valid, out_data;
  endclocking
endinterface
