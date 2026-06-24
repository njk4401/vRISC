onerror {resume}
quietly WaveActivateNextPane {} 0
add wave -noupdate -color Magenta -radix ascii -radixshowbase 0 /risc_tb/wave_msg
add wave -noupdate -color {Cornflower Blue} -label {MC0 Instruction} -radix ascii -radixshowbase 0 /risc_tb/iw0
add wave -noupdate -color {Cornflower Blue} -label {MC1 Instruction} -radix ascii -radixshowbase 0 /risc_tb/iw1
add wave -noupdate -color {Cornflower Blue} -label {MC2 Instruction} -radix ascii -radixshowbase 0 /risc_tb/iw2
add wave -noupdate -color {Cornflower Blue} -label {MC3 Instruction} -radix ascii -radixshowbase 0 /risc_tb/iw3
add wave -noupdate -label Clock /risc_tb/DUT/clk
TreeUpdate [SetDefaultTree]
quietly WaveActivateNextPane
add wave -noupdate -label Reset /risc_tb/DUT/rst
add wave -noupdate -label {Input Peripherals} -radix hexadecimal /risc_tb/DUT/in
add wave -noupdate -label {Output Peripherals} -radix hexadecimal /risc_tb/DUT/out
add wave -noupdate -label RF -radix decimal /risc_tb/DUT/rf
add wave -noupdate -label {Shadow RF} -radix decimal /risc_tb/DUT/shadow_rf
add wave -noupdate -divider ALU
add wave -noupdate -label SR /risc_tb/DUT/sr
add wave -noupdate -label {Shadow SR} /risc_tb/DUT/shadow_sr
add wave -noupdate -label InA -radix decimal /risc_tb/DUT/alu_inA
add wave -noupdate -label InB -radix decimal /risc_tb/DUT/alu_inB
add wave -noupdate -label TempH -radix decimal /risc_tb/DUT/alu_tempH
add wave -noupdate -label TempL -radix decimal /risc_tb/DUT/alu_tempL
add wave -noupdate -label Out -radix decimal /risc_tb/DUT/alu_out
add wave -noupdate -divider DM
add wave -noupdate -label SP -radix hexadecimal /risc_tb/DUT/sp
add wave -noupdate -label {Shadow SP} -radix hexadecimal /risc_tb/DUT/shadow_sp
add wave -noupdate -label Write /risc_tb/DUT/dm_wr
add wave -noupdate -label In -radix hexadecimal /risc_tb/DUT/dm_in
add wave -noupdate -label Addr -radix hexadecimal /risc_tb/DUT/dm_addr
add wave -noupdate -label Out -radix hexadecimal /risc_tb/DUT/dm_out
add wave -noupdate -label Fetching /risc_tb/DUT/dm_fetch
add wave -noupdate -label Ready /risc_tb/DUT/dm_ready
add wave -noupdate -divider PM
add wave -noupdate -label PC -radix hexadecimal /risc_tb/DUT/pc
add wave -noupdate -label {Shadow PC} -radix hexadecimal /risc_tb/DUT/shadow_pc
add wave -noupdate -label Out -radix hexadecimal /risc_tb/DUT/pm_out
add wave -noupdate -label Ready /risc_tb/DUT/pm_ready
add wave -noupdate -divider BP
add wave -noupdate -label Index -radix hexadecimal -childformat {{{/risc_tb/DUT/bp_index[3]} -radix hexadecimal} {{/risc_tb/DUT/bp_index[2]} -radix hexadecimal} {{/risc_tb/DUT/bp_index[1]} -radix hexadecimal} {{/risc_tb/DUT/bp_index[0]} -radix hexadecimal}} -subitemconfig {{/risc_tb/DUT/bp_index[3]} {-height 15 -radix hexadecimal} {/risc_tb/DUT/bp_index[2]} {-height 15 -radix hexadecimal} {/risc_tb/DUT/bp_index[1]} {-height 15 -radix hexadecimal} {/risc_tb/DUT/bp_index[0]} {-height 15 -radix hexadecimal}} /risc_tb/DUT/bp_index
add wave -noupdate -label Update /risc_tb/DUT/bp_update
add wave -noupdate -label Taken /risc_tb/DUT/jmp_taken
add wave -noupdate -label Prediction /risc_tb/DUT/jmp_prediction
add wave -noupdate -label Out /risc_tb/DUT/bp_out
add wave -noupdate -label Mispredicted /risc_tb/DUT/jmp_mispredict
add wave -noupdate -divider Misc.
add wave -noupdate -radix unsigned /risc_tb/DUT/ri1
add wave -noupdate -radix unsigned /risc_tb/DUT/rj1
add wave -noupdate -radix unsigned /risc_tb/DUT/ri2
add wave -noupdate -radix unsigned /risc_tb/DUT/rj2
add wave -noupdate -radix unsigned /risc_tb/DUT/ri3
add wave -noupdate -radix unsigned /risc_tb/DUT/rj3
add wave -noupdate -radix hexadecimal /risc_tb/DUT/ma_base
add wave -noupdate -radix hexadecimal /risc_tb/DUT/ma_offset
add wave -noupdate /risc_tb/DUT/stall0
add wave -noupdate /risc_tb/DUT/stall1
add wave -noupdate /risc_tb/DUT/stall2
add wave -noupdate /risc_tb/DUT/stall3
TreeUpdate [SetDefaultTree]
WaveRestoreCursors {{Cursor 1} {1140000 ps} 0}
quietly wave cursor active 1
configure wave -namecolwidth 135
configure wave -valuecolwidth 100
configure wave -justifyvalue left
configure wave -signalnamewidth 1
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
WaveRestoreZoom {905485 ps} {1615501 ps}
