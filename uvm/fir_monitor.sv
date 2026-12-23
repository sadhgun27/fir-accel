// -----------------------------------------------------------------------------
// Class       : fir_monitor
// Description : Watches fir_core's pins (never drives them). Every accepted
//               input sample goes out on in_ap, every output sample on out_ap.
// -----------------------------------------------------------------------------
class fir_monitor extends uvm_monitor;
  `uvm_component_utils(fir_monitor)

  virtual fir_if vif;
  uvm_analysis_port #(fir_item) in_ap;    // input samples  → scoreboard (predict) + coverage
  uvm_analysis_port #(fir_item) out_ap;   // output samples → scoreboard (compare)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    in_ap  = new("in_ap", this);
    out_ap = new("out_ap", this);
    // TODO A: get "vif" from config_db (same line as in the driver)
    if (!uvm_config_db #( virtual fir_if )::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "virtual interface not found")  

  endfunction

  task run_phase(uvm_phase phase);
    fir_item t;
    forever begin
      @(vif.mon_cb);
      // input side: done for you, as the example
      if (vif.mon_cb.in_valid) begin
        t = fir_item::type_id::create("t_in");
        t.sample = vif.mon_cb.in_data;
        in_ap.write(t);
      end
      // TODO B: the output side, the same pattern using out_valid, out_data and out_ap
      if (vif.mon_cb.out_valid) begin
        t = fir_item::type_id::create("t_out");
        t.sample = vif.mon_cb.out_data;
        out_ap.write(t);
      end

    end
  endtask
endclass
