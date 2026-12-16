# Realtek RTD1325 quad Cortex-A55 2GB RAM 8GB eMMC HDMI GbE USB2
BOARD_NAME="RTD1325 EVB"
BOARD_VENDOR="realtek"
BOARDFAMILY="realtek-rtd1325"
BOARD_MAINTAINER="AKoo7"
INTRODUCED="2023"
KERNEL_TARGET="current"
KERNEL_TEST_TARGET="current"
DEFAULT_CONSOLE="serial"
SERIALCON="ttyS0:460800"
BOOTCONFIG="none"
BOOT_FDT_FILE="realtek/rtd1325-evb.dtb"
IMAGE_PARTITION_TABLE="gpt"
EXTRAWIFI="no"

# Kernel command line. The vendor LK appends root=, bootconfig and initrd=.
declare -g BOOTIMG_CMDLINE_EXTRA="earlycon=uart8250,mmio32,0x98007800 console=ttyS0,460800 8250.nr_uarts=3 loglevel=7 panic=10"
