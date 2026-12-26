// -----------------------------------------------------------------------------
// Class       : fir_driver
// Description : Takes fir_items from the sequencer and drives them onto
//               fir_core's input pins through the fir_if clocking block.
//               With gap = 0 the samples are back-to-back: valid stays high.
// -----------------------------------------------------------------------------
class fir_driver extends uvm_driver #(fir_item);
  `uvm_component_utils(fir_driver)

  virtual fir_if vif;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(virtual fir_if)::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "virtual interface not found")
  endfunction

  // One clock with no sample. The data is random junk, which fir_core must ignore.
  task idle();
    @(vif.drv_cb);
    vif.drv_cb.in_valid <= 1'b0;
    vif.drv_cb.in_data  <= 16'($urandom);
  endtask

  task run_phase(uvm_phase phase);
    forever begin
      seq_item_port.try_next_item(req);    // null if no sample is ready
      if (req == null) begin
        idle();
        continue;
      end

      repeat (req.gap) idle();
      while (!vif.rst_n) idle();           // hold the sample until reset is over

      @(vif.drv_cb);
      vif.drv_cb.in_valid <= 1'b1;
      vif.drv_cb.in_data  <= req.sample;
      seq_item_port.item_done();
    end
  endtask
endclass
