class ecc_test extends uvm_test;
    `uvm_component_utils(ecc_test)
    ecc_env env;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = ecc_env::type_id::create("env", this);
    endfunction

    task run_phase(uvm_phase phase);
        single_flip_seq singles;
        double_flip_seq doubles;
        random_seq      mix;
        singles = single_flip_seq::type_id::create("singles");
        doubles = double_flip_seq::type_id::create("doubles");
        mix     = random_seq::type_id::create("mix");

        phase.raise_objection(this);
        singles.start(env.agent.sequencer);
        doubles.start(env.agent.sequencer);
        mix.start(env.agent.sequencer);
        phase.drop_objection(this);
    endtask

    // Children report first, so every error is already counted here.
    function void report_phase(uvm_phase phase);
        uvm_report_server server;
        int errors;
        server = uvm_report_server::get_server();
        errors = server.get_severity_count(UVM_ERROR) + server.get_severity_count(UVM_FATAL);
        if (errors == 0) `uvm_info("TEST", "TEST RESULT: PASS", UVM_NONE)
        else             `uvm_info("TEST", $sformatf("TEST RESULT: FAIL (%0d errors)", errors), UVM_NONE)
    endfunction
endclass
