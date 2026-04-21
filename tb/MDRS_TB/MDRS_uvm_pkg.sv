/*
MODULE: MDRS_uvm_pkg
DESCRIPTION:
    UVM verification package for the MDRS block.
    Defines all UVM components: transaction, sequences, driver,
    monitor, reference model, scoreboard, agent, environment and test.
    Uses $urandom_range() instead of randomize() to avoid the
    Questa Starter Edition advanced verification license requirement.
AUTHOR: Miguel Aguirre and Kenneth Castillo
*/

package MDRS_uvm_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"

    parameter DW = 10;

    // =========================================
    // Operation encoding (matches spec table)
    //   00 -> X * Y
    //   01 -> X / Y
    //   10 -> sqrt(X)
    //   11 -> X ^ 2
    // =========================================
    typedef enum logic [1:0] {
        OP_MULT   = 2'b00,
        OP_DIV    = 2'b01,
        OP_SQRT   = 2'b10,
        OP_SQUARE = 2'b11
    } operation_t;

    // =========================================
    // CLASS: MDRS_transaction
    // DESCRIPTION:
    //   Represents a single MDRS operation.
    //   Carries stimulus (op, a, b) AND observed
    //   outputs (result, remainder, error_flag).
    //   Fields are NOT rand – values are assigned
    //   manually via $urandom_range() in each sequence.
    // =========================================
    class MDRS_transaction extends uvm_sequence_item;

        // --- Stimulus fields ---
        operation_t           op;
        logic signed [DW-1:0] a;   // X operand
        logic signed [DW-1:0] b;   // Y operand (ignored for sqrt/square)

        // --- Observed DUT outputs ---
        logic signed [DW-1:0] result;
        logic signed [DW-1:0] remainder;
        logic                 error_flag;

        `uvm_object_utils_begin(MDRS_transaction)
            `uvm_field_enum(operation_t, op,         UVM_ALL_ON)
            `uvm_field_int(a,                        UVM_ALL_ON)
            `uvm_field_int(b,                        UVM_ALL_ON)
            `uvm_field_int(result,                   UVM_ALL_ON)
            `uvm_field_int(remainder,                UVM_ALL_ON)
            `uvm_field_int(error_flag,               UVM_ALL_ON)
        `uvm_object_utils_end

        function new(string name = "MDRS_transaction");
            super.new(name);
        endfunction

    endclass : MDRS_transaction

    // =========================================
    // FUNCTION: randomize_tr
    // DESCRIPTION:
    //   Fills a transaction with pseudo-random values
    //   using $urandom_range() (no license required).
    //   Applies weighted corner-case injection:
    //     - div-by-zero    ~5 %
    //     - negative sqrt  ~5 %
    //     - overflow-prone ~5 %
    // =========================================
    function automatic void randomize_tr(MDRS_transaction tr);
        int unsigned pick;
        int signed   max_val;
        int signed   min_val;

        max_val = (2**(DW-1)) - 1;
        min_val = -(2**(DW-1));

        // Random operation
        tr.op = operation_t'($urandom_range(3, 0));

        // Random a in full signed DW range
        tr.a = $urandom_range(max_val, 0) - $urandom_range(0, max_val);

        // Random b in full signed DW range
        tr.b = $urandom_range(max_val, 0) - $urandom_range(0, max_val);

        // Corner-case injection (5 % each via 1-in-20 roll)
        pick = $urandom_range(19, 0);

        case (tr.op)
            OP_DIV: begin
                if (pick == 0)           tr.b = 0;               // div by zero
            end
            OP_SQRT: begin
                if (pick == 0)           tr.a = -($urandom_range(max_val, 1)); // neg sqrt
            end
            OP_MULT, OP_SQUARE: begin
                if (pick == 0) begin                               // overflow-prone
                    tr.a = max_val - $urandom_range(3, 0);
                    tr.b = max_val - $urandom_range(3, 0);
                end
            end
            default: ;
        endcase
    endfunction

    // =========================================
    // CLASS: MDRS_sequence  (random – 1000 txns)
    // =========================================
    class MDRS_sequence extends uvm_sequence #(MDRS_transaction);

        `uvm_object_utils(MDRS_sequence)

        int unsigned num_transactions = 40000;

        function new(string name = "MDRS_sequence");
            super.new(name);
        endfunction

        task body();
            MDRS_transaction tr;
            repeat (num_transactions) begin
                tr = MDRS_transaction::type_id::create("tr");
                start_item(tr);
                randomize_tr(tr);
                finish_item(tr);
            end
        endtask

    endclass : MDRS_sequence

    // =========================================
    // CLASS: MDRS_div_zero_sequence
    //   Directed sequence: division by zero only
    // =========================================
    class MDRS_div_zero_sequence extends uvm_sequence #(MDRS_transaction);

        `uvm_object_utils(MDRS_div_zero_sequence)

        function new(string name = "MDRS_div_zero_sequence");
            super.new(name);
        endfunction

        task body();
            MDRS_transaction tr;
            int signed max_val;
            max_val = (2**(DW-1)) - 1;
            repeat (20) begin
                tr      = MDRS_transaction::type_id::create("tr");
                start_item(tr);
                tr.op   = OP_DIV;
                tr.a    = $urandom_range(max_val, 0) - $urandom_range(0, max_val);
                tr.b    = 0;          // force div-by-zero
                finish_item(tr);
            end
        endtask

    endclass : MDRS_div_zero_sequence

    // =========================================
    // CLASS: MDRS_neg_sqrt_sequence
    //   Directed sequence: sqrt of negative numbers
    // =========================================
    class MDRS_neg_sqrt_sequence extends uvm_sequence #(MDRS_transaction);

        `uvm_object_utils(MDRS_neg_sqrt_sequence)

        function new(string name = "MDRS_neg_sqrt_sequence");
            super.new(name);
        endfunction

        task body();
            MDRS_transaction tr;
            int signed max_val;
            max_val = (2**(DW-1)) - 1;
            repeat (20) begin
                tr      = MDRS_transaction::type_id::create("tr");
                start_item(tr);
                tr.op   = OP_SQRT;
                tr.a    = -($urandom_range(max_val, 1));  // force negative X
                finish_item(tr);
            end
        endtask

    endclass : MDRS_neg_sqrt_sequence

    // =========================================
    // CLASS: MDRS_reference_model
    // DESCRIPTION:
    //   Computes expected result, remainder and
    //   error for any MDRS transaction.
    //   Error conditions (spec):
    //     - Result not representable in DW signed bits
    //     - Division by zero
    //     - Square root of negative value
    //   On error: result = -1, remainder = -1, error = 1
    // =========================================
    class MDRS_reference_model;

        static function void predict(
            input  MDRS_transaction      tr,
            output logic signed [DW-1:0] exp_result,
            output logic signed [DW-1:0] exp_remainder,
            output logic                 exp_error
        );
            longint signed max_val =  (2**(DW-1)) - 1;
            longint signed min_val = -(2**(DW-1));
            longint signed full_result;
            longint signed full_remainder;

            exp_error     = 0;
            exp_result    = '0;
            exp_remainder = '0;

            case (tr.op)
                // ------- MULTIPLY -------
                OP_MULT: begin
                    full_result = longint'(signed'(tr.a)) * longint'(signed'(tr.b));
                    if (full_result > max_val || full_result < min_val) begin
                        exp_error = 1; exp_result = -1; exp_remainder = -1;
                    end else begin
                        exp_result = full_result[DW-1:0]; exp_remainder = '0;
                    end
                end

                // ------- DIVIDE -------
                OP_DIV: begin
                    if (tr.b == 0) begin
                        exp_error = 1; exp_result = -1; exp_remainder = -1;
                    end else begin
                        full_result    = longint'(signed'(tr.a)) / longint'(signed'(tr.b));
                        full_remainder = longint'(signed'(tr.a)) % longint'(signed'(tr.b));
                        if (full_result > max_val || full_result < min_val) begin
                            exp_error = 1; exp_result = -1; exp_remainder = -1;
                        end else begin
                            exp_result    = full_result[DW-1:0];
                            exp_remainder = full_remainder[DW-1:0];
                        end
                    end
                end

                // ------- SQUARE ROOT -------
                OP_SQRT: begin
                    if (signed'(tr.a) < 0) begin
                        exp_error = 1; exp_result = -1; exp_remainder = -1;
                    end else begin
                        begin : sqrt_block
                            longint unsigned val = longint'(unsigned'(tr.a));
                            longint unsigned q   = 0;
                            longint unsigned r   = 0;
                            for (int i = DW-2; i >= 0; i -= 2) begin
                                r = (r << 2) | ((val >> i) & 3);
                                if (r >= ((q << 2) | 1)) begin
                                    r = r - ((q << 2) | 1);
                                    q = (q << 1) | 1;
                                end else begin
                                    q = q << 1;
                                end
                            end
                            exp_result    = q[DW-1:0];
                            exp_remainder = r[DW-1:0];
                        end
                    end
                end

                // ------- SQUARE (X^2) -------
                OP_SQUARE: begin
                    full_result = longint'(signed'(tr.a)) * longint'(signed'(tr.a));
                    if (full_result > max_val || full_result < min_val) begin
                        exp_error = 1; exp_result = -1; exp_remainder = -1;
                    end else begin
                        exp_result = full_result[DW-1:0]; exp_remainder = '0;
                    end
                end

                default: begin
                    exp_error = 1; exp_result = -1; exp_remainder = -1;
                end
            endcase
        endfunction

    endclass : MDRS_reference_model

    // =========================================
    // CLASS: MDRS_uvm_driver
    // DESCRIPTION:
    //   Converts UVM transactions into pin-level
    //   stimulus following the MDRS handshake:
    //
    //   TWO-OPERAND (MULT / DIV):
    //     1. Pulse start, present operation.
    //     2. Wait loadX=1, present X, pulse load.
    //     3. Wait loadY=1, present Y, pulse load.
    //     4. Wait ready=1.
    //
    //   ONE-OPERAND (SQRT / SQUARE):
    //     1. Pulse start, present operation.
    //     2. Wait loadX=1, present X, pulse load.
    //     3. Wait ready=1.
    // =========================================
    class MDRS_uvm_driver extends uvm_driver #(MDRS_transaction);

        virtual MDRS_if #(DW) vif;

        `uvm_component_utils(MDRS_uvm_driver)

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db #(virtual MDRS_if #(DW))::get(this, "", "vif", vif))
                `uvm_fatal("NOVIF", "Virtual interface not found in config_db")
        endfunction

        task run_phase(uvm_phase phase);
            MDRS_transaction tr;

            // Initialise driven signals and apply reset (active-low)
            // rst=0 -> reset active, rst=1 -> normal operation
            vif.rst       <= 0;   // assert reset
            vif.start     <= 0;
            vif.load      <= 0;
            vif.operation <= '0;
            vif.data      <= '0;
            @(posedge vif.clk);
            @(posedge vif.clk);
            vif.rst <= 1;         // release reset -> system operational
            @(posedge vif.clk);

            forever begin
                seq_item_port.get_next_item(tr);
                drive_transaction(tr);
                seq_item_port.item_done();
            end
        endtask

        task drive_transaction(MDRS_transaction tr);
            // Step 1 – pulse start, present operation
            @(posedge vif.clk);
            vif.operation <= tr.op;
            vif.start     <= 1;
            @(posedge vif.clk);
            vif.start <= 0;

            // Step 2 – wait loadX, present X, pulse load
            @(posedge vif.clk iff vif.loadX === 1);
            vif.data <= tr.a;
            vif.load <= 1;
            @(posedge vif.clk);
            vif.load <= 0;

            if (tr.op == OP_SQRT || tr.op == OP_SQUARE) begin
                // Step 3 (1-op) – wait ready
                @(posedge vif.clk iff vif.ready === 1);
            end else begin
                // Step 3 (2-op) – wait loadY, present Y, pulse load
                @(posedge vif.clk iff vif.loadY === 1);
                vif.data <= tr.b;
                vif.load <= 1;
                @(posedge vif.clk);
                vif.load <= 0;
                // Step 4 – wait ready
                @(posedge vif.clk iff vif.ready === 1);
            end

            vif.data      <= '0;
            vif.operation <= '0;
        endtask

    endclass : MDRS_uvm_driver

    // =========================================
    // CLASS: MDRS_monitor
    // DESCRIPTION:
    //   Observes the interface and reconstructs a
    //   complete transaction each time ready rises.
    //   Captures op, a, b, result, remainder, error.
    // =========================================
    class MDRS_monitor extends uvm_monitor;

        virtual MDRS_if #(DW) vif;
        uvm_analysis_port #(MDRS_transaction) ap;

        `uvm_component_utils(MDRS_monitor)

        function new(string name, uvm_component parent);
            super.new(name, parent);
            ap = new("ap", this);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db #(virtual MDRS_if #(DW))::get(this, "", "vif", vif))
                `uvm_fatal("NOVIF", "Virtual interface not found in config_db")
        endfunction

        task run_phase(uvm_phase phase);
            MDRS_transaction tr;
            forever begin
                // Wait for start pulse
                @(posedge vif.clk iff vif.start === 1);
                tr    = MDRS_transaction::type_id::create("mon_tr");
                tr.op = operation_t'(vif.operation);
                tr.a  = '0;
                tr.b  = '0;

                // Capture X when loadX & load are both high
                @(posedge vif.clk iff vif.loadX === 1 && vif.load === 1);
                tr.a = vif.data;

                // For 2-operand ops capture Y as well
                if (tr.op == OP_MULT || tr.op == OP_DIV) begin
                    @(posedge vif.clk iff vif.loadY === 1 && vif.load === 1);
                    tr.b = vif.data;
                end

                // Capture outputs when ready rises
                @(posedge vif.clk iff vif.ready === 1);
                tr.result     = vif.result;
                tr.remainder  = vif.remainder;
                tr.error_flag = vif.error;

                ap.write(tr);
            end
        endtask

    endclass : MDRS_monitor

    // =========================================
    // CLASS: MDRS_scoreboard
    // DESCRIPTION:
    //   Receives completed transactions from the
    //   monitor, runs the reference model and
    //   compares expected vs observed outputs.
    // =========================================
    class MDRS_scoreboard extends uvm_scoreboard;

        uvm_analysis_imp #(MDRS_transaction, MDRS_scoreboard) imp;

        int unsigned total_checked = 0;
        int unsigned total_pass    = 0;
        int unsigned total_fail    = 0;
        int unsigned error_cases   = 0;

        `uvm_component_utils(MDRS_scoreboard)

        function new(string name, uvm_component parent);
            super.new(name, parent);
            imp = new("imp", this);
        endfunction

        function void write(MDRS_transaction tr);
            logic signed [DW-1:0] exp_result;
            logic signed [DW-1:0] exp_remainder;
            logic                 exp_error;

            MDRS_reference_model::predict(tr, exp_result, exp_remainder, exp_error);
            total_checked++;

            if (tr.result    === exp_result    &&
                tr.remainder === exp_remainder &&
                tr.error_flag === exp_error) begin
                total_pass++;
                if (exp_error) error_cases++;
                `uvm_info("SCOREBOARD",
                    $sformatf("[PASS] op=%s a=%0d b=%0d | result=%0d remainder=%0d error=%0b",
                        tr.op.name(), tr.a, tr.b,
                        tr.result, tr.remainder, tr.error_flag),
                    UVM_HIGH)
            end else begin
                total_fail++;
                `uvm_error("SCOREBOARD",
                    $sformatf("[FAIL] op=%s a=%0d b=%0d\n  Expected: result=%0d remainder=%0d error=%0b\n  Got:      result=%0d remainder=%0d error=%0b",
                        tr.op.name(), tr.a, tr.b,
                        exp_result, exp_remainder, exp_error,
                        tr.result,  tr.remainder,  tr.error_flag))
            end
        endfunction

        function void report_phase(uvm_phase phase);
            `uvm_info("SCOREBOARD",
                $sformatf("\n=== MDRS SCOREBOARD SUMMARY ===\n  Total Checked : %0d\n  PASS          : %0d\n  FAIL          : %0d\n  Error cases   : %0d\n================================",
                    total_checked, total_pass, total_fail, error_cases),
                UVM_LOW)
            if (total_fail > 0)
                `uvm_error("SCOREBOARD", "TEST FAILED – DUT produced incorrect outputs")
            else
                `uvm_info("SCOREBOARD", "TEST PASSED – All outputs match reference model", UVM_LOW)
        endfunction

    endclass : MDRS_scoreboard

    // =========================================
    // CLASS: MDRS_agent
    // =========================================
    class MDRS_agent extends uvm_agent;

        MDRS_uvm_driver                   driver;
        uvm_sequencer #(MDRS_transaction) sequencer;
        MDRS_monitor                      monitor;

        `uvm_component_utils(MDRS_agent)

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            driver    = MDRS_uvm_driver::type_id::create("driver",    this);
            sequencer = uvm_sequencer #(MDRS_transaction)::type_id::create("sequencer", this);
            monitor   = MDRS_monitor::type_id::create("monitor",      this);
        endfunction

        function void connect_phase(uvm_phase phase);
            driver.seq_item_port.connect(sequencer.seq_item_export);
        endfunction

    endclass : MDRS_agent

    // =========================================
    // CLASS: MDRS_env
    // =========================================
    class MDRS_env extends uvm_env;

        MDRS_agent      agent;
        MDRS_scoreboard sb;

        `uvm_component_utils(MDRS_env)

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            agent = MDRS_agent::type_id::create("agent", this);
            sb    = MDRS_scoreboard::type_id::create("sb",    this);
        endfunction

        function void connect_phase(uvm_phase phase);
            agent.monitor.ap.connect(sb.imp);
        endfunction

    endclass : MDRS_env

    // =========================================
    // CLASS: MDRS_test
    // DESCRIPTION:
    //   Runs all scenario sequences in order:
    //     1. Random mixed operations (1000 txns)
    //     2. Division by zero directed (20 txns)
    //     3. Negative sqrt directed (20 txns)
    // =========================================
    class MDRS_test extends uvm_test;

        MDRS_env env;

        `uvm_component_utils(MDRS_test)

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            env = MDRS_env::type_id::create("env", this);
        endfunction

        task run_phase(uvm_phase phase);
            MDRS_sequence          rand_seq;
            MDRS_div_zero_sequence div_seq;
            MDRS_neg_sqrt_sequence sqrt_seq;

            phase.raise_objection(this);

            rand_seq = MDRS_sequence::type_id::create("rand_seq");
            rand_seq.start(env.agent.sequencer);

            div_seq = MDRS_div_zero_sequence::type_id::create("div_seq");
            div_seq.start(env.agent.sequencer);

            sqrt_seq = MDRS_neg_sqrt_sequence::type_id::create("sqrt_seq");
            sqrt_seq.start(env.agent.sequencer);

            phase.drop_objection(this);
        endtask

    endclass : MDRS_test

endpackage : MDRS_uvm_pkg