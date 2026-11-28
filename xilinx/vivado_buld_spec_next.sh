#!/bin/bash

. /tools/Xilinx/Vivado/2023.1/.settings64-Vivado.sh

for issue in issue4 issue5
do
    for machine in micro master
    do
        dir="bbc_${machine}_spec_next_${issue}"
        echo Building ${dir}
        cd ${dir}
        vivado -mode batch -source build.tcl >& build.log 2>&1
        tail -10 build.log
        ls -l ${dir}.runs/impl_1/*.bit
        cd ..
    done
done
