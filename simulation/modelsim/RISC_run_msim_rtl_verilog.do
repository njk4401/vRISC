transcript on
if {[file exists rtl_work]} {
	vdel -lib rtl_work -all
}
vlib rtl_work
vmap work rtl_work

vlog -vlog01compat -work work +incdir+//wsl.localhost/archlinux/root/riscs/vRISC/src {//wsl.localhost/archlinux/root/riscs/vRISC/src/pm_cache.v}
vlog -vlog01compat -work work +incdir+//wsl.localhost/archlinux/root/riscs/vRISC/src {//wsl.localhost/archlinux/root/riscs/vRISC/src/dm_cache.v}
vlog -vlog01compat -work work +incdir+//wsl.localhost/archlinux/root/riscs/vRISC/src {//wsl.localhost/archlinux/root/riscs/vRISC/src/bp.v}
vlog -vlog01compat -work work +incdir+//wsl.localhost/archlinux/root/riscs/vRISC/qip {//wsl.localhost/archlinux/root/riscs/vRISC/qip/mul16.v}
vlog -vlog01compat -work work +incdir+//wsl.localhost/archlinux/root/riscs/vRISC/qip {//wsl.localhost/archlinux/root/riscs/vRISC/qip/div16.v}
vlog -vlog01compat -work work +incdir+//wsl.localhost/archlinux/root/riscs/vRISC/qip {//wsl.localhost/archlinux/root/riscs/vRISC/qip/ram7.v}
vlog -vlog01compat -work work +incdir+//wsl.localhost/archlinux/root/riscs/vRISC/qip {//wsl.localhost/archlinux/root/riscs/vRISC/qip/ram16.v}
vlog -vlog01compat -work work +incdir+//wsl.localhost/archlinux/root/riscs/vRISC/qip {//wsl.localhost/archlinux/root/riscs/vRISC/qip/rom16.v}
vlog -vlog01compat -work work +incdir+//wsl.localhost/archlinux/root/riscs/vRISC/db {//wsl.localhost/archlinux/root/riscs/vRISC/db/mult_71n.v}
vlog -vlog01compat -work work +incdir+//wsl.localhost/archlinux/root/riscs/vRISC/src {//wsl.localhost/archlinux/root/riscs/vRISC/src/risc.v}
vlog -vlog01compat -work work +incdir+//wsl.localhost/archlinux/root/riscs/vRISC/src {//wsl.localhost/archlinux/root/riscs/vRISC/iw2ascii.v}

vlog -vlog01compat -work work +incdir+//wsl.localhost/archlinux/root/riscs/vRISC/src/tb {//wsl.localhost/archlinux/root/riscs/vRISC/src/tb/risc_tb.v}

vsim -t 1ps -L altera_ver -L lpm_ver -L sgate_ver -L altera_mf_ver -L altera_lnsim_ver -L cyclonev_ver -L cyclonev_hssi_ver -L cyclonev_pcie_hip_ver -L rtl_work -L work -voptargs="+acc"  risc_tb

delete wave *
do risc.do
view structure
view signals
run -all
