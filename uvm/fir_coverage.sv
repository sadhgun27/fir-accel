// -----------------------------------------------------------------------------
// Class       : fir_coverage
// Description : Listens to the monitor's input samples (in_ap) and records
//               which value ranges were hit. Same bins as cg_in in
//               tb/fir_tb_pkg.sv. Reports the coverage % at the end.
// -----------------------------------------------------------------------------
class fir_coverage extends uvm_subscriber #(fir_item);
  `uvm_component_utils(fir_coverage)

  logic signed [15:0] s;   // the sample being covered, set in write()

  covergroup cg_in;
    cp_sample: coverpoint s {
      bins min  = {-16'sd32768};   // -1.0: the -1 x -1 corner
      bins max  = {16'sd32767};    // ~+1.0
      bins zero = {16'sd0};
      bins neg  = {[-32767:-1]};   // every other negative value
      bins pos  = {[1:32766]};     // every other positive value
    }
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    cg_in = new();                 // embedded covergroup: must be built here
  endfunction

  // Called once per input sample the monitor sees
  function void write(fir_item t);
    s = t.sample;
    cg_in.sample();
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("COV", $sformatf("input sample coverage: %0.1f%%",
                               cg_in.get_inst_coverage()), UVM_LOW)
  endfunction
endclass
