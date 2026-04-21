/*
MODULE: Counter.sv
DESCRIPTION: One-Hot type iteration counter (shift register).
				 Shifts 1 bit to the left every cycle if enabled. 
				 Flag is set high as the bit count reaches the MSB, 
				 indicating it has reached N iterations.
AUTHOR: Kenneth Castillo
*/
module UART_RX_Counter #(
parameter N = 5 		// Number of iterations to count
)(
input  		 clk,
input  		 rst,		// Asynchronous reset active low
input  		 in,  	// Enables shifting
input  		 clr, 	// Synchronous reset active high
output logic flag 	// High when One-Hot bit reaches MSB
);

// N bits One-Hot shift register
logic [N-1:0] shift_reg;

always_ff @(posedge clk or negedge rst) begin
	if (!rst) begin
		// Asynchronous reset sets bit as 1 at LSB to start count
		shift_reg <= {{N-1{1'b0}}, 1'b1};
	end
	else if (clr) begin
		// Synchronous reset to prepare the counter
		shift_reg <= {{N-1{1'b0}}, 1'b1};
	end
	else if (in) begin
		// 1 position left shift when enabled
		shift_reg <= {shift_reg[N-2:0], 1'b0};
	end
end

// Flag active when bit reaches MSB
assign flag = shift_reg[N-1];

endmodule