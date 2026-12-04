module collision (
    CLOCK_50,
    reset,

    start,

    x,
    y,
    vx,
    vy,

    resolved_x,
    resolved_y,

    hit_left,
    hit_right,
    hit_up,
    hit_down,

    grounded,
    dying,

    tile_address,
    tile_id,

    done
);
    input CLOCK_50;
    input reset;

    input start;

    input signed [31:0] x;
    input signed [31:0] y;
    input signed [31:0] vx;
    input signed [31:0] vy;

    output reg signed [31:0] resolved_x;
    output reg signed [31:0] resolved_y;

    output reg hit_left;
    output reg hit_right;
    output reg hit_up;
    output reg hit_down;

    output reg grounded;
    output reg dying;

    output [8:0] tile_address;
    input [3:0] tile_id;

    output reg done;


    localparam signed [31:0] W = 32'd12 << 16;
    localparam signed [31:0] H = 32'd16 << 16;
    localparam signed [31:0] TILE_SIZE = 32'd16 << 16;
    localparam signed [31:0] MIN_X = (32'd2 << 16);
    localparam signed [31:0] MAX_X = (32'd320 << 16) - W;
    localparam signed [31:0] MAX_Y = (32'd240 << 16);
    
    localparam IDLE = 3'd0, 
        CHECK_X = 3'd1, 
        CHECK_Y = 3'd2, 
        CHECK_GROUND = 3'd3, 
        CHECK_HAZARD = 3'd4;

    reg [2:0] state;
    reg [1:0] corner;
    reg waiting, solid_found;

    reg signed [31:0] dx, dy, probe_x, probe_y;

    wire solid, hazard, blocked;
    wire in_bounds;

    assign hazard = in_bounds && (tile_id == 4'd5 || tile_id == 4'd6 || tile_id == 4'd7 || tile_id == 4'd8);
    assign solid = in_bounds && (tile_id != 0) && !hazard && (tile_id != 14);
    assign blocked = solid_found || solid;

    wire signed [31:0] next_x, next_y, clamped_x, clamped_y;

    assign next_x = resolved_x + dx;
    assign next_y = resolved_y + dy;
    assign clamped_x = (next_x < 0) ? 0 : ((next_x > MAX_X) ? MAX_X : next_x);
    assign clamped_y = (next_y < 0) ? 0 : ((next_y > MAX_Y) ? MAX_Y : next_y);


    always @ (*) begin
        probe_x = resolved_x;
        probe_y = resolved_y;

        case (state)
            CHECK_X: begin
                probe_x = dx > 0 ? (clamped_x + W - 1) : clamped_x;
                probe_y = resolved_y + (corner[0] ? H-1 : 0);
            end
            CHECK_Y: begin
                probe_x = resolved_x + (corner[0] ? W-1 : 0);
                probe_y = dy > 0 ? (clamped_y + H - 1) : clamped_y;
            end
            CHECK_GROUND: begin
                probe_x = resolved_x + (corner[0] ? W-1 : 0);
                probe_y = resolved_y + H;
            end
            CHECK_HAZARD: begin
                probe_x = resolved_x + (corner[0] ? W-1 : 0);
                probe_y = resolved_y + (corner[1] ? H-1 : 0);
            end
            default: begin

            end
        endcase

    end

    wire [4:0] col = probe_x[24:20];
    wire [4:0] row = probe_y[24:20];

    assign in_bounds = (row < 15) && (col < 20);

    wire signed [31:0] tx = {7'b0, col, 20'b0};
    wire signed [31:0] ty = {7'b0, row, 20'b0};

    
    assign tile_address = row < 15 && col < 20 ? row * 9'd20 + col : 9'd0;

    always @(posedge CLOCK_50) begin
        done <= 0;

        if (reset || (state == IDLE && start)) begin
            state <= reset ? IDLE : CHECK_X;
            resolved_x <= reset ? 0 : x;
            resolved_y <= reset ? 0 : y;
            dx <= reset ? 0 : vx;
            dy <= reset ? 0 : vy;

            corner <= 0;
            waiting <= 0;
            solid_found <= 0;
            hit_left <= 1'b0;
            hit_right <= 1'b0;
            hit_up <= 1'b0;
            hit_down <= 1'b0;
            grounded <= 1'b0;
            dying <= 1'b0;
        end
        else if (state != IDLE) begin
            waiting <= !waiting;

            if (waiting) begin
                if (state == CHECK_HAZARD) begin
                    dying <= dying || hazard;
                    corner <= corner + 1'b1;

                    if (corner == 3) begin
                        done <= 1;
                        state <= IDLE;
                    end
                end
                else if (corner == 0) begin
                    solid_found <= solid;
                    corner <= 1;
                end
                else begin
                    corner <= 0;
                    solid_found <= 0;
                    state <= state + 1'b1;

                    case (state)
                        CHECK_X: begin
                            hit_left <= next_x < 0 || (blocked && dx < 0);
                            hit_right <= next_x > MAX_X || (blocked && dx > 0);

                            if (blocked && dx > 0)
                                resolved_x <= tx - W;
                            else if (blocked && dx < 0)
                                resolved_x <= tx + TILE_SIZE;
                            else
                                resolved_x <= clamped_x;
                        end
                        CHECK_Y: begin
                            hit_up <= next_y < 0 || (blocked && dy < 0);
                            // hit_down <= (next_y >= MAX_Y && dy > 0) || (blocked && dy > 0);
                            hit_down <= blocked && dy > 0;

                            if (blocked && dy > 0)
                                resolved_y <= ty - H;
                            else if (blocked && dy < 0)
                                resolved_y <= ty + TILE_SIZE;
                            else
                                resolved_y <= clamped_y;

                            if (next_y >= MAX_Y && !blocked)
                                dying <= 1'b1;
                            
                        end
                        CHECK_GROUND: begin
                            grounded <= blocked && probe_y[19:0] == 0;
                            
                        end
                    default: begin
                        

                    end
                    endcase


                end
            end

        end


    end

endmodule
