class fir_test extends uvm_test;
`uvm_component_utils(fir_test)
 fir_env env;
 function new(string name, uvm_component parent);
    super.new(name,parent);
 endfunction
 
 function void build_phase(uvm_phase phase);
 super.build_phase(phase);
   env=fir_env::type_id::create("env", this);
 endfunction
 task run_phase(uvm_phase phase);
    fir_rand_seq seq;
    seq = fir_rand_seq::type_id::create("seq");
    phase.raise_objection(this);
    seq.start(env.agt.sqr);
    #50
    phase.drop_objection(this);
endtask

endclass