// -----------------------------------------------------------------------------
// Class       : fir_coverage
// Description : Records which situations the test really reached: input values,
//               spacing between samples, the -1 x -1 product, output saturation
//               and a reset while samples are still inside the filter.
// -----------------------------------------------------------------------------
class fir_coverage extends uvm_subscriber #(fir_item);
  `uvm_component_utils(fir_coverage)

  uvm_analysis_imp_out #(fir_item, fir_coverage) out_i;
  uvm_analysis_imp_rst #(bit, fir_coverage)      rst_i;

  virtual fir_if vif;
  logic signed [15:0] hist [NTAPS];
  int in_flight = 0;       // samples accepted whose output has not come out yet

  logic signed [15:0] s;   // values being covered, set just before sample()
  int                 gap;
  bit                 minmin;
  logic signed [15:0] y;
  bit                 busy;

  covergroup cg_in;
    cp_sample: coverpoint s {
      bins min  = {-16'sd32768};   // -1.0: the -1 x -1 corner
      bins max  = {16'sd32767};    // ~+1.0
      bins zero = {16'sd0};
      bins neg  = {[-32767:-1]};   // every other negative value
      bins pos  = {[1:32766]};     // every other positive value
    }
  endgroup

  covergroup cg_gap;               // idle clocks since the previous sample
    cp_gap: coverpoint gap {
      bins back_to_back = {0};
      bins one          = {1};
      bins few          = {[2:4]};
      bins many         = {[5:1000]};
    }
  endgroup

  covergroup cg_minmin;            // some tap multiplied -32768 by -32768
    cp_minmin: coverpoint minmin { bins hit = {1}; }
  endgroup

  covergroup cg_out;
    cp_y: coverpoint y {
      bins sat_lo = {-16'sd32768};
      bins sat_hi = {16'sd32767};
      bins other  = {[-32767:32766]};
    }
  endgroup

  covergroup cg_reset;             // reset arrived with samples still inside
    cp_busy: coverpoint busy { bins hit = {1}; }
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    cg_in     = new();             // embedded covergroups: must be built here
    cg_gap    = new();
    cg_minmin = new();
    cg_out    = new();
    cg_reset  = new();
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    out_i = new("out_i", this);
    rst_i = new("rst_i", this);
    if (!uvm_config_db #(virtual fir_if)::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "virtual interface not found")
  endfunction

  // One input sample
  function void write(fir_item t);
    s = t.sample;
    cg_in.sample();

    gap = t.gap;
    if (gap >= 0) cg_gap.sample(); // -1 = first sample after reset, no spacing

    for (int k = NTAPS-1; k > 0; k--) hist[k] = hist[k-1];
    hist[0] = t.sample;
    minmin = 0;
    for (int k = 0; k < NTAPS; k++)
      if (hist[k] == -16'sd32768 && vif.coeff[k] == -16'sd32768) minmin = 1;
    cg_minmin.sample();

    in_flight++;
  endfunction

  // One output sample
  function void write_out(fir_item t);
    y = t.sample;
    cg_out.sample();
    in_flight--;
  endfunction

  // One clock in reset
  function void write_rst(bit t);
    busy = (in_flight > 0);
    cg_reset.sample();
    in_flight = 0;
    for (int k = 0; k < NTAPS; k++) hist[k] = '0;
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("COV", $sformatf(
      "input %0.0f%%, spacing %0.0f%%, -1x-1 %0.0f%%, output %0.0f%%, reset while busy %0.0f%%",
      cg_in.get_inst_coverage(), cg_gap.get_inst_coverage(), cg_minmin.get_inst_coverage(),
      cg_out.get_inst_coverage(), cg_reset.get_inst_coverage()), UVM_LOW)
  endfunction
endclass
