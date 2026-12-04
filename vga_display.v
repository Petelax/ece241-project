 `default_nettype none

// 320 x 240 display, 9-bit RGB colour.
// KEY0 returns to the title. KEY1 starts the game.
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
	wire [16:0] screen_address;
	wire [8:0] bg_color, title_color, screen_color;
	

	always @(posedge CLOCK_50) begin
		if (!Resetn)
			game_started <= 1'b0;
		else if (start_pressed)
			game_started <= 1'b1;
	end

	// map_done marks each finished scan, physics enable high across redraws.
    reg level_ready = 0;
    always @(posedge CLOCK_50) begin
        if (!Resetn || !game_started) level_ready <= 0;
        else if (map_done) level_ready <= 1;
    end
    assign start_game = Resetn && game_started && level_ready;
    wire next_scan = game_started && map_done;
    reg [8:0] draw_x, draw_y;
    reg facing_left;
    reg [1:0] draw_frame;
    reg [23:0] walk_timer;
    reg walk_frame;
	
    always @(posedge CLOCK_50) begin
        if (!start_game || !moving || in_air || dashing) begin
            walk_timer <= 0;
            walk_frame <= 0;
        end else if (walk_timer == 24'd9_999_999) begin
            walk_timer <= 0;
            walk_frame <= ~walk_frame;
        end else walk_timer <= walk_timer + 1'b1;
    end
	
    always @(posedge CLOCK_50) begin
        if (!start_game) begin
            draw_x <= player_x;
            draw_y <= player_y;
            facing_left <= 0;
            draw_frame <= 0;
        end else if (next_scan) begin
            if (player_x != draw_x) facing_left <= player_x < draw_x;
            draw_x <= player_x;
            draw_y <= player_y;
            if (in_air) draw_frame <= 2;
            else if (moving && walk_frame) draw_frame <= 1;
            else if (dashing) draw_frame <= 3;
            else draw_frame <= 0;
        end
    end

	// Use the tile renderer's existing screen coordinates.
	assign screen_address = map_y * 17'd320 + map_x;
	assign tile_map_address = game_started ? scan_tile_address : 9'd0;

	// call title background
	background_mem title (
		.address(screen_address),
		.clock(CLOCK_50),
		.q(title_color)
	);
	defparam title.INIT_FILE = "./MIF/title_screen.mif";

	// normal game background
	background_mem bg (
		.address(screen_address),
		.clock(CLOCK_50),
		.q(bg_color)
	);
	defparam bg.INIT_FILE = "./MIF/mushrooms_bg.mif";

    // collision uses a 14x16 player box. 
    wire [8:0] cell_x = {map_x[8:4], 4'b0};
    wire [8:0] cell_y = {map_y[8:4], 4'b0};
    wire touches_cell = draw_x < cell_x + 9'd16 && cell_x < draw_x + 9'd14 &&
                        draw_y < cell_y + 9'd16 && cell_y < draw_y + 9'd16;
						
    localparam MUSHROOM = 4'hE;
	
    reg [299:0] collected;
	
    wire pickup = start_game && tile_map_id == MUSHROOM && touches_cell;
	
    always @(posedge CLOCK_50) begin
        if (!Resetn) 
			collected <= 0;
        else if (scan_write && pickup) 
			collected[scan_tile_address] <= 1'b1;
    end
	
    wire hide_mushroom = tile_map_id == MUSHROOM && (collected[scan_tile_address] || pickup);
    wire [8:0] level_color = map_write && !hide_mushroom ? map_color : bg_color;
	wire on_player = start_game && map_x >= draw_x && map_x < draw_x + 9'd16 &&
                                   map_y >= draw_y && map_y < draw_y + 9'd16;
								   
								   
    wire [3:0] local_x = map_x[3:0] - draw_x[3:0];
    wire [3:0] local_y = map_y[3:0] - draw_y[3:0];
    wire [7:0] sprite_address = {local_y, (facing_left ? ~local_x : local_x)};
    wire [8:0] idle_color, walk_color, jump_color, dash_color;
	
    object_mem #(
		.n(9), 
		.Mn(8), 
		.INIT_FILE("./MIF/sprite_default.mif")
	) idle_rom(sprite_address, CLOCK_50, idle_color);
		
    object_mem #(
		.n(9), 
		.Mn(8), 
		.INIT_FILE("./MIF/sprite_cross.mif")) walk_rom(sprite_address, CLOCK_50, walk_color);
		
    object_mem #(
		.n(9), 
		.Mn(8), 
		.INIT_FILE("./MIF/sprite_jump.mif")
	) jump_rom (sprite_address, CLOCK_50, jump_color);
		
    object_mem #(
		.n(9), 
		.Mn(8), 
		.INIT_FILE("./MIF/sprite_dash.mif")) dash_rom(sprite_address, CLOCK_50, dash_color);

    wire [8:0] player_color = draw_frame == 1 ? walk_color : draw_frame == 2 ? jump_color :
                              draw_frame == 3 ? dash_color : idle_color;
							  
    wire opaque_player = on_player && player_color != 9'h1C7 && player_color != 9'h186;
    assign screen_color = !game_started ? title_color :
                          opaque_player ? player_color : level_color;

    // draw to tiles
	tile_render t0 (
		.Clock(CLOCK_50),
		.Resetn(Resetn && !next_scan && (game_started || !start_pressed)),
		.pixel_x(map_x),
		.pixel_y(map_y),
		.pixel_color(map_color),
		.pixel_write(map_write),
		.pixel_ready(scan_write),
		.done(map_done),
		.tile_map_address(scan_tile_address),
		.tile_map_id(game_started ? tile_map_id : 4'd0)
	);
	
	// connect to VGA controller
    vga_adapter VGA (
		.resetn(Resetn),
		.clock(CLOCK_50),
		.color(screen_color), 
		.x(map_x),
		.y(map_y),
		.write(Resetn && scan_write),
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

`default_nettype wire
