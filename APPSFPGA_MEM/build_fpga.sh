#!/bin/bash
# =============================================================================
# DMD FPGA Synthesis Script
# =============================================================================
# Usage: ./build_fpga.sh [clean|synth|full]
#   clean - Clean build artifacts
#   synth - Run synthesis only
#   full  - Full build (default)
# =============================================================================

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Configuration
PROJECT_NAME="appsfpga"
FPGA_PART="xc5vlx50-1-ff1153"
TOP_MODULE="appsfpga"

# Directories (relative to script location)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="$SCRIPT_DIR"

# Source ISE environment
if [ -f "/opt/Xilinx/14.7/ISE_DS/settings64.sh" ]; then
    source /opt/Xilinx/14.7/ISE_DS/settings64.sh
else
    echo -e "${RED}Error: ISE environment not found!${NC}"
    echo "Please install ISE 14.7 or source settings manually:"
    echo "  source /opt/Xilinx/14.7/ISE_DS/settings64.sh"
    exit 1
fi

# Parse arguments
MODE="${1:-full}"

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}DMD FPGA Build Script${NC}"
echo -e "${GREEN}========================================${NC}"
echo -e "${BLUE}Project: ${PROJECT_NAME}${NC}"
echo -e "${BLUE}FPGA:    ${FPGA_PART}${NC}"
echo -e "${BLUE}Mode:    ${MODE}${NC}"
echo ""

cd "$WORK_DIR"

# Clean function
clean() {
    echo -e "${YELLOW}[CLEAN] Removing build artifacts...${NC}"
    rm -rf xst/ _xmsgs/ isim/ *.ncd *.ngc *.ngd *.pcf *.syr *.twr *.bld *.mrp *.map *.par *.unroutes *.xml *.bit
    rm -rf *_map.ncd *_ngdbuild.ngd
    echo -e "${GREEN}[CLEAN] Done${NC}"
}

# Synthesis function
synthesis() {
    echo -e "${YELLOW}[SYNTH] Running XST synthesis...${NC}"
    mkdir -p xst/projnav.tmp
    
    xst -ifn ${PROJECT_NAME}.xst -ofn ${PROJECT_NAME}.syr
    
    if [ $? -ne 0 ]; then
        echo -e "${RED}[SYNTH] Synthesis failed!${NC}"
        exit 1
    fi
    echo -e "${GREEN}[SYNTH] Synthesis complete${NC}"
}

# Translate function (NGDBuild)
translate() {
    echo -e "${YELLOW}[TRANSLATE] Running NGDBuild...${NC}"
    
    # Collect UCF files
    UCF_OPTS=""
    for ucf in src/rtl/*.ucf; do
        if [ -f "$ucf" ]; then
            UCF_OPTS="$UCF_OPTS -uc $ucf"
        fi
    done
    
    ngdbuild -p ${FPGA_PART} $UCF_OPTS ${PROJECT_NAME}.ngc ${PROJECT_NAME}.ngd
    
    if [ $? -ne 0 ]; then
        echo -e "${RED}[TRANSLATE] NGDBuild failed!${NC}"
        exit 1
    fi
    echo -e "${GREEN}[TRANSLATE] NGDBuild complete${NC}"
}

# Map function
map_fpga() {
    echo -e "${YELLOW}[MAP] Running MAP...${NC}"
    
    map -p ${FPGA_PART} -o ${PROJECT_NAME}_map.ncd ${PROJECT_NAME}.ngd ${PROJECT_NAME}.pcf
    
    if [ $? -ne 0 ]; then
        echo -e "${RED}[MAP] MAP failed!${NC}"
        exit 1
    fi
    echo -e "${GREEN}[MAP] MAP complete${NC}"
}

# Place & Route function
par() {
    echo -e "${YELLOW}[PAR] Running Place & Route...${NC}"
    
    par -w ${PROJECT_NAME}_map.ncd ${PROJECT_NAME}.ncd ${PROJECT_NAME}.pcf
    
    if [ $? -ne 0 ]; then
        echo -e "${RED}[PAR] PAR failed!${NC}"
        exit 1
    fi
    echo -e "${GREEN}[PAR] PAR complete${NC}"
}

# Timing Analysis
timing() {
    echo -e "${YELLOW}[TIMING] Running Timing Analysis...${NC}"
    
    trce -v 3 ${PROJECT_NAME}.ncd ${PROJECT_NAME}.pcf -o ${PROJECT_NAME}.twr
    
    if [ $? -ne 0 ]; then
        echo -e "${YELLOW}[TIMING] Timing analysis completed with warnings${NC}"
    else
        echo -e "${GREEN}[TIMING] Timing analysis passed${NC}"
    fi
}

# Bitstream generation
bitgen() {
    echo -e "${YELLOW}[BITGEN] Generating bitstream...${NC}"
    
    bitgen -w -g Binary:Yes ${PROJECT_NAME}.ncd ${PROJECT_NAME}
    
    if [ $? -ne 0 ]; then
        echo -e "${RED}[BITGEN] Bitgen failed!${NC}"
        exit 1
    fi
    echo -e "${GREEN}[BITGEN] Bitstream generated:${NC}"
    echo -e "  ${PROJECT_NAME}.bit (JTAG programming)"
    echo -e "  ${PROJECT_NAME}.bin (DMA/USB loading)"
}

# Main execution
case "$MODE" in
    clean)
        clean
        ;;
    synth)
        synthesis
        ;;
    full)
        clean
        synthesis
        translate
        map_fpga
        par
        timing
        bitgen
        ;;
    *)
        echo -e "${RED}Unknown mode: $MODE${NC}"
        echo "Usage: $0 [clean|synth|full]"
        exit 1
        ;;
esac

echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Build Complete!${NC}"
echo -e "${GREEN}========================================${NC}"

if [ "$MODE" = "full" ]; then
    echo -e "${BLUE}Output files:${NC}"
    ls -la ${PROJECT_NAME}.bit ${PROJECT_NAME}.bin ${PROJECT_NAME}.twr 2>/dev/null || true
fi
