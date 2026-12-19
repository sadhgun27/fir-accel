// -----------------------------------------------------------------------------
// Package     : fir_tb_pkg
// Description : Class-based testbench components for fir_core.
// -----------------------------------------------------------------------------
package fir_tb_pkg;
  import fir_model_pkg::*;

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

  // Monitor: watches the pins only (never drives them) and turns what it sees
  // back into numbers for the scoreboard.
  class fir_monitor;
    virtual fir_if vif;
    mailbox #(logic signed [15:0]) in_mbx  = new();  // samples the DUT accepted
    mailbox #(logic signed [15:0]) out_mbx = new();  // outputs the DUT produced

    function new(virtual fir_if vif);
      this.vif = vif;
    endfunction

    task run();
      forever begin
        @(vif.mon_cb);
        if (vif.mon_cb.in_valid)  in_mbx.put(vif.mon_cb.in_data);
        if (vif.mon_cb.out_valid) out_mbx.put(vif.mon_cb.out_data);
      end
    endtask
  endclass

  // Functional coverage: counts which interesting values the test actually reached
  class fir_coverage;
    logic signed [15:0] s;   // the input sample being sampled
    bit minmin;              // 1 if this output used a -1 x -1 product (on any tap)
    logic signed [15:0] y_s; // the output value being sampled (DV4b)

    covergroup cg_in;
      cp_sample: coverpoint s {
        bins min  = {-16'sd32768};   // -32768 (-1.0): the -1 x -1 corner
        // TODO (DV4a): four more bins
        bins max ={16'sd32767};
        bins zero= {16'sd0};
        //   neg  : every value from -32767 to -1   (range syntax: {[a:b]})
        bins neg = {[-32767:-1]};
        //   pos  : every value from 1 to 32766
        bins pos = {[1:32766]};
      }
    endgroup

    // DV4c: one bin, "the -1 x -1 product happened at least once"
    covergroup cg_minmin;
      cp_minmin: coverpoint minmin {
        bins hit = {1};
      }
    endgroup

    // DV4b: output bins, "did the output ever clamp at the bottom / the top?"
    covergroup cg_out;
      cp_y: coverpoint y_s {
        bins sat_lo = {-16'sd32768};          // the smallest int16 value
        bins sat_hi = {16'sd32767};          // the largest int16 value
        bins other  = {[-32767:32766]};  // everything in between
      }
    endgroup

    function new();
      cg_in     = new();
      cg_minmin = new();
      cg_out    = new();
    endfunction

    function void sample_in(logic signed [15:0] v);
      s = v;
      cg_in.sample();
    endfunction

    function void sample_minmin(bit v);
      minmin = v;
      cg_minmin.sample();
    endfunction

    function void sample_out(logic signed [15:0] v);
      y_s = v;
      cg_out.sample();
    endfunction
  endclass

  // Scoreboard: predicts every output with the golden model and checks the DUT
  class fir_scoreboard;
    logic signed [15:0] coeff    [NTAPS];
    logic signed [15:0] hist     [NTAPS];
    logic signed [15:0] expected [$];
    int n_checked = 0;
    int errors    = 0;
    fir_coverage cov;

    function new(logic signed [15:0] coeff [NTAPS]);
      this.coeff = coeff;
      foreach (hist[k]) hist[k] = '0;
      cov = new();
    endfunction

    // One accepted input: shift it into the model's delay line, queue the prediction
    function void write_in(logic signed [15:0] s);
      bit minmin;
      cov.sample_in(s);
      for (int k = NTAPS-1; k > 0; k--) hist[k] = hist[k-1];
      hist[0] = s;

      // DV4c: did any tap multiply -32768 by -32768 for this output?
      minmin = 0;
      // TODO (DV4c): fill the 3 blanks, then remove the // from both lines
      for (int k = 0; k < NTAPS; k++)
      if (hist[k] == -16'sd32768 && coeff[k] == -16'sd32768) minmin = 1;
      cov.sample_minmin(minmin);

      expected.push_back(fir_model(hist, coeff));
    
    endfunction

    // One DUT output: compare it with the oldest prediction
    function void write_out(logic signed [15:0] y);
      logic signed [15:0] exp_v;
      if (expected.size()== 0) begin
        $display("UNEXPECTED output %0d(no prediction)", y);
        errors++;
        return;
        end
        exp_v=expected.pop_front();
        n_checked++;
        if(y !== exp_v)begin
          errors++;
           $display("MISMATCH #%0d: got %0d expected %0d", n_checked, y, exp_v);
           return;
        end
        cov.sample_out(y);
        
       

    endfunction

    // Pull from the monitor's mailboxes forever
    task run(fir_monitor mon);
      logic signed [15:0] v;
      fork
        forever begin mon.in_mbx.get(v);  write_in(v);  end
        forever begin mon.out_mbx.get(v); write_out(v); end
      join_none
    endtask
  endclass

endpackage
