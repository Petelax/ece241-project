`default_nettype none

// 320 x 240 display, 9-bit RGB colour.
// KEY[0]: reset. KEY[1]: draw sprite at its starting position.
// no keyboard yet
module vga_display (CLOCK_50, KEY, VGA_R, VGA_G, VGA_B, VGA_HS, VGA_VS, VGA_BLANK_N, VGA_SYNC_N, VGA_CLK, tile_map_address, tile_map_id, player_x, player_y, vblank, moving, in_air, dashing, start_game);
					
	input wire CLOCK_50;
	input wire [3:0] KEY;
	
	wire Resetn, start_pressed;
	output wire start_game;
	
	// VGA
	output wire [7:0] VGA_R, VGA_G, VGA_B;
	output wire VGA_HS, VGA_VS, VGA_BLANK_N, VGA_SYNC_N, VGA_CLK;
	
	// TILE MAP
	output wire [8:0] tile_map_address;
	input wire [3:0] tile_map_id;

    // PLAYER
    input wire [8:0] player_x, player_y;
	input wire moving, in_air, dashing;

    output wire vblank;
	
	// object
	wire [8:0] O1_x, O1_y;
	wire [8:0] O1_color;
	wire O1_write, O1_done, O1_restore, O1_drawing;
	
	// tiles
	wire [8:0] map_x, map_y;
	wire [8:0] map_color;
	wire map_write, map_done;
	
	// controls
	assign Resetn = KEY[0];
	sync start_button (~KEY[1], Resetn, CLOCK_50, start_pressed);
	
	// TITLE SCREEN
	reg game_started = 1'b0;
	wire scan_write;
	wire [8:0] scan_tile_address;
	wire [16:0] screen_address, sprite_bg_address;
	wire [8:0] bg_color, title_color, screen_color, terrain_color;
	

	always @(posedge CLOCK_50) begin
		if (!Resetn)
			game_started <= 1'b0;
		else if (start_pressed)
			game_started <= 1'b1;
	end

	// Keep game logic running while a pickup triggers one level redraw.
    reg level_ready = 0;
    always @(posedge CLOCK_50) begin
        if (!Resetn) level_ready <= 0;
        else if (game_started && map_done) level_ready <= 1;
    end
    assign start_game = Resetn && game_started && level_ready;
    wire draw_object = start_game && map_done;

    // Follow the object's registered coordinates through the tile map ROM
    // (two clocks) and the tileset ROM (one more clock).
    wire [8:0] object_cell = O1_y[8:4] * 9'd20 + O1_x[8:4];
    reg [8:0] cell_1, cell_2;
    reg [7:0] local_1, local_2;
    reg [8:0] x_1, x_2, x_3, y_1, y_2, y_3;
    reg [8:0] color_1, color_2, color_3, bg_1, bg_2, bg_3;
    reg [2:0] writes, restores;
    reg [1:0] drawing;
    reg tile_visible;
    localparam MUSHROOM = 4'hE;
    reg [299:0] collected;
    wire pickup = draw_object && drawing[1] &&
                  tile_map_id == MUSHROOM && !collected[cell_2];
    always @(posedge CLOCK_50) begin
        if (!Resetn) collected <= 0;
        else if (pickup) collected[cell_2] <= 1'b1;

        cell_1 <= object_cell;
        cell_2 <= cell_1;
        local_1 <= {O1_y[3:0], O1_x[3:0]};
        local_2 <= local_1;
        x_1 <= O1_x; x_2 <= x_1; x_3 <= x_2;
        y_1 <= O1_y; y_2 <= y_1; y_3 <= y_2;
        color_1 <= O1_color; color_2 <= color_1; color_3 <= color_2;
        bg_1 <= bg_color; bg_2 <= bg_1; bg_3 <= bg_2;
        tile_visible <= tile_map_id != 0 &&
                        (tile_map_id != MUSHROOM || !collected[cell_2]);

        if (!draw_object || pickup) begin
            writes <= 0;
            restores <= 0;
            drawing <= 0;
        end else begin
            writes <= {writes[1:0], O1_write};
            restores <= {restores[1:0], O1_restore};
            drawing <= {drawing[0], O1_write && O1_drawing};
        end
    end

    tileset_mem restore_tiles (
        .address({tile_map_id, local_2}),
        .clock(CLOCK_50),
        .q(terrain_color)
    );
    wire [8:0] restored_color = tile_visible && terrain_color != 9'h1C7
                                ? terrain_color : bg_3;

	// Use the tile renderer's existing screen coordinates.
	assign screen_address = map_y * 17'd320 + map_x;
	assign tile_map_address = draw_object ? object_cell :
                              game_started ? scan_tile_address : 9'd0;

	// call title background
	background_mem title (
		.address(screen_address),
		.clock(CLOCK_50),
		.q(title_color)
	);
	defparam title.INIT_FILE = "./MIF/title_screen.mif";

	// normal game background
	background_mem bg (
		.address(draw_object ? sprite_bg_address : screen_address),
		.clock(CLOCK_50),
		.q(bg_color)
	);
	defparam bg.INIT_FILE = "./MIF/mushrooms_bg.mif";

	wire hide_mushroom = tile_map_id == MUSHROOM && collected[scan_tile_address];
    assign screen_color = !game_started ? title_color :
                         map_write && !hide_mushroom ? map_color : bg_color;
				
	
	// draw to tiles
	tile_render t0 (
		.Clock(CLOCK_50),
		.Resetn(Resetn && !pickup && (game_started || !start_pressed)),
		.pixel_x(map_x),
		.pixel_y(map_y),
		.pixel_color(map_color),
		.pixel_write(map_write),
		.pixel_ready(scan_write),
		.done(map_done),
		.tile_map_address(scan_tile_address),
		.tile_map_id(game_started ? tile_map_id : 4'd0)
	);
	
	// instatiate the sprite (change this)
	
	object O1 (
        .Resetn(draw_object),
        .restore_pixel(O1_restore),
        .drawing_pixel(O1_drawing),
        .background_address(sprite_bg_address),

		.Clock(CLOCK_50),
		.go(1'b0),
        .dir(2'b00),
        .VGA_x(O1_x),
        .VGA_y(O1_y),
        .VGA_color(O1_color),
        .VGA_write(O1_write),
        .done_write(O1_done), 
        .ps2_rec(1'b0),
        .player_x(player_x),
        .player_y(player_y),
		.moving(moving), 
		.in_air(in_air), 
		.dashing(dashing)
    );
		
	// connect to VGA controller
    vga_adapter VGA (
		.resetn(Resetn),
		.clock(CLOCK_50),
		.color(draw_object ? (restores[2] ? restored_color : color_3) : screen_color), 
		.x(draw_object ? x_3 : map_x),
		.y(draw_object ? y_3 : map_y),
		.write(Resetn && (draw_object ? writes[2] && !pickup : scan_write)),
		.VGA_R(VGA_R),
		.VGA_G(VGA_G),
		.VGA_B(VGA_B),
		.VGA_HS(VGA_HS),
		.VGA_VS(VGA_VS),
		.VGA_BLANK_N(VGA_BLANK_N),
		.VGA_SYNC_N(VGA_SYNC_N),
		.VGA_CLK(VGA_CLK),
        .vblank(vblank)
	);
			
	// background
	defparam VGA.RESOLUTION = "320x240";
	defparam VGA.COLOR_DEPTH = 9;
	defparam VGA.BACKGROUND_IMAGE = "./MIF/title_screen.mif";


endmodule 


// syncronizer, implemented as two FFs in series
module sync(D, Resetn, Clock, Q);
    input wire D;
    input wire Resetn, Clock;
    output reg Q;

    reg Qi; // internal node

    always @(posedge Clock)
        if (Resetn == 0) begin
            Qi <= 1'b0;
            Q <= 1'b0;
        end
        else begin
            Qi <= D;
            Q <= Qi;
        end
endmodule

// n-bit register with enable
module regn(R, Resetn, E, Clock, Q);
    parameter n = 8;

    input wire [n-1:0] R;
    input wire Resetn, E, Clock;
    output reg [n-1:0] Q;

    always @(posedge Clock)
        if (!Resetn)
            Q <= 0;
        else if (E)
            Q <= R;
endmodule


// up and down counter for spirte location (L/R and U/D)
module counter_ud (R, Clock, Resetn, L, Enable, Direction, Q);
	parameter n = 8;
	input wire [n-1:0] R;
	input wire Clock, Resetn, Enable, L, Direction;
	output reg [n-1:0] Q;
	
	always @(posedge Clock)
		if (Resetn == 0)
			Q <= 1'b0;
		else if (L == 1)
			Q <= R;
		else if (Enable)
			if (Direction) // when direction is 1 (right/up), add 1
				Q <= Q + {{n-1{1'b0}},1'b1};
			else 
				Q <= Q - {{n-1{1'b0}},1'b1};
					
endmodule

// only needs the updated object coordinates
module object (Resetn, Clock, go, dir, VGA_x, VGA_y, VGA_color, VGA_write, done_write, ps2_rec, player_x, player_y, moving, in_air, dashing, background_address, restore_pixel, drawing_pixel);
	
	// -- parameters 
	parameter OFFSET_X = 160;
	parameter OFFSET_Y = 120;
	parameter SPRITE_X_BITS = 4, SPRITE_Y_BITS = 4; 
	parameter obj_address = SPRITE_X_BITS + SPRITE_Y_BITS;
	parameter INIT_FILE = "./MIF/sprite_default.mif";
	parameter SPRITE_FLIP = 1'b0;
	
	
	// FSM states to draw object
	parameter A = 3'b000, B = 3'b001, C = 3'b010, D = 3'b011, E = 3'b100,
			  F = 3'b101, G = 3'b110, H = 3'b111;
	input wire Clock, Resetn;
	input wire go, ps2_rec;
	
	// -- vga communication
	output wire [8:0] VGA_x, VGA_y; // for syncing with object memory
	output wire [8:0] VGA_color;
	output wire VGA_write;
	output reg done_write;
	input wire [1:0] dir;

   input wire [8:0] player_x, player_y;
	input wire moving, in_air, dashing;
	
	// -- objects
	wire [8:0] X_initial, Y_initial;
	// wire [8:0] obj_X, obj_Y; // starting location
	wire [SPRITE_X_BITS-1:0] obj_XC;
	wire [SPRITE_Y_BITS-1:0] obj_YC; // access object memory (counters)
	wire Left, Right, Up, Down;
    wire [8:0] obj_color;
	reg obj_x_load, obj_y_load, obj_x_enable, obj_y_enable; // object counter controls (screen positions)
	reg erase; // erase/draw object
	reg write, pixel_X_load, pixel_Y_load, pixel_X_enable, pixel_Y_enable; // advances pixels inside sprite
	localparam SPRITE_WIDTH  = 16;
	localparam SPRITE_HEIGHT = 16;  
	
	
	// Initialize locations
	assign X_initial = OFFSET_X;
	assign Y_initial = OFFSET_Y;
    reg [2:0] y_Q, Y_D;
    reg [8:0] obj_X, obj_Y;
	
	// flipping sprite (change which pixel is returned by ROM)
	reg facing_left;
	wire [SPRITE_X_BITS-1:0] sprite_rom_x;
	
	// reverse the ROM column across sprite's row
	assign sprite_rom_x = (facing_left == SPRITE_FLIP) ? obj_XC : ~obj_XC;

    always @(posedge Clock) begin
        if (!Resetn) begin
            obj_X <= 9'd160;
            obj_Y <= 9'd120;
        end
        else if (y_Q == E) begin
            obj_X <= player_x;
            obj_Y <= player_y;
			facing_left <= 1'b0;   
			
			if (player_x != obj_X)
				facing_left <= (player_x < obj_X);
        end
    end

    wire position_changed;

    assign position_changed = (obj_X != player_x) || (obj_Y != player_y);
	
	// generate (x, y) coords to read object pixels (i think your code may go here)
    counter_ud U3 ({SPRITE_X_BITS{1'd0}}, Clock, Resetn, pixel_X_load, pixel_X_enable, 1'b1, obj_XC); // object column counter
        defparam U3.n = SPRITE_X_BITS;
    counter_ud U4 ({SPRITE_Y_BITS{1'd0}}, Clock, Resetn, pixel_Y_load, pixel_Y_enable, 1'b1, obj_YC); // object row counter
        defparam U4.n = SPRITE_Y_BITS;	
	
    assign Left = (dir == LEFT);
    assign Right = (dir == RIGHT);
    assign Up = (dir == UP);
    assign Down = (dir == DOWN);
	
	// FSM
	reg [1:0] draw_frame, movement_frame;
	reg walk_frame;
	reg [23:0] walk_timer;
	
	
	// FSM for drawing the sprite while it is moving
    always @ (*)
        case (y_Q)
            A:  Y_D = E;       // load (x,y) location counters
			
            B:  if (position_changed) 
					Y_D = C;   // PS2 key received to move object
				else if (movement_frame != draw_frame)	
					Y_D = F;   // draw next pose at the same spot
                else 
					Y_D = B;   // wait
					
            C:  if (obj_XC != SPRITE_WIDTH-1) 
					Y_D = C;    // erase row of object
                else 
					Y_D = D;
					
            D:  if (obj_YC != SPRITE_HEIGHT-1) 
					Y_D = C;    // next row of object to erase
                else 
					Y_D = E;    // done erase cycle
				
            E:  Y_D = F;        // +/- (x,y)
			
            F:  if (obj_XC != SPRITE_WIDTH-1) 
					Y_D = F;    // draw row of object
                else 
					Y_D = G;
					
            G:  if (obj_YC != SPRITE_HEIGHT-1) 
					Y_D = F;    // next row of object to draw
                else 
					Y_D = H;    // done draw cycle
					
            H:  Y_D = B;
			
            default: Y_D = A;
        endcase
    // FSM outputs
    always @ (*)
    begin
        // default assignments
		obj_x_load = 1'b0;
		obj_y_load = 1'b0;
		obj_x_enable = 1'b0;
		obj_y_enable = 1'b0;
		write = 1'b0;
		
		pixel_X_load = 1'b0;
		pixel_Y_load = 1'b0;
		pixel_X_enable = 1'b0;
		pixel_Y_enable = 1'b0;
		erase = 1'b0;
		done_write = 1'b0;
		
		
		case (y_Q) 
			A: begin
				// load starting positions of object
				obj_x_load = 1'b1;
				obj_y_load = 1'b1;
			end
			
			B: begin
				// return to first pixel inside sprite (set pixel counter to 0)
				pixel_X_load = 1'b1;
				pixel_Y_load = 1'b1;
			end
			
			C: begin
				// restore the background pixels inside the sprite across row
				pixel_X_enable = 1'b1; // advance counter
				write = 1'b1;
				erase = 1'b1; // choose background colour
			end
			
			D: begin
				// go to next row while erasing/changing the background
				pixel_X_load = 1'b1;
				pixel_Y_enable = 1'b1;
				erase = 1'b1;
			end
			
			E: begin
				// move object position on the screen (Change this)
				obj_x_enable = Right | Left;
				obj_y_enable = Up | Down;
			end
			
			F: begin
				// draw the pixels of the sprite across the row
				pixel_X_enable = 1'b1;
				write = 1'b1;
			end
			
			G: begin
				// move to next row while drawing
				pixel_X_load = 1'b1;
				pixel_Y_enable = 1'b1;
			end
			
			H: done_write = 1'b1;
		endcase
	end
	

    // FSM state FFs
    always @(posedge Clock)
        if (!Resetn)
            y_Q <= 3'b0;
        else
            y_Q <= Y_D;
			
			
	// -- ANIMATION -- 
	
	// reads pixel color from object memory
	wire [8:0] default_color, walk_color, jump_color, dash_color;
	
	// default
	object_mem Default ({obj_YC, sprite_rom_x}, Clock, default_color);
		defparam Default.n = 9;
		defparam Default.Mn = SPRITE_X_BITS + SPRITE_Y_BITS;
		defparam Default.INIT_FILE = "./MIF/sprite_default.mif";
		
	// walk
	object_mem Walk ({obj_YC, sprite_rom_x}, Clock, walk_color);
		defparam Walk.n = 9;
		defparam Walk.Mn = SPRITE_X_BITS + SPRITE_Y_BITS;
		defparam Walk.INIT_FILE = "./MIF/sprite_cross.mif";
		
	// jump
	object_mem Jump ({obj_YC, sprite_rom_x}, Clock, jump_color);
		defparam Jump.n = 9;
		defparam Jump.Mn = SPRITE_X_BITS + SPRITE_Y_BITS;
		defparam Jump.INIT_FILE = "./MIF/sprite_jump.mif";
		
	// dash
	object_mem Dash ({obj_YC, sprite_rom_x}, Clock, dash_color);
		defparam Dash.n = 9;
		defparam Dash.Mn = SPRITE_X_BITS + SPRITE_Y_BITS;
		defparam Dash.INIT_FILE = "./MIF/sprite_dash.mif";
		
	assign obj_color = (draw_frame == 2'b01) ? walk_color :
					   (draw_frame == 2'b10) ? jump_color : (draw_frame == 2'b11) ? dash_color : default_color;
					   
	// walking animation counter
	always @(posedge Clock) begin
		if (!Resetn || !moving || in_air || dashing) begin
			walk_timer <= 0;
			walk_frame <= 1'b0;
		end 
		else if (walk_timer == 24'd9_999_999) begin
			walk_timer <= 0;
			walk_frame <= ~walk_frame;
		end			
		else 
			walk_timer <= walk_timer + 1'b1;
	end
	
	// Frame FSM
	always @(*) begin 
		if (in_air)
			movement_frame = 2'b10;
		else if (moving && walk_frame)
			movement_frame = 2'b01;
		else if (dashing)
			movement_frame = 2'b11;
		else 
			movement_frame = 2'b00;
	end
					   
	// FSM for sprite 
	always @(posedge Clock) begin
		if (!Resetn)
			draw_frame <= 2'b00;
		else if (Y_D == F && (y_Q == E || y_Q == B)) // if about to draw and currently processing movement or stops moving
			draw_frame <= movement_frame;
	end
	
	
	// find (x, y) of current pixel to be drawn or erased
	regn U7 (obj_X + obj_XC, Resetn, 1'b1, Clock, VGA_x);
		defparam U7.n = 9;
	
	regn U8 (obj_Y + obj_YC, Resetn, 1'b1, Clock, VGA_y);
		defparam U8.n = 9;
	
	// synchronize write signal with VGA_x, VGA_y, VGA_color 
    regn U9 (write, Resetn, 1'b1, Clock, VGA_write);
        defparam U9.n = 1;
		
	// remember erase or draw for pixel for one clock cycle since memory is slower
	reg erase_delay;
	 
	always @(posedge Clock) begin
		if (!Resetn)
			erase_delay <= 1'b0;
		else 
			erase_delay <= erase;
	end

	// select color for the pixel stored in the ROM	 
	wire transparent_pixel;
	assign transparent_pixel = (obj_color == 9'b111000111) || (obj_color == 9'h186);
	 
	output wire restore_pixel, drawing_pixel;
    assign restore_pixel = erase_delay || transparent_pixel;
    reg inside_hitbox;
    always @(posedge Clock) inside_hitbox <= obj_XC < 4'd14;
    assign drawing_pixel = !erase_delay && inside_hitbox;
    assign VGA_color = obj_color;
	 
	// use background when erasing by making background a read only inside ROM
	 
	// screen coordinates assign the background pixels
	wire [8:0] background_x;
	wire [8:0] background_y;
	
	assign background_x = obj_X + obj_XC;
	assign background_y = obj_Y + obj_YC;
	 
	output wire [16:0] background_address;
	 
	assign background_address = background_y * 17'd320 + background_x;

endmodule
`default_nettype wire
