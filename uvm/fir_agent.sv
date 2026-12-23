// -----------------------------------------------------------------------------
// Class       : fir_agent
// Description : Groups everything that talks to fir_core's pins: the
//               sequencer and driver (stimulus) and the monitor (watching).
//               A passive agent builds only the monitor.
// -----------------------------------------------------------------------------
class fir_agent extends uvm_agent;
  `uvm_component_utils(fir_agent)

  uvm_sequencer #(fir_item) sqr;
  fir_driver                drv;
  fir_monitor               mon;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    mon = fir_monitor::type_id::create("mon", this);
    if (get_is_active() == UVM_ACTIVE) begin
      sqr = uvm_sequencer #(fir_item)::type_id::create("sqr", this);
      drv = fir_driver::type_id::create("drv", this);
    end
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (get_is_active() == UVM_ACTIVE)
      drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction
endclass
