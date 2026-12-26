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
      req = fir_item::type_id::create("req");
      start_item(req);                  // wait until the driver wants an item
      if (!req.randomize())
        `uvm_fatal("RAND", "randomize failed")
      finish_item(req);                 // send it, wait until it is driven
    end
  endtask
endclass
