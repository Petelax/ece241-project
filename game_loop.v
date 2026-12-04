module game_loop (
    CLOCK_50,

    keyboard,

    player_x,
    player_y,
    clk_en,
	
	moving,
	in_air
);
    input CLOCK_50;
    input [7:0] keyboard;
    output reg [31:0] player_x, player_y;
    input clk_en;
	
    output wire moving, in_air;
	
    assign moving = (vx != 32'sd0);
    assign in_air = (player_state == JUMPING) || (player_state == FALLING);

    // wire clk_en;

    reg signed [31:0] x, y, vx, vy; // fixed point with n[16] = 2^0

    reg [7:0] last_keyboard;

    localparam signed [31:0] WALK_SPEED = 	32'b0000_0000_0000_0001_0100_0000_0000_0000;
	 localparam signed [31:0] GRAVITY 	= 	32'b0000_0000_0000_0000_0100_0000_0000_0000;
    localparam signed [31:0] JUMP_SPEED = 	32'b0000_0000_0000_0001_1000_0000_0000_0000;

    localparam signed [31:0] MAX_X = 32'sd304 <<< 16;
    localparam signed [31:0] MAX_Y = 32'sd224 <<< 16;

    localparam [3:0] JUMP_FRAMES = 4'd12;

    localparam GROUNDED = 2'd0, FALLING = 2'd1, JUMPING = 2'd2, DASHING = 2'd3;

    reg [1:0] player_state;
    reg [3:0] counter;

    // frame_clock frameClock (.CLOCK_50(CLOCK_50), .reset(keyboard[7]), .tick(clk_en));

    always @ (posedge CLOCK_50) begin

        if (keyboard[7]) begin
            x <= (32'd160 << 16);
			y <= 32'b0;
            vx <= 0;
            vy <= 0;
            player_state <= FALLING;
            counter <= 0;
			player_x <= (32'd160 << 16);
			player_y <= 32'b0;
        end
		else if (clk_en) begin
            last_keyboard <= keyboard;
			if (keyboard[0] && !keyboard[1])
				vx <= -WALK_SPEED;
			else if (!keyboard[0] && keyboard[1])
				vx <= WALK_SPEED;
			else
				vx <= 0;

            case (player_state)
                GROUNDED: begin
                    vy <= 0;

                    if (keyboard[4] && !last_keyboard[4]) begin
                        player_state <= JUMPING;
                        vy <= -JUMP_SPEED;
                        counter <= JUMP_FRAMES - 1'b1;
                    end
                end

                JUMPING: begin
                    if (!keyboard[4] || counter == 0) begin
                        player_state <= FALLING;
                        vy <= vy + GRAVITY;
                    end
                    else begin
                        vy <= -JUMP_SPEED;
                        counter <= counter - 1'b1;
                    end
                end

                FALLING: begin
                    vy <= vy + GRAVITY;
                end

                default: begin
                    player_state <= FALLING;
                end
            endcase

			if (x+vx < 0)
				x <= 0;
			else if (x+vx > MAX_X)
				x <= MAX_X;
			else
				x <= x + vx;

            if (y+vy >= MAX_Y && vy > 0) begin
                y <= MAX_Y;
                vy <= 0;
                player_state <= GROUNDED;
            end
            else if (y + vy < 0) begin
                y <= 0;
                vy <= 0;
                player_state <= FALLING;
            end
            else
                y <= y + vy;
			
			player_x <= x;
			player_y <= y;
		end
        
    end

endmodule

module frame_clock (
    CLOCK_50,
    reset,
    tick
);
    input CLOCK_50, reset;
    output reg tick;

    //localparam [19:0] CLOCKS_PER_TICK = 20'd833333;
	 localparam [19:0] CLOCKS_PER_TICK = 20'd100;

    reg [19:0] counter;

    always @ (posedge CLOCK_50) begin
        if (reset) begin
            counter <= 1'b0;
            tick <= 1'b0;
        end
        else if (counter == CLOCKS_PER_TICK - 1) begin
            counter <= 1'b0;
            tick <= 1'b1;
        end
        else begin
            counter <= counter + 1;
            tick <= 1'b0;
        end
        
    end

endmodule
