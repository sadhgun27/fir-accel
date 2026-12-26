// -----------------------------------------------------------------------------
// Class       : fir_env
// Description : Builds the agent, scoreboard and coverage, and wires the
//               monitor's three pipes (inputs, outputs, reset) to both the
//               scoreboard and coverage.
// -----------------------------------------------------------------------------
class fir_env extends uvm_env;
  `uvm_component_utils(fir_env)

  fir_agent      agt;
  fir_scoreboard sb;
  fir_coverage   cov;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    agt = fir_agent::type_id::create("agt", this);
    sb  = fir_scoreboard::type_id::create("sb", this);
    cov = fir_coverage::type_id::create("cov", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    agt.mon.in_ap.connect(sb.in_i);
    agt.mon.in_ap.connect(cov.analysis_export);
    agt.mon.out_ap.connect(sb.out_o);
    agt.mon.out_ap.connect(cov.out_i);
    agt.mon.rst_ap.connect(sb.rst_i);
    agt.mon.rst_ap.connect(cov.rst_i);
  endfunction
endclass
