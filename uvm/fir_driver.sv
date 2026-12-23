// -----------------------------------------------------------------------------
// Class       : fir_driver
// Description : Takes fir_items from the sequencer and drives them onto
//               fir_core's input pins through the fir_if clocking block.
//               Each sample is held valid for one clock, then valid drops.
// -----------------------------------------------------------------------------
class fir_driver extends uvm_driver #(fir_item);
  `uvm_component_utils(fir_driver)

  virtual fir_if vif;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    // TODO A: get the virtual interface "vif" from config_db into vif;
    //         if it's not found, stop with `uvm_fatal("NOVIF", "virtual interface not found")
       if (!uvm_config_db #( virtual fir_if )::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "virtual interface not found")

  endfunction

  task run_phase(uvm_phase phase);
    vif.drv_cb.in_valid <= '0;          // idle until the first item
    vif.drv_cb.in_data  <= '0;
   wait(vif.rst_n == 1'b1); // wait for reset to be deasserted
    forever begin
      // TODO B (4 parts):
      //   1. get the next item from the sequencer into req
           seq_item_port.get_next_item(req);
      //   2. on the next clock (@(vif.drv_cb)): set in_valid to 1 and in_data to req.sample
           @(vif.drv_cb)
              vif.drv_cb.in_valid <= 1'b1;
              vif.drv_cb.in_data <= req.sample;
            
      //   3. on the clock after that: set in_valid back to 0
            @(vif.drv_cb)
              vif.drv_cb.in_valid <= 1'b0;
            
      //   4. tell the sequencer this item is done
            seq_item_port.item_done();

    end
  endtask
endclass
