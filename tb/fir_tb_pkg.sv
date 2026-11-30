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
    // makes -1 x -1 possible when a coefficient is also -32768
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

    // returns the sample as string 'sample={value}' for logs
    function string to_string();
      return $sformatf("sample=%0d", sample);
    endfunction
  endclass

  // Driver: turns transactions into pin activity on the fir_if interface
  class fir_driver;
    virtual fir_if vif;

    function new(virtual fir_if vif);
      this.vif = vif;
    endfunction

    // Present one sample for one clock with in_valid high
    task drive(fir_txn t);
      
      
     @(vif.drv_cb)
      begin
        vif.drv_cb.in_valid <=1'b1; // The DUT is informed about the Incoming Data
        vif.drv_cb.in_data <=t.sample; // Sample is put on the DUT's data input
        
      end
    endtask

    
    task idle();
      @(vif.drv_cb);
      vif.drv_cb.in_valid <= 1'b0;
    endtask
  endclass

endpackage
