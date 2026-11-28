// -----------------------------------------------------------------------------
// Module      : fir_core
// Description : NTAPS-tap direct-form FIR filter. Signed Q1.15 samples and
//               coefficients, one input sample per in_valid_i pulse.
//               Output is rounded (half up) and saturated back to Q1.15.
// Parameters  : NTAPS  - number of taps (samples kept in the delay line)
//               DATA_W - sample / coefficient width in bits
// Latency     : out_valid_o follows in_valid_i by 2 clock cycles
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

  // Delay line: x_q[0] holds the newest sample, x_q[k] the sample from k inputs ago
  logic signed [DATA_W-1:0] x_q [NTAPS];

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (int K = 0; K < NTAPS; K++)
        x_q[K] <= '0;
    end else if (in_valid_i) begin
      x_q[0] <= in_data_i;
      for (int K = 1; K < NTAPS; K++)
        x_q[K] <= x_q[K-1];
    end
  end

  // Multiply-accumulate. Each product is 2*DATA_W bits (Q2.30); summing NTAPS
  // of them grows by $clog2(NTAPS) bits, so 16 taps need 32 + 4 = 36 bits.
  localparam int LP_ACC_W = 2*DATA_W + $clog2(NTAPS);

  logic signed [LP_ACC_W-1:0] acc;
  logic signed [LP_ACC_W-1:0] rounded;
  logic signed [DATA_W-1:0]   y_sat;

  always_comb begin
    acc = '0;
    for (int K = 0; K < NTAPS; K++)
      acc += x_q[K] * coeff_i[K];
  end

  // Back to Q1.15: add half an LSB and shift (round half up), then clamp to
  // the DATA_W range so an overflow cannot wrap around and flip the sign
  always_comb begin
    rounded = (acc + (1 <<< (DATA_W-2))) >>> (DATA_W-1);
    if (rounded > (2**(DATA_W-1) - 1))
      y_sat = DATA_W'(2**(DATA_W-1) - 1);
    else if (rounded < -(2**(DATA_W-1)))
      y_sat = DATA_W'(-(2**(DATA_W-1)));
    else
      y_sat = DATA_W'(rounded);
  end

  // Output register. valid_q marks the cycle after x_q was updated
  logic                     valid_q;
  logic                     out_valid_q;
  logic signed [DATA_W-1:0] out_data_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      valid_q     <= 1'b0;
      out_valid_q <= 1'b0;
      out_data_q  <= '0;
    end 
    else 
    begin
      valid_q     <= in_valid_i;
      out_valid_q <= valid_q;
      out_data_q  <= y_sat;
    end
  end

  assign out_valid_o = out_valid_q;
  assign out_data_o  = out_data_q;

endmodule

`default_nettype wire
