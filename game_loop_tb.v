`timescale 1ns/1ps

module game_loop_tb;

    reg CLOCK_50;
    reg [7:0] keyboard;

    wire [31:0] player_x;
    wire [31:0] player_y;

    game_loop DUT (
        .CLOCK_50(CLOCK_50),
        .keyboard(keyboard),
        .player_x(player_x),
        .player_y(player_y)
    );

    // 50 MHz clock
    initial CLOCK_50 = 0;
    always #10 CLOCK_50 = ~CLOCK_50;

    // Wait for n game ticks
    task wait_frames;
        input integer n;
        integer i;
        begin
            for (i = 0; i < n; i = i + 1) begin
                @(posedge CLOCK_50);
                while (!DUT.clk_en)
                    @(posedge CLOCK_50);

                @(negedge CLOCK_50);
            end
        end
    endtask

    initial begin
        keyboard = 8'b0;

        // Reset
        keyboard[7] = 1;
        #100;
        keyboard[7] = 0;

        // Fall to ground
        wait_frames(60);

        // Move right
        keyboard[1] = 1;
        wait_frames(30);
        keyboard[1] = 0;

        wait_frames(5);

        // Move left
        keyboard[0] = 1;
        wait_frames(30);
        keyboard[0] = 0;

        wait_frames(5);

        // Short jump: hold for 3 frames
        keyboard[4] = 1;
        wait_frames(3);
        keyboard[4] = 0;

        // Wait for landing
        wait_frames(60);

        // Full jump: hold for 20 frames
        // Constant upward velocity should end
        // after 12 frames, despite holding jump
        keyboard[4] = 1;
        wait_frames(20);
        keyboard[4] = 0;

        wait_frames(60);

        // Jump while moving right
        keyboard[1] = 1;
        keyboard[4] = 1;
        wait_frames(12);
        keyboard[4] = 0;

        wait_frames(30);
        keyboard[1] = 0;

        // Test right boundary
        keyboard[1] = 1;
        wait_frames(300);
        keyboard[1] = 0;

        // Test left boundary
        keyboard[0] = 1;
        wait_frames(300);
        keyboard[0] = 0;

        wait_frames(5);

        $stop;
    end

endmodule
