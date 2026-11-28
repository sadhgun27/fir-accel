// -----------------------------------------------------------------------------
// Module      : fir_core
// Description : NTAPS-tap direct-form FIR filter, signed Q1.15 samples and
//               coefficients. One input sample per in_valid_i pulse.
// Parameters  : NTAPS (number of taps), DATA_W (sample/coefficient width)
// Clocks      : clk
// Resets      : rst_n (active low, asynchronous assert)
// -----------------------------------------------------------------------------
`default_nettype none

module fir_core #(
  parameter int NTAPS  = 16,
  parameter int DATA_W = 16
) (
  input  logic                     clk,
  input  logic                     rst_n,

  // input sample stream
  input  logic                     in_valid_i,
  input  logic signed [DATA_W-1:0] in_data_i,

  // filter coefficients, coeff_i[k] = h[k]
  input  logic signed [DATA_W-1:0] coeff_i [NTAPS],

  // output sample stream
  output logic                     out_valid_o,
  output logic signed [DATA_W-1:0] out_data_o
);

  // ---------------------------------------------------------------------------
  // Delay line: x_q[0] = newest sample, x_q[k] = sample from k inputs ago.
  // Same layout as x_hist in the golden model.
  // ---------------------------------------------------------------------------
  logic signed [DATA_W-1:0] x_q [NTAPS];

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for(int K=0;K<NTAPS;K++)
        x_q[K] <= '0;
      // TODO (Step 6a): clear every x_q entry to 0

    end else if (in_valid_i) begin
      // TODO (Step 6b): newest sample into x_q[0];
      //                 every older sample moves one place up (x_q[k] gets x_q[k-1])
         x_q[0]<=in_data_i;
         for(int K=1;K<NTAPS;K++)
          x_q[K]<=x_q[K-1];
       

    end
  end

  // ---------------------------------------------------------------------------
  // Multiply-accumulate and output: Steps 7 and 8
  // ---------------------------------------------------------------------------
  // Each product is Q2.30 (2*DATA_W bits). Adding NTAPS of them needs
  // $clog2(NTAPS) more bits, so 16 taps -> 32 + 4 = 36-bit accumulator.
  localparam int LP_ACC_W = 2*DATA_W + $clog2(NTAPS);
  logic signed [LP_ACC_W-1:0] acc;

  always_comb begin
    acc = '0;
    // TODO (Step 7): add every product x_q[K] * coeff_i[K] into acc
     for(int K=0;K<NTAPS;K++)
      acc += x_q[K] * coeff_i[K]; 

  end
  logic signed [LP_ACC_W-1:0] rounded;
  logic signed [DATA_W-1:0]   y_sat;
 always_comb begin
    rounded = (acc + (1 <<< (DATA_W-2))) >>> (DATA_W-1);
    if (rounded > (2**(DATA_W-1) - 1))
      y_sat = DATA_W'(2**(DATA_W-1) - 1);
    else if (rounded < -(2**(DATA_W-1)))
      y_sat = DATA_W'(-(2**(DATA_W-1)));
    else
      y_sat = DATA_W'(rounded);
  end
  // Output register. valid_q marks "x_q was just updated", so the output for
  // a sample appears two clock edges after its in_valid_i.
  logic                     valid_q;
  logic                     out_valid_q;
  logic signed [DATA_W-1:0] out_data_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      valid_q     <= 1'b0;
      out_valid_q <= 1'b0;
      out_data_q  <= '0;
    end else begin
      valid_q     <= in_valid_i;
      out_valid_q <= valid_q;
      // Q2.30 -> Q1.15 by dropping 15 fraction bits (Step 8: rounding + saturation)
    end out_data_q  <= y_sat;
  end   

  assign out_valid_o = out_valid_q;
  assign out_data_o  = out_data_q;
  

endmodule

`default_nettype wire
