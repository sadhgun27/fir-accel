// -----------------------------------------------------------------------------
// Package     : fir_model_pkg
// Description : Golden reference model for the FIR filter. Computes the
//               bit-exact expected output so the testbench can check the RTL.
// Format      : samples and coefficients are signed Q1.15 (16 bits)
// -----------------------------------------------------------------------------
package fir_model_pkg;

  parameter int NTAPS = 16;

  // One FIR output sample.
  //   x_hist[0] = newest sample x[n], x_hist[1] = x[n-1], ... x_hist[NTAPS-1]
  //   h[k]      = coefficient k
  
  // Returns y[n] in Q1.15.
  function automatic logic signed [15:0] fir_model(
      input logic signed [15:0] x_hist [NTAPS],
      input logic signed [15:0] h      [NTAPS]);

    longint acc = 0;   // 64-bit accumulator: products are Q2.30, so no overflow
    longint rounded=0;
    
    // TODO (Step 5): multiply-accumulate every tap into acc.
    //   acc must end up as  x_hist[0]*h[0] + x_hist[1]*h[1] + ... (all NTAPS taps)
      for(int K = 0; K< NTAPS;K++)
          acc += x_hist[K]*h[K];

       
    // Q2.30 sum -> Q1.15 by dropping 15 fraction bits.
    // (Step 8 replaces this line with proper rounding + saturation.)
     rounded =(acc + (1<<<14) )>>> 15;
     if (rounded> 32767)
      return 16'sd32767;
      else if(rounded< -32768)
       return -16'sd32768;
      else
        return 16'(rounded);
     

    
  endfunction

endpackage
