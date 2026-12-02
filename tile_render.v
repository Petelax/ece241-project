// gives color of the tiles

module tile_render (Clock, Resetn, pixel_x, pixel_y, pixel_color, pixel_write, done, tile_map_address, tile_map_id);

	// FSM parameters
	parameter A = 2'b00, B = 2'b01, C = 2'b10, WAIT = 2'b11;
	
	input wire Clock, Resetn;

    output reg [8:0] pixel_x, pixel_y;
    output wire [8:0] pixel_color;
    output wire pixel_write;
    output reg done;
	 
	 // TILE MAP
	output wire [8:0] tile_map_address;
	input wire [3:0] tile_map_id;
	
	wire [4:0] tile_column, tile_row;
    wire [8:0] map_address;
    wire [3:0] tile_id;
	wire transparent_pixel;
	assign transparent_pixel = (pixel_color == 9'b111000111); 

	// find tile column and row by dividing by 16
    assign tile_column = pixel_x[8:4];
    assign tile_row = pixel_y[8:4];

    assign map_address = tile_row * 9'd20 + tile_column;
	 
	assign tile_map_address = map_address;
	assign tile_id = tile_map_id;
	
	// read ID from tile map
	/*
	tile_map t0 (
        .Clock(Clock),
        .render_address(map_address),
        .render_tile_id(tile_id)
    );
	 */
	
	// find pixel inside tile map 
	wire [11:0] tileset_address;

    assign tileset_address = {
        tile_id,
        pixel_y[3:0],
        pixel_x[3:0]
    };
	
	// read image tile mif 
	tileset_mem m0 (
        .address(tileset_address),
        .clock(Clock),
        .q(pixel_color)
    );
	
	// FSM
	reg [1:0] y_Q, Y_D;
	
	assign pixel_write = Resetn && ~done && (y_Q == C) && (tile_id != 4'd0) && !transparent_pixel;
	
	always @(*) begin
		case(y_Q)
			A: Y_D = B; // map reads tile id 
			B: Y_D = WAIT; // tileset reads the pixel color 
			WAIT: Y_D = C; // clock wait
			C: Y_D = A; // writes the pixel and moves to next pixel
			default: Y_D = A;
		endcase
	end
	
	always @(posedge Clock) begin
		if (!Resetn)
			y_Q <= A;
		else if (!done) begin
			y_Q <= Y_D;
		end
	end
		
	// screen pixel counter to draw pixels
	always @(posedge Clock) begin
		if (!Resetn) begin
			pixel_x <= 9'd0;
			pixel_y <= 9'd0;
			done <= 1'b0;
		end
		else if (!done && y_Q == C) begin // drawing pixels
			if (pixel_x == 9'd319) begin
				if (pixel_y == 9'd239) begin
					done <= 1'b1;
				end
				else begin
					pixel_x <= 9'd0;
					pixel_y <= pixel_y + 9'd1;
				end
			end
			else begin
				pixel_x <= pixel_x + 9'd1;
			end

		end
	end
endmodule