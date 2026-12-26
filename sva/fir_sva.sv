// -----------------------------------------------------------------------------
// Module      : fir_sva
// Description : Assertions (rules checked every clock) for fir_core.
//               Attached to every fir_core with `bind` (bottom of this file),
//               so the RTL itself is not changed and every test gets the checks.
// -----------------------------------------------------------------------------
`default_nettype none

module fir_sva #(
  parameter int NTAPS  = 16,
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
  input logic signed [DATA_W-1:0] x_q [NTAPS], // the delay line, x_q[0] is the newest
  input logic signed [ACC_W-1:0]  rounded,  // after rounding, before the clamp
  input logic signed [DATA_W-1:0] y_sat     // after the clamp
);

  localparam logic signed [DATA_W-1:0] LP_MAX = DATA_W'(2**(DATA_W-1) - 1);
  localparam logic signed [DATA_W-1:0] LP_MIN = DATA_W'(-(2**(DATA_W-1)));

  // Reset: the output must be idle and zero
  a_reset_idle: assert property (@(posedge clk)
    !rst_n |-> (!out_valid_o && out_data_o == '0))
    else $error("SVA a_reset_idle: output not zero during reset");

  // Latency: out_valid_o must equal in_valid_i from 2 clocks earlier
  // (a valid seen during reset does not count)
  a_latency: assert property (@(posedge clk) disable iff (!rst_n)
    out_valid_o == $past(in_valid_i && rst_n, 2))
    else $error("SVA a_latency: out_valid_o is not in_valid_i delayed by 2");

  // Delay line: a valid input sample must appear in x_q[0] on the next clock
  a_shift_in: assert property (@(posedge clk) disable iff (!rst_n)
    in_valid_i |=> (x_q[0] == $past(in_data_i)))
    else $error("SVA a_shift_in: x_q[0] did not take the new sample");

  // No valid: the whole delay line must keep its values. The taps are joined into
  // one wide signal because $past inside a generate loop is wrong in Verilator 5.052
  // (every copy gets the $past of tap 0).
  logic [NTAPS-1:0][DATA_W-1:0] line;
  for (genvar k = 0; k < NTAPS; k++) begin : g_line
    assign line[k] = x_q[k];
  end

  a_hold: assert property (@(posedge clk) disable iff (!rst_n)
    !in_valid_i |=> (line == $past(line)))
    else $error("SVA a_hold: delay line changed without a valid sample");

  // Top clamp: a rounded value above LP_MAX must give exactly LP_MAX (same clock)
  a_clamp_hi: assert property (@(posedge clk) disable iff (!rst_n)
    rounded > ACC_W'(LP_MAX) |-> (y_sat == LP_MAX))
    else $error("SVA a_clamp_hi: big value was not clamped to the max");

  // Bottom clamp: the same rule at the other end
  a_clamp_lo: assert property (@(posedge clk) disable iff (!rst_n)
    rounded < ACC_W'(LP_MIN) |-> (y_sat == LP_MIN))
    else $error("SVA a_clamp_lo: small value was not clamped to the min");

endmodule

// Attach fir_sva inside every fir_core. Names on the right are fir_core's own.
bind fir_core fir_sva #(.NTAPS(NTAPS), .DATA_W(DATA_W), .ACC_W(LP_ACC_W)) u_sva (
  .clk, .rst_n, .in_valid_i, .in_data_i, .out_valid_o, .out_data_o,
  .x_q     (x_q),
  .rounded (rounded),
  .y_sat   (y_sat)
);

`default_nettype wire
