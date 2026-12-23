package fir_uvm_pkg;
import uvm_pkg::*;
`include "uvm_macros.svh"
import fir_model_pkg::*;
typedef logic signed [15:0] coeff_t[NTAPS];
`include "fir_item.sv"
`include "fir_rand_seq.sv"
`include "fir_driver.sv"
`include "fir_monitor.sv"
`include "fir_scoreboard.sv"
`include "fir_coverage.sv"
`include "fir_agent.sv"
`include "fir_env.sv"
`include "fir_test.sv"



endpackage