#!/bin/bash

PATH=/opt/Xilinx/14.7/ISE_DS/ISE/bin/lin64:$PATH

UPDATEMEM=$(which updatemem)
if [[ -z "$UPDATEMEM" ]]; then
    UPDATEMEM=/tools/Xilinx/Vivado/2023.1/bin/updatemem
fi

# Lookup the last commit ID
GITVERSION="$(git rev-parse --short HEAD)"

# Check if any uncommitted changes in tracked files
if [ -n "$(git status --untracked-files=no --porcelain)" ]; then
  GITVERSION="${GITVERSION}?"
fi

BUILD=$(date +"%Y%m%d_%H%M")
#BUILD=dev

# ====================================================
# Compile Config Firmware
# ====================================================

function common_settings {
cat > $1 <<EOF
; =====================================
; General settings
; =====================================

; DSub Video Format
;     0 = RGB SCART (720x576i50)
;     1 = VGA (720x576p50)
;
; default is inherited from config.ini (the scandoubler setting)

; video = 1

; HDMI Audio
;     0=off
;     1=on
;
; default is inherited from config.ini

; hdmi_audio = 1

; HDMI Aspect Ratio
;     0=auto
;     1=4:3
;     2=16:9

hdmi_aspect = 0

; ICE Debugger (via UART on Joystick2)
;     0=off
;     1=on

debug = 0

; PS/2 Mode
;    0=keyboard
;    1=mouse
;
; default is inherited from config.ini

; ps2_mode = 0

; Default mixer volume
;     00-14 (hex)

volume = 10

; SD card slot to use for MMFS/MMFS2 files
;     0=external
;     1=internal

sdcard = 0

; Show BeebFPGA Splash Screen
;     0=off
;    >0=on (value = duration in 100ms units)

splash = 14 ; hex!

; Whether to check the ROM crcs
;     0=no
;     1=yes
;

romcheck = 1

EOF
}

function modelb_settings {
cat >> $1 <<EOF
; =====================================
; BBC Model B specific settings
; =====================================

; Co Processor selection
;     0=disabled
;     1=internal
;     2=external

copro = 0

; Keyboard DIP settings
; See p246 of Advanced User Guide

keydip = 00

; ROM CRCs, for checking during boot

crc00 = 0000
crc01 = 0000
crc02 = bf0c
crc03 = 0000
crc04 = 5cbf
crc06 = 0000
crc07 = f2f3
EOF
echo "crc08 = $2" >> $1
cat >> $1 <<EOF
crc09 = 0000
crc0A = 0000
crc0B = 0000
crc0C = 0000
crc0D = 0000
crc0E = 36b8
crc0F = 4274

EOF
}

function master_settings {
cat >> $1 <<EOF
; =====================================
; BBC Master specific settings
; =====================================

; CMOS RAM Settings
; See http://beebwiki.mdfs.net/CMOS_configuration_RAM_allocation

; cmos0f bit 0 is 0:NOTUBE 1:TUBE
; cmos10 bit 2 is 0:INTUBE 1:EXTUBE

cmos05 = C9 ; Default Filing System / Language
cmos06 = FF ; ROM frugal bits (*INSERT/*UNPLUG)
cmos07 = FF ; ROM frugal bits (*INSERT/*UNPLUG)
cmos08 = 00 ; Edit startup settings
cmos09 = 00 ; reserved for telecommunications applications
cmos0A = F7 ; VDU mode and *TV settings
cmos0B = 63 ; ADFS startup options, keyboard settings, floppy params
cmos0C = 20 ; Keyboard auto-repeat delay
cmos0D = 08 ; Keyboard auto-repeat rate
cmos0E = 0A ; Printer ignore character
cmos0F = 2C ; Default printer type, serial baud rate, ignore status and TUBE select
cmos10 = 84 ; Default serial data format, auto boot option, int/ext TUBE, bell amplitude

; ROM CRCs, for checking during boot

crc00 = 0000
crc01 = 0000
crc02 = bf0c
crc03 = 81db
crc04 = 9402
crc06 = 0000
crc07 = f2f3
crc08 = c433
EOF
echo "crc09 = $2" >> $1
cat >> $1 <<EOF
crc0A = e7c4
crc0B = b5b6
crc0C = 61d7
crc0D = b279
crc0E = 7621
crc0F = 64af

EOF
}


function modelb_config {
echo "name=Acorn BBC Model B $2" > $1
cat >> $1 <<EOF

; Beeb ROM Slots 0-15 map to Spec Next Pages 0-15
resource=blank.rom,0
resource=blank.rom,1
resource=vnula.rom,2
resource=blank.rom,3
resource=os12.rom,4
resource=blank.rom,5
resource=blank.rom,6
resource=tube120.rom,7
resource=SWMMFS.rom,8
resource=blank.rom,9
resource=blank.rom,10
resource=blank.rom,11
resource=blank.rom,12
resource=blank.rom,13
resource=rammas6.rom,14
resource=basic2.rom,15

; Beeb Config at the start
resource=beeb.cfg,5

; Spec Next Config and the end (0x3F00)
config=5,16128
EOF
}


function master_config {
echo "name=Acorn BBC Master $2" > $1
cat >> $1 <<EOF

; Beeb ROM Slots 0-15 map to Spec Next Pages 0-15
resource=blank.rom,0
resource=blank.rom,1
resource=vnula.rom,2
resource=owl.rom,3
resource=mos.rom,4
resource=blank.rom,5
resource=blank.rom,6
resource=tube120.rom,7
resource=dfs.rom,8
resource=MAMMFS.rom,9
resource=viewsht.rom,10
resource=edit.rom,11
resource=basic4.rom,12
resource=adfs.rom,13
resource=view.rom,14
resource=terminal.rom,15

; Beeb Config at the start
resource=beeb.cfg,5

; Spec Next Config and the end (0x3F00)
config=5,16128
EOF
}

NAME=beeb_fpga_spec_next_${BUILD}

DIR=releases/$NAME

echo "Release name: $NAME"

rm -rf $DIR
mkdir -p $DIR

for MMFS in MMFS MMFS2
do

MMFS_BBCB_CRC=`crc16 roms/bbcb/${MMFS}/M/SWMMFS.rom`
MMFS_M128_CRC=`crc16 roms/m128/${MMFS}/M/MAMMFS.rom`

echo "CRC for $MMFS for BBC B is $MMFS_BBCB_CRC"
echo "CRC for $MMFS for Master 128 is $MMFS_M128_CRC"



# ====================================================
# Compile Config Firmware
# ====================================================

pushd firmware

echo EQUB \"Version: $BUILD $GITVERSION\" > version.asm
beebasm -v -i config.asm -o config.rom
od -An -tx1 -w16 -v config.rom > config.mem
popd

# ====================================================
# Acorn BBC Model B
# ====================================================

MODEL=bbcmodelb

MACH=${MODEL}_${MMFS}

mkdir -p $DIR/machines/${MACH}

cp images/${MODEL}/core.nxi $DIR/machines/${MACH}

for i in os12 basic2 ram_master_v6 ${MMFS}/M/SWMMFS vnula
do
    cp roms/bbcb/$i.rom $DIR/machines/${MACH}
done
cp roms/tube/tube120.rom $DIR/machines/${MACH}

# Add a blank rom
dd if=/dev/zero of=$DIR/machines/${MACH}/blank.rom bs=1024 count=16

# Rename to keep filenames sensible
mv $DIR/machines/${MACH}/ram_master_v6.rom $DIR/machines/${MACH}/rammas6.rom

common_settings $DIR/machines/${MACH}/beeb.cfg
modelb_settings $DIR/machines/${MACH}/beeb.cfg $MMFS_BBCB_CRC

modelb_config $DIR/machines/${MACH}/core.cfg ${MMFS}

# Issue 2 Model B Core

data2mem -bm xilinx/spec_next_config_modelb_bd.bmm -bd firmware/config.mem -bt xilinx/working/bbc_micro_spec_next/bbc_micro_spec_next.bit -o b $DIR/machines/${MACH}/core.bit

# Issue 4 Model B Core

IMPLDIR=xilinx/bbc_micro_spec_next_issue4/bbc_micro_spec_next_issue4.runs/impl_1/

echo "@00000000" > tmp.mem
cat firmware/config.mem >> tmp.mem

${UPDATEMEM} -debug -force -meminfo ${IMPLDIR}/config_rom.mmi -data tmp.mem --bit ${IMPLDIR}/bbc_micro_spec_next_issue4.bit --proc dummy --out $DIR/machines/${MACH}/core2.bit

# Issue 5 Model B Core

IMPLDIR=xilinx/bbc_micro_spec_next_issue5/bbc_micro_spec_next_issue5.runs/impl_1/

echo "@00000000" > tmp.mem
cat firmware/config.mem >> tmp.mem

${UPDATEMEM} -debug -force -meminfo ${IMPLDIR}/config_rom.mmi -data tmp.mem --bit ${IMPLDIR}/bbc_micro_spec_next_issue5.bit --proc dummy --out $DIR/machines/${MACH}/core3.bit

rm -f tmp.mem updatemem*.log updatemem*.jou

# Patch the MMFS2 UserId to make the bitstream name distinct from the MMFS version
if [[ "${MMFS}" == "MMFS2" ]]; then
    for CORE in core core2 core3
    do
        perl -pi -e "s/19811201/19811202/" $DIR/machines/${MACH}/${CORE}.bit
    done
fi

# ====================================================
# Acorn BBC Master
# ====================================================

MODEL=bbcmaster

MACH=${MODEL}_${MMFS}

mkdir -p $DIR/machines/${MACH}

cp images/${MODEL}/core.nxi $DIR/machines/${MACH}

for i in adfs basic4 dfs edit ${MMFS}/M/MAMMFS mos owl terminal view viewsht vnula
do
    cp roms/m128/$i.rom $DIR/machines/${MACH}
done
cp roms/tube/tube120.rom $DIR/machines/${MACH}

# Add a blank rom
dd if=/dev/zero of=$DIR/machines/${MACH}/blank.rom bs=1024 count=16

common_settings $DIR/machines/${MACH}/beeb.cfg
master_settings $DIR/machines/${MACH}/beeb.cfg $MMFS_M128_CRC

master_config $DIR/machines/${MACH}/core.cfg ${MMFS}

# Issue 2 Master Core

data2mem -bm xilinx/spec_next_config_master_bd.bmm -bd firmware/config.mem -bt xilinx/working/bbc_master_spec_next/bbc_micro_spec_next.bit -o b $DIR/machines/${MACH}/core.bit

# Issue 4 Master Core

IMPLDIR=xilinx/bbc_master_spec_next_issue4/bbc_master_spec_next_issue4.runs/impl_1/

echo "@00000000" > tmp.mem
cat firmware/config.mem >> tmp.mem

${UPDATEMEM} -debug -force -meminfo ${IMPLDIR}/config_rom.mmi -data tmp.mem --bit ${IMPLDIR}/bbc_micro_spec_next_issue4.bit --proc dummy --out $DIR/machines/${MACH}/core2.bit

# Issue 5 Master Core

IMPLDIR=xilinx/bbc_master_spec_next_issue5/bbc_master_spec_next_issue5.runs/impl_1/

echo "@00000000" > tmp.mem
cat firmware/config.mem >> tmp.mem

${UPDATEMEM} -debug -force -meminfo ${IMPLDIR}/config_rom.mmi -data tmp.mem --bit ${IMPLDIR}/bbc_micro_spec_next_issue5.bit --proc dummy --out $DIR/machines/${MACH}/core3.bit

rm -f tmp.mem updatemem*.log updatemem*.jou

# Patch the MMFS2 UserId to make the bitstream name distinct from the MMFS version
if [[ "${MMFS}" == "MMFS2" ]]; then
    for CORE in core core2 core3
    do
        perl -pi -e "s/19860201/19860202/" $DIR/machines/${MACH}/${CORE}.bit
    done
fi

# ====================================================
# Zip
# ====================================================

pushd $DIR

zip -qr ../$NAME.zip .

popd

unzip -l $DIR.zip

done
