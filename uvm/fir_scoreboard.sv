// An fir_scoreboard is a class and it extends the uvm's scoreboard class. 
// It compares the expected output from the golden model with the actual output from the DUT. 
//It also keeps track of the number of errors and the number of samples checked.

`uvm_analysis_imp_decl(_in)
`uvm_analysis_imp_decl(_out)

class fir_scoreboard extends uvm_scoreboard;
  `uvm_component_utils (fir_scoreboard)
  uvm_analysis_imp_in #(fir_item, fir_scoreboard) in_i;
  uvm_analysis_imp_out #(fir_item, fir_scoreboard) out_o;

 function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  coeff_t coeff;
  logic signed [15:0] hist[NTAPS];
  logic signed [15:0] expected [$];
  int n_checked = 0;
  int errors = 0;
  
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    in_i = new("in_i", this);
    out_o = new("out_o", this);
    if(!uvm_config_db #(coeff_t)::get(this,"","coeff", coeff))
      `uvm_fatal("NOCOEFF", "coeff not found in config_db");
      for (int k = 0; k < NTAPS; k++) hist[k] = '0;
  endfunction
  
  function void write_in(fir_item t);
    for(int k = NTAPS-1; k > 0; k--) hist[k] = hist[k-1];
    hist[0] = t.sample;
    expected.push_back(fir_model(hist, coeff));
  endfunction
  
  function void write_out(fir_item t);
    logic signed [15:0] exp_v;
    if (expected.size() == 0) begin
      `uvm_error("UNEXPECTED", "output with no prediction")
      errors++;
      return;
    end
    exp_v = expected.pop_front();
    n_checked++;
    if (t.sample !== exp_v) begin
      errors++;
      `uvm_error("MISMATCH", $sformatf("expected %0d, got %0d", exp_v, t.sample))
    end
  endfunction
  function void report_phase(uvm_phase phase);
   super.report_phase(phase);
   if(n_checked>0 && errors == 0 && expected.size() == 0)
      `uvm_info("SB",$sformatf("ALL PASSED: %0d samples checked", n_checked), UVM_LOW)
      else
       `uvm_error("SB",$sformatf("FAILED:%0d samples checked, %0d errors occured, %0d leftovers remain ", n_checked, errors, expected.size()))
  endfunction
endclass
