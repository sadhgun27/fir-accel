// -----------------------------------------------------------------------------
// Class       : fir_scoreboard
// Description : Compares every fir_core output with the golden model.
//               One prediction is queued per input sample. A reset throws away
//               the queue and the sample history, as it does in the design.
// -----------------------------------------------------------------------------
`uvm_analysis_imp_decl(_in)
`uvm_analysis_imp_decl(_out)
`uvm_analysis_imp_decl(_rst)

class fir_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(fir_scoreboard)

  uvm_analysis_imp_in  #(fir_item, fir_scoreboard) in_i;
  uvm_analysis_imp_out #(fir_item, fir_scoreboard) out_o;
  uvm_analysis_imp_rst #(bit, fir_scoreboard)      rst_i;

  virtual fir_if vif;
  coeff_t coeff;
  logic signed [15:0] hist [NTAPS];
  logic signed [15:0] expected [$];
  int n_checked = 0;
  int n_dropped = 0;    // predictions thrown away because a reset came first
  int errors    = 0;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    in_i  = new("in_i", this);
    out_o = new("out_o", this);
    rst_i = new("rst_i", this);
    if (!uvm_config_db #(virtual fir_if)::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "virtual interface not found")
  endfunction

  // Reset: forget everything and pick up the coefficients for the next block
  function void write_rst(bit t);
    n_dropped += expected.size();
    expected.delete();
    for (int k = 0; k < NTAPS; k++) begin
      hist[k]  = '0;
      coeff[k] = vif.coeff[k];
    end
  endfunction

  function void write_in(fir_item t);
    for (int k = NTAPS-1; k > 0; k--) hist[k] = hist[k-1];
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
    if (n_checked > 0 && errors == 0 && expected.size() == 0)
      `uvm_info("SB", $sformatf("ALL PASSED: %0d checked, %0d dropped by reset",
                                n_checked, n_dropped), UVM_LOW)
    else
      `uvm_error("SB", $sformatf("FAILED: %0d checked, %0d errors, %0d left over",
                                 n_checked, errors, expected.size()))
  endfunction
endclass
