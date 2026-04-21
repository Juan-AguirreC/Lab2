/*
PACKAGE: MDRS_pkg.sv
DESCRIPTION: Centralized type definitions for MDRS modules.
             Provides enumerated state types for control flow (CTRL FSM)
             and algorithm execution (ALG FSM), ensuring consistency
             across the design.
AUTHOR: Miguel Aguirre
*/
package MDRS_pkg;

    // FSM for control logic (e.g., datapath control)
    typedef enum logic [1:0] {
        CTRL_IDLE,
        LOAD_X,
        LOAD_Y,
        BUSY
    } ctrl_state_t;

    // FSM for algorithm (e.g., Booth / operation core)
    typedef enum logic [1:0] {
        ALG_IDLE, // Waits for 'start'
        CALC      // Executes iterations
    } alg_state_t;

endpackage