module game_loop (
    CLOCK_50,

    keyboard,

    player_x,
    player_y,
    clk_en,

    moving,
    in_air,

    tile_address,
    tile_id,

	dashing,
    won
);
    input CLOCK_50;
    input [7:0] keyboard;
    output reg [31:0] player_x, player_y;
    input clk_en;

    output wire moving, in_air, dashing;
    output reg won;

    output [8:0] tile_address;
    input [3:0] tile_id;

    assign moving = (vx != 32'sd0);
    assign in_air = (player_state == JUMPING) || (player_state == FALLING);
	 //assign dashing = (player_state == DASHING);
	 assign dashing = (dashes_left == 2'b0);

    // wire clk_en;

    reg signed [31:0] x, y, vx, vy; // fixed point with n[16] = 2^0

    reg [7:0] last_keyboard;

    localparam signed [31:0] WALK_SPEED =   32'b0000_0000_0000_0001_0100_0000_0000_0000;
    localparam signed [31:0] GRAVITY    =   32'b0000_0000_0000_0000_0100_0000_0000_0000;
    localparam signed [31:0] JUMP_SPEED =   32'b0000_0000_0000_0010_0010_0000_0000_0000;
    localparam signed [31:0] MAX_FALL_SPEED =   32'b0000_0000_0000_1000_0000_0000_0000_0000;
    localparam signed [31:0] DASH_SPEED =   32'b0000_0000_0000_0100_0000_0000_0000_0000;
    localparam signed [31:0] DASH_SPEED_DIAG =  32'b0000_0000_0000_0010_1101_0100_0001_0100;

    localparam [3:0] JUMP_FRAMES = 4'd12;
    localparam [3:0] DASH_FRAMES = 4'd12;

    localparam [1:0] MAX_DASHES = 2'd1;
    
    localparam signed [31:0] SPAWN_X = 32'sd2 <<< 20;
    localparam signed [31:0] SPAWN_Y = 32'sd10 <<< 20;
    localparam signed [31:0] SPRITE_OFFSET_X = 32'sd2 << 16;

    localparam GROUNDED = 2'd0, FALLING = 2'd1, JUMPING = 2'd2, DASHING = 2'd3;

    reg [1:0] player_state;
    reg [3:0] counter;
    reg [1:0] dashes_left;

    wire left, right, up, down;

    reg last_x_direction = 1'b1;

    wire left_pressed, right_pressed;

    assign left_pressed = keyboard[0] && !last_keyboard[0];
    assign right_pressed = keyboard[1] && !last_keyboard[1];

    assign left = keyboard[0] && 
        (!keyboard[1] || left_pressed || (!right_pressed && !last_x_direction));

    assign right = keyboard[1] && !left;

    assign up = keyboard[2];
    assign down = keyboard[3] && !keyboard[2];

    // frame_clock frameClock (.CLOCK_50(CLOCK_50), .reset(keyboard[7]), .tick(clk_en));
    
    localparam WAIT_FRAME = 2'd0;
    localparam START_COLLISION = 2'd1;
    localparam WAIT_COLLISION = 2'd2;

    reg [1:0] game_state;
    wire collision_start, collision_done;

    assign collision_start = (game_state == START_COLLISION);

    wire signed [31:0] resolved_x, resolved_y;
    wire hit_left, hit_right, hit_up, hit_down;
    wire grounded, dying;

    collision collision_handler (
        .CLOCK_50(CLOCK_50),
        .reset(keyboard[7]),
        .start(collision_start),

        .x(x),
        .y(y),
        .vx(vx),
        .vy(vy),

        .resolved_x(resolved_x),
        .resolved_y(resolved_y),

        .hit_left(hit_left),
        .hit_right(hit_right),
        .hit_up(hit_up),
        .hit_down(hit_down),

        .grounded(grounded),
        .dying(dying),

        .tile_address(tile_address),
        .tile_id(tile_id),

        .done(collision_done)
    );

always @(posedge CLOCK_50) begin
    if (keyboard[7]) begin
        x <= SPAWN_X;
        y <= SPAWN_Y;
        vx <= 0;
        vy <= 0;

        last_x_direction <= 1'b1;
        last_keyboard <= keyboard;

        player_state <= FALLING;
        game_state <= WAIT_FRAME;

        counter <= 0;
        dashes_left <= MAX_DASHES;

        player_x <= SPAWN_X;
        player_y <= SPAWN_Y;

        won <= 1'b0;
    end
    else begin
        case (game_state)

            WAIT_FRAME: begin
                if (clk_en) begin

                    if (left)
                        last_x_direction <= 1'b0;
                    else if (right)
                        last_x_direction <= 1'b1;

                    last_keyboard <= keyboard;

                    if (player_state != DASHING) begin
                        if (left)
                            vx <= -WALK_SPEED;
                        else if (right)
                            vx <= WALK_SPEED;
                        else
                            vx <= 0;
                    end

                    case (player_state)
                        GROUNDED: begin
                            vy <= 0;
                            dashes_left <= MAX_DASHES;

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
                            if (vy + GRAVITY > MAX_FALL_SPEED)
                                vy <= MAX_FALL_SPEED;
                            else
                                vy <= vy + GRAVITY;
                        end

                        DASHING: begin
                            if (counter == 0) begin
                                player_state <= FALLING;
                                vy <= vy >>> 1;

                                if (left)
                                    vx <= -WALK_SPEED;
                                else if (right)
                                    vx <= WALK_SPEED;
                                else
                                    vx <= 0;
                            end
                            else begin
                                counter <= counter - 1'b1;
                            end
                        end

                        default:
                            player_state <= FALLING;
                    endcase

                    // Dash initiation
                    if (player_state != DASHING &&
                        keyboard[5] && !last_keyboard[5] &&
                        dashes_left != 0) begin

                        player_state <= DASHING;
                        counter <= DASH_FRAMES - 1'b1;
                        dashes_left <= dashes_left - 1'b1;

                        if ((left || right) && (up || down)) begin
                            vx <= left ? -DASH_SPEED_DIAG
                                       : DASH_SPEED_DIAG;

                            vy <= up ? -DASH_SPEED_DIAG
                                     : DASH_SPEED_DIAG;
                        end
                        else if (left || right) begin
                            vx <= left ? -DASH_SPEED : DASH_SPEED;
                            vy <= 0;
                        end
                        else if (up || down) begin
                            vx <= 0;
                            vy <= up ? -DASH_SPEED : DASH_SPEED;
                        end
                        else begin
                            vx <= last_x_direction ?
                                  DASH_SPEED : -DASH_SPEED;
                            vy <= 0;
                        end
                    end

                    game_state <= START_COLLISION;
                end
            end

            START_COLLISION: begin
                game_state <= WAIT_COLLISION;
            end

            WAIT_COLLISION: begin
                if (collision_done) begin

                    if (dying) begin
                        // Respawn
                        x <= SPAWN_X;
                        y <= SPAWN_Y;
                        vx <= 0;
                        vy <= 0;

                        player_x <= SPAWN_X;
                        player_y <= SPAWN_Y;

                        player_state <= FALLING;
                        dashes_left <= MAX_DASHES;
                        counter <= 0;
                    end
                    else begin
                        // Commit resolved position
                        x <= resolved_x;
                        y <= resolved_y;

                        player_x <= resolved_x - SPRITE_OFFSET_X;
                        player_y <= resolved_y;

                        if (resolved_y == 0)
                            won <= 1'b1;

                        // Horizontal collision
                        if (hit_left || hit_right)
                            vx <= 0;

                        // Ceiling collision
                        if (hit_up) begin
                            vy <= 0;
                            player_state <= FALLING;
                        end

                        // Landing
                        if (hit_down) begin
                            vy <= 0;
                            player_state <= GROUNDED;
                            dashes_left <= MAX_DASHES;
                        end
                        else if (player_state != DASHING) begin
                            if (grounded && vy >= 0) begin
                                player_state <= GROUNDED;
                                vy <= 0;
                                dashes_left <= MAX_DASHES;
                            end
                            else if (player_state == GROUNDED)
                                player_state <= FALLING;
                        end
                    end

                    game_state <= WAIT_FRAME;
                end
            end

            default:
                game_state <= WAIT_FRAME;

        endcase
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
