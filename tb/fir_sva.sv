// -----------------------------------------------------------------------------
// Module      : fir_sva
// Description : Assertions (rules checked every clock) for fir_core.
//               Attached to every fir_core with `bind` (bottom of this file),
//               so the RTL itself is not changed and every test gets the checks.
// -----------------------------------------------------------------------------
`default_nettype none

module fir_sva #(
  parameter int DATA_W = 16,
  parameter int ACC_W  = 36
) (
  input logic                     clk,
  input logic                     rst_n,
  input logic                     in_valid_i,
  input logic signed [DATA_W-1:0] in_data_i,
  input logic                     out_valid_o,
  input logic signed [DATA_W-1:0] out_data_o,
  // internal signals of fir_core, reachable because of `bind`
  input logic signed [DATA_W-1:0] x0,       // x_q[0], the newest sample
  input logic signed [ACC_W-1:0]  rounded,  // after rounding, before the clamp
  input logic signed [DATA_W-1:0] y_sat     // after the clamp
);

  localparam logic signed [DATA_W-1:0] LP_MAX = DATA_W'(2**(DATA_W-1) - 1);

  // Worked example: during reset, the output must be idle and zero
  a_reset_idle: assert property (@(posedge clk)
    !rst_n |-> (!out_valid_o && out_data_o == '0))
    else $error("SVA a_reset_idle: output not zero during reset");

  // latency. out_valid_o must equal what in_valid_i was
  //               2 clocks ago. Tool: $past(signal, N)
  a_latency: assert property (@(posedge clk) disable iff (!rst_n)
    out_valid_o == $past(in_valid_i, 2))
    else $error("SVA a_latency: out_valid_o is not in_valid_i delayed by 2");

  //  delay line. If in_valid_i is high on this clock, then on the
  //               NEXT clock x0 must hold the in_data_i from this clock.
  //               |=> (next clock) and $past(signal)
  a_shift_in: assert property (@(posedge clk) disable iff (!rst_n)
    in_valid_i |=> (x0 == $past(in_data_i)))
    else $error("SVA a_shift_in: x_q[0] did not take the new sample");

  // top clamp. If the rounded value is above LP_MAX, then y_sat
  //               must be exactly LP_MAX (on the same clock, so use |-> )
  a_clamp_hi: assert property (@(posedge clk) disable iff (!rst_n)
    rounded > ACC_W'(LP_MAX) |-> (y_sat == LP_MAX))
    else $error("SVA a_clamp_hi: big value was not clamped to the max");

endmodule

// Attach fir_sva inside every fir_core. Names on the right are fir_core's own.
bind fir_core fir_sva #(.DATA_W(DATA_W), .ACC_W(LP_ACC_W)) u_sva (
  .clk, .rst_n, .in_valid_i, .in_data_i, .out_valid_o, .out_data_o,
  .x0      (x_q[0]),
  .rounded (rounded),
  .y_sat   (y_sat)
);

`default_nettype wire
