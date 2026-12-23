// -----------------------------------------------------------------------------
// Class       : fir_rand_seq
// Description : Sends N randomized fir_items (corner-biased) to the driver.
// -----------------------------------------------------------------------------
class fir_rand_seq extends uvm_sequence #(fir_item);
  `uvm_object_utils(fir_rand_seq)

  int unsigned n = 300;                 // number of samples to send

  function new(string name = "fir_rand_seq");
    super.new(name);
  endfunction

  task body();
    fir_item req;
    repeat (n) begin
      // TODO: send one randomized item (4 lines):
      req = fir_item::type_id::create("req"); // 1. create req with the factory
      //   1. create req with the factory
      //   2. tell the sequencer you have an item ready
      start_item(req);
      //   3. randomize req (stop with `uvm_fatal("RAND", "randomize failed") if it fails)
      if(! req.randomize()) begin
        `uvm_fatal("RAND", "randomize failed")
      end
      //   4. send it and wait for the driver to finish
      finish_item(req);

    end
  endtask
endclass
