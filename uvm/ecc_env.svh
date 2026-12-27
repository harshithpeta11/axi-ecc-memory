class ecc_agent extends uvm_agent;
    `uvm_component_utils(ecc_agent)
    uvm_sequencer #(ecc_item) sequencer;
    ecc_driver  driver;
    ecc_monitor monitor;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        sequencer = uvm_sequencer#(ecc_item)::type_id::create("sequencer", this);
        driver    = ecc_driver::type_id::create("driver", this);
        monitor   = ecc_monitor::type_id::create("monitor", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        driver.seq_item_port.connect(sequencer.seq_item_export);
    endfunction
endclass

// monitor -> scoreboard -> coverage
class ecc_env extends uvm_env;
    `uvm_component_utils(ecc_env)
    ecc_agent      agent;
    ecc_scoreboard scoreboard;
    ecc_coverage   coverage;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agent      = ecc_agent::type_id::create("agent", this);
        scoreboard = ecc_scoreboard::type_id::create("scoreboard", this);
        coverage   = ecc_coverage::type_id::create("coverage", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        agent.monitor.ap.connect(scoreboard.imp);
        scoreboard.checked_ap.connect(coverage.analysis_export);
    endfunction
endclass
