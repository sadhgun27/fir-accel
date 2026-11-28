// -----------------------------------------------------------------------------
// Package     : fir_model_pkg
// Description : Golden model of the FIR filter. Computes the bit-exact output
//               the RTL must produce, including rounding and saturation.
// Format      : samples and coefficients are signed Q1.15 (16 bits)
// -----------------------------------------------------------------------------
package fir_model_pkg;

  parameter int NTAPS = 16;

  // One output sample y[n], in Q1.15.
  //   x_hist[0] = newest sample x[n], x_hist[k] = x[n-k]
  //   h[k]      = coefficient k
  function automatic logic signed [15:0] fir_model(
      input logic signed [15:0] x_hist [NTAPS],
      input logic signed [15:0] h      [NTAPS]);

    longint acc     = 0;   // 64 bits: far more than the 36 the sum needs
    longint rounded = 0;

    for (int K = 0; K < NTAPS; K++)
      acc += x_hist[K] * h[K];

    // Q2.30 -> Q1.15 with round half up, then saturate to the 16-bit range
    rounded = (acc + (1 <<< 14)) >>> 15;
    if (rounded > 32767)
      return 16'sd32767;
    else if (rounded < -32768)
      return -16'sd32768;
    else
      return 16'(rounded);
  endfunction

endpackage
