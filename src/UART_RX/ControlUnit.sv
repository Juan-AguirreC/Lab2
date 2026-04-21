/*
MODULE: ControlUnit.sv
DESCRIPTION: Using instances of shift counters and a FSM this module
			 controls most of the modules inside an UART RX, taking data
			 from the input FlipFlop and sending control signals to the
			 the registers, Error detector and Interrupt modules.
PARAMETERS:  Cycles per baud can be configured according to the specified values:
			  * BAUD_N: Number of cycles for every baud.
AUTHOR: Kenneth Castillo
*/
module ControlUnit
#(
	parameter BAUD_N = 5
)(
	input 		 SD_FF,		// Serial data from FlipFlop
	input 		 clk,			// System clock
	input 		 rst,			// Asynchronous reset
	output logic enable,		// Register enable
	output logic shift,		// Register shift
	output logic complete,	// Signal to Interrupt Unit
	output logic loadError	// Signal to Error Detector module
);

typedef enum logic [2:0] {
	STOP,							// Data signal is set high after a Tx has been completed
	IDLE, 						// No actions until it recognizes a start bit, starts counter and goes to START
	START, 						// It waits for the first OverFlow pulse to move to the DATA state
	DATA,  						// Stays for 8 OverFlow pulses. Sends a pulse on the Shift output every overflow
	PARITY, 						// Waits for the 9th OverFlow pulse and pulses LoadError
	ENDFRAME 					// Output bit Enable is high, stops the counter
} state_t;

state_t state, next_state;

logic en_sample_cnt,  en_cycle_cnt,  en_bit_cnt;
logic clr_sample_cnt, clr_cycle_cnt, clr_bit_cnt;
wire  sample_flag_w,  next_bit_w,    bit_cnt_w;

// State register
always_ff @(posedge clk or negedge rst)
	if (!rst) state <= STOP;
	else      state <= next_state;

// Next state logic
always_comb begin
	next_state = state;

	case (state)
		STOP:		 if (SD_FF)							next_state = IDLE;		// Change after data signal goes idle
		IDLE:		 if (!SD_FF) 			 			next_state = START;		// Start bit detected
		START: 	 if (sample_flag_w)	 			next_state = DATA;		// Ideal sample time achieved
		DATA:		 if (next_bit_w && bit_cnt_w) next_state = PARITY;	   // Every data bit sampled
		PARITY:   if (next_bit_w)				 	next_state = ENDFRAME;  // Parity bit checked
		ENDFRAME:										next_state = STOP; 		// UART frame completed
	endcase
end

// Output logic
always_comb begin
	enable          = 0;
	shift           = 0;
	complete        = 0;
	loadError       = 0;

	en_sample_cnt   = 0;
	clr_sample_cnt  = 0;
	en_cycle_cnt    = 0;
	clr_cycle_cnt   = 0;
	en_bit_cnt      = 0;
	clr_bit_cnt     = 0;
			
	case (state)
		STOP: begin										// All counters are reset
			clr_sample_cnt = 1;
			clr_cycle_cnt  = 1;
			clr_bit_cnt    = 1;
		end
	
		IDLE: begin										// All counters stay reset
			clr_sample_cnt = 1;
			clr_cycle_cnt  = 1;
			clr_bit_cnt    = 1;
		end

		START: begin									// Start counting to find ideal sampling point
			en_sample_cnt = 1;
			clr_cycle_cnt = 1; 
			clr_bit_cnt   = 1;
		end

		DATA: begin
			en_cycle_cnt  						= 1;	// Start counting cycles in a baud
			if (next_bit_w) begin
				shift		 						= 1;	// Shift new bit (sampling)
				clr_cycle_cnt 					= 1;	// Reset for next bit
				if (!bit_cnt_w) en_bit_cnt = 1; 	// Pulse bit counter
			end
		end
		
		PARITY: begin									// Count for 1 parity bit and signal Error unit
			en_cycle_cnt		 = 1;
			if (next_bit_w) begin
				loadError	  	 = 1;
				clr_cycle_cnt 	 = 1;
				enable	= 1;
			end
		end
		
		ENDFRAME: begin								// Load PIPO reg and signal Interrupt unit
			complete = 1;
		end
	endcase
end

UART_RX_Counter #(.N((BAUD_N + 1) / 2 - 1))				// Count to 1 cycle before ideal middle sampling point
SAMPLE_CNT		
(
    .clk(clk),
    .rst(rst),
    .in(en_sample_cnt),
    .clr(clr_sample_cnt),
    .flag(sample_flag_w)
);

UART_RX_Counter #(.N(BAUD_N))
CYCLE_CNT
(
    .clk(clk),
    .rst(rst),
    .in(en_cycle_cnt),
    .clr(clr_cycle_cnt),
    .flag(next_bit_w)
);

UART_RX_Counter #(.N(8))
BIT_CNT
(
    .clk(clk),
    .rst(rst),
    .in(en_bit_cnt),
    .clr(clr_bit_cnt),
    .flag(bit_cnt_w)
);
endmodule