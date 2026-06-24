onerror {resume}
quietly WaveActivateNextPane {} 0
add wave -noupdate /pm_cache_test/DUT/rst
add wave -noupdate /pm_cache_test/DUT/clk
add wave -noupdate -radix hexadecimal /pm_cache_test/DUT/addr
add wave -noupdate -radix hexadecimal /pm_cache_test/DUT/data
add wave -noupdate /pm_cache_test/DUT/fetching
add wave -noupdate /pm_cache_test/DUT/ready
add wave -noupdate /pm_cache_test/DUT/done
add wave -noupdate /pm_cache_test/DUT/hit
add wave -noupdate -radix unsigned /pm_cache_test/DUT/state
add wave -noupdate -radix unsigned /pm_cache_test/DUT/fetch_state
add wave -noupdate /pm_cache_test/DUT/cm_wr
add wave -noupdate -radix hexadecimal /pm_cache_test/DUT/cm_addr
add wave -noupdate -radix decimal /pm_cache_test/DUT/word
add wave -noupdate -radix unsigned /pm_cache_test/DUT/cm_word_offset
add wave -noupdate -radix unsigned /pm_cache_test/DUT/mm_word_offset
add wave -noupdate -radix hexadecimal /pm_cache_test/DUT/mm_addr
add wave -noupdate -radix hexadecimal /pm_cache_test/DUT/mm_data
add wave -noupdate -radix hexadecimal /pm_cache_test/DUT/tag
add wave -noupdate -radix hexadecimal /pm_cache_test/DUT/evict_tag
add wave -noupdate /pm_cache_test/DUT/replace_way
add wave -noupdate /pm_cache_test/DUT/selected_way
add wave -noupdate -radix unsigned /pm_cache_test/DUT/group
add wave -noupdate -radix hexadecimal -childformat {{{/pm_cache_test/DUT/tag_mem[0]} -radix hexadecimal} {{/pm_cache_test/DUT/tag_mem[1]} -radix hexadecimal}} -expand -subitemconfig {{/pm_cache_test/DUT/tag_mem[0]} {-height 15 -radix hexadecimal} {/pm_cache_test/DUT/tag_mem[1]} {-height 15 -radix hexadecimal}} /pm_cache_test/DUT/tag_mem
add wave -noupdate /pm_cache_test/DUT/valid
TreeUpdate [SetDefaultTree]
WaveRestoreCursors {{Cursor 1} {1060000 ps} 0}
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
WaveRestoreZoom {1784843 ps} {2233978 ps}
