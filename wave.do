onerror {resume}
quietly WaveActivateNextPane {} 0
add wave -noupdate /game_loop_tb/DUT/CLOCK_50
add wave -noupdate -expand /game_loop_tb/DUT/keyboard
add wave -noupdate /game_loop_tb/DUT/player_x
add wave -noupdate /game_loop_tb/DUT/player_y
add wave -noupdate /game_loop_tb/DUT/clk_en
add wave -noupdate /game_loop_tb/DUT/x
add wave -noupdate /game_loop_tb/DUT/y
add wave -noupdate /game_loop_tb/DUT/vx
add wave -noupdate /game_loop_tb/DUT/vy
add wave -noupdate /game_loop_tb/DUT/last_keyboard
add wave -noupdate /game_loop_tb/DUT/player_state
add wave -noupdate /game_loop_tb/DUT/counter
add wave -noupdate /game_loop_tb/DUT/frameClock/CLOCK_50
add wave -noupdate /game_loop_tb/DUT/frameClock/reset
add wave -noupdate /game_loop_tb/DUT/frameClock/tick
add wave -noupdate /game_loop_tb/DUT/frameClock/counter
add wave -noupdate -radix unsigned {/game_loop_tb/player_x[24:16]}
add wave -noupdate -radix unsigned {/game_loop_tb/player_y[24:16]}
TreeUpdate [SetDefaultTree]
WaveRestoreCursors {{Cursor 1} {2027820920 ps} 0}
quietly wave cursor active 1
configure wave -namecolwidth 211
configure wave -valuecolwidth 100
configure wave -justifyvalue left
configure wave -signalnamewidth 0
configure wave -snapdistance 10
configure wave -datasetprefix 0
configure wave -rowmargin 4
configure wave -childrowmargin 2
configure wave -gridoffset 0
configure wave -gridperiod 1
configure wave -griddelta 40
configure wave -timeline 0
configure wave -timelineunits ps
update
WaveRestoreZoom {0 ps} {1932126 ns}
