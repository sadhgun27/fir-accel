// -----------------------------------------------------------------------------
// Class       : fir_test
// Description : Sends 4 blocks of random samples. Before each block it resets
//               the filter, usually with samples still inside, and loads new
//               coefficients.
// -----------------------------------------------------------------------------
class fir_test extends uvm_test;
  `uvm_component_utils(fir_test)

  fir_env env;
  virtual fir_if vif;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    env = fir_env::type_id::create("env", this);
    if (!uvm_config_db #(virtual fir_if)::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "virtual interface not found")
  endfunction

  // Reset for 3 clocks and load a new filter. Changes on the falling edge (no race).
  //   big = 0: the 16 coefficients add up to less than 1, so the output never
  //            saturates and every rounding error is visible
  //   big = 1: often saturates, and 1 in 4 coefficients is -1.0
  task reset_and_load(bit big);
    @(negedge vif.clk);
    vif.rst_n = 1'b0;
    for (int k = 0; k < NTAPS; k++) begin
      if (!big)                            vif.coeff[k] = 16'($urandom_range(0, 4000) - 2000);
      else if ($urandom_range(0, 3) == 0)  vif.coeff[k] = -16'sd32768;
      else                                 vif.coeff[k] = 16'($urandom);
    end
    repeat (3) @(negedge vif.clk);
    vif.rst_n = 1'b1;
  endtask

  task run_phase(uvm_phase phase);
    fir_rand_seq seq;
    phase.raise_objection(this);
    for (int b = 0; b < 4; b++) begin
      reset_and_load(b % 2 == 1);
      seq = fir_rand_seq::type_id::create("seq");
      seq.start(env.agt.sqr);
      repeat ($urandom_range(0, 3)) @(posedge vif.clk);
    end
    repeat (5) @(posedge vif.clk);         // let the last outputs come out
    phase.drop_objection(this);
  endtask
endclass
