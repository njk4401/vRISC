onerror {resume}
quietly WaveActivateNextPane {} 0
add wave -noupdate -radix unsigned /dm_cache_test/i
add wave -noupdate -color {Slate Blue} -radix ascii -radixshowbase 0 /dm_cache_test/wave_msg
add wave -noupdate -color {Orange Red} -radix unsigned /dm_cache_test/err
add wave -noupdate /dm_cache_test/DUT/state
add wave -noupdate -color {Slate Blue} -radix ascii -radixshowbase 0 /dm_cache_test/state_msg
add wave -noupdate /dm_cache_test/DUT/clk
add wave -noupdate /dm_cache_test/DUT/rst
add wave -noupdate /dm_cache_test/DUT/wr
add wave -noupdate -radix hexadecimal /dm_cache_test/DUT/data_in
add wave -noupdate -radix hexadecimal /dm_cache_test/DUT/addr
add wave -noupdate -radix hexadecimal /dm_cache_test/DUT/data
add wave -noupdate /dm_cache_test/DUT/cam_hit
add wave -noupdate /dm_cache_test/DUT/done
add wave -noupdate /dm_cache_test/DUT/ready
add wave -noupdate /dm_cache_test/DUT/fetching
add wave -noupdate /dm_cache_test/DUT/writeback
add wave -noupdate -radix hexadecimal /dm_cache_test/DUT/tag_mem
add wave -noupdate /dm_cache_test/DUT/valid
add wave -noupdate /dm_cache_test/DUT/dirty
add wave -noupdate /dm_cache_test/DUT/fetch_state
add wave -noupdate /dm_cache_test/DUT/write_state
add wave -noupdate /dm_cache_test/DUT/prefetch_state
add wave -noupdate -radix hexadecimal /dm_cache_test/DUT/mm_addr
add wave -noupdate -radix hexadecimal /dm_cache_test/DUT/mm_data
add wave -noupdate -radix hexadecimal /dm_cache_test/DUT/cm_in
add wave -noupdate -radix hexadecimal /dm_cache_test/DUT/cm_addr
add wave -noupdate -radix unsigned /dm_cache_test/DUT/word
add wave -noupdate -radix unsigned /dm_cache_test/DUT/mm_word_offset
add wave -noupdate -radix unsigned /dm_cache_test/DUT/cm_word_offset
add wave -noupdate /dm_cache_test/DUT/cm_wr
add wave -noupdate -radix hexadecimal /dm_cache_test/DUT/tag
add wave -noupdate -radix hexadecimal /dm_cache_test/DUT/evict_tag
add wave -noupdate -radix unsigned /dm_cache_test/DUT/group
add wave -noupdate -radix unsigned /dm_cache_test/DUT/prefetch_group
add wave -noupdate /dm_cache_test/DUT/replace_way
add wave -noupdate /dm_cache_test/DUT/selected_way
add wave -noupdate /dm_cache_test/DUT/prefetch_way
add wave -noupdate /dm_cache_test/DUT/way_hit
TreeUpdate [SetDefaultTree]
WaveRestoreCursors {{Cursor 1} {12101271 ps} 0}
quietly wave cursor active 1
configure wave -namecolwidth 150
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
WaveRestoreZoom {7911955 ps} {8366660 ps}
