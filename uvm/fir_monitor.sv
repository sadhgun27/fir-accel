// -----------------------------------------------------------------------------
// Class       : fir_monitor
// Description : Watches fir_core's pins (never drives them). Every accepted
//               input sample goes out on in_ap, every output sample on out_ap,
//               and every clock spent in reset on rst_ap.
// -----------------------------------------------------------------------------
class fir_monitor extends uvm_monitor;
  `uvm_component_utils(fir_monitor)

  virtual fir_if vif;
  uvm_analysis_port #(fir_item) in_ap;    // input samples  → scoreboard (predict) + coverage
  uvm_analysis_port #(fir_item) out_ap;   // output samples → scoreboard (compare) + coverage
  uvm_analysis_port #(bit)      rst_ap;   // reset is active → scoreboard + coverage start over

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    in_ap  = new("in_ap", this);
    out_ap = new("out_ap", this);
    rst_ap = new("rst_ap", this);
    if (!uvm_config_db #(virtual fir_if)::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "virtual interface not found")
  endfunction

  task run_phase(uvm_phase phase);
    fir_item t;
    int idle_clocks = -1;                 // -1 = no sample seen since reset
    forever begin
      @(vif.mon_cb);
      if (!vif.rst_n) begin
        rst_ap.write(1'b1);
        idle_clocks = -1;
        continue;
      end

      if (vif.mon_cb.in_valid) begin
        t = fir_item::type_id::create("t_in");
        t.sample = vif.mon_cb.in_data;
        t.gap    = idle_clocks;           // measured on the pins, not copied from the driver
        in_ap.write(t);
        idle_clocks = 0;
      end
      else if (idle_clocks >= 0) idle_clocks++;

      if (vif.mon_cb.out_valid) begin
        t = fir_item::type_id::create("t_out");
        t.sample = vif.mon_cb.out_data;
        out_ap.write(t);
      end
    end
  endtask
endclass
