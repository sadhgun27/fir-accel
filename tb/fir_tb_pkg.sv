// -----------------------------------------------------------------------------
// Package     : fir_tb_pkg
// Description : Class-based testbench components for fir_core.
// -----------------------------------------------------------------------------
package fir_tb_pkg;

  // One input sample, which is randomized with constraints which are weighted 
  class fir_txn;
    rand logic signed [15:0] sample;

    // constraint c_corners
    //   about 10% each of the probability: -32768 (min) possible value i.e = -1 in q1.15, 32767 (max) ~= 0.99997, 0
    // // makes -1 x -1 possible when a coefficient is also -32768
    // Above ones are the corner cases Which are very rare if randomly generated.  
    //   the remaining ~70%: any other value between the min and max; together all of those account to the 70% of the occurences
    constraint c_corners{
      sample dist{
        -32768 := 10,
         32767 := 10,
         0 := 10,
         [-32767:-1]:/35,
         [1:32766] :/35
      };
    }

    // This Will call the funtion to_string which will return the sample as 'sample={value}'
    function string to_string();
      return $sformatf("sample=%0d", sample);
    endfunction
  endclass

endpackage
