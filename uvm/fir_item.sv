// -----------------------------------------------------------------------------
// Class       : fir_item
// Description : One input or output sample of fir_core, as a UVM sequence item.
//               Inputs are randomized with corner values (-32768, 32767, 0)
//               forced to about 10% each. gap = idle clocks before the sample.
// -----------------------------------------------------------------------------
class fir_item extends uvm_sequence_item;
  `uvm_object_utils(fir_item)

  // 1: the random 16-bit signed sample
  rand logic signed [15:0] sample;

  //  2: the corner-biased constraint
  constraint corner_bias {
    sample dist{
        -32768 := 10,
         32767 := 10,
         0 := 10,
         [-32767:-1]:/35,
         [1:32766] :/35
      };
  } 

  // Idle clocks before this sample: mostly none, so samples are back-to-back
  rand int gap;

  constraint gap_mix {
    gap dist {
      0     := 70,
      [1:4] :/ 25,
      [5:8] :/ 5
    };
  }

  function new(string name = "fir_item");
    super.new(name);
  endfunction

  function string convert2string();
    return $sformatf("sample=%0d gap=%0d", sample, gap);
  endfunction
endclass
