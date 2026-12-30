#!/bin/bash
# =============================================================================
# ISE 14.7 Installation Script for WSL2
# =============================================================================
# Usage: ./install_ise.sh /mnt/c/Users/wlsgu/Downloads/Xilinx_ISE_DS_Lin_14.7_1015_1.tar
# =============================================================================

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}ISE 14.7 Installation Script for WSL2${NC}"
echo -e "${GREEN}========================================${NC}"

# Check arguments
if [ -z "$1" ]; then
    echo -e "${YELLOW}Usage: $0 <path-to-ise-tarball>${NC}"
    echo "Example: $0 /mnt/c/Users/wlsgu/Downloads/Xilinx_ISE_DS_Lin_14.7_1015_1.tar"
    exit 1
fi

TARBALL="$1"
INSTALL_DIR="/opt/Xilinx/14.7"

# Check if tarball exists
if [ ! -f "$TARBALL" ]; then
    echo -e "${RED}Error: File not found: $TARBALL${NC}"
    exit 1
fi

echo -e "${GREEN}[1/5] Extracting ISE 14.7...${NC}"
echo "This may take 10-20 minutes..."

# Create temp directory
TEMP_DIR=$(mktemp -d)
cd "$TEMP_DIR"

# Extract tarball
tar -xf "$TARBALL" --checkpoint=.1000
echo ""

# Find the extracted directory
EXTRACTED_DIR=$(find . -maxdepth 1 -type d -name "Xilinx_ISE_DS_Lin*" | head -1)
if [ -z "$EXTRACTED_DIR" ]; then
    echo -e "${RED}Error: Could not find extracted directory${NC}"
    exit 1
fi

echo -e "${GREEN}[2/5] Running installer...${NC}"
cd "$EXTRACTED_DIR"

# Create response file for silent install
cat > install_options.txt << EOF
# Silent install options
INSTALL_DIR=$INSTALL_DIR
INSTALL_DESIGN_SUITE=1
INSTALL_EDK=0
INSTALL_DSP=0
INSTALL_SYSTEM_EDITION=0
INSTALL_WEBPACK=1
EOF

# Run installer in batch mode
export DISPLAY=""
./xsetup -b -a << 'INSTALLINPUT'
Y
1
INSTALLINPUT

echo -e "${GREEN}[3/5] Setting up environment...${NC}"

# Create settings file
cat > /opt/Xilinx/14.7/ISE_DS/settings64.sh << 'EOF'
# Xilinx ISE 14.7 Environment
export XILINX_ISE=/opt/Xilinx/14.7/ISE_DS/ISE
export XILINX_EDK=/opt/Xilinx/14.7/ISE_DS/EDK
export XILINX_DSP=/opt/Xilinx/14.7/ISE_DS/DSP
export XILINX_PLANAHEAD=/opt/Xilinx/14.7/ISE_DS/PlanAhead
export PATH=$XILINX_ISE/bin/lin64:$XILINX_EDK/bin/lin64:$XILINX_DSP/bin/lin64:$PATH
export LD_LIBRARY_PATH=$XILINX_ISE/lib/lin64:$LD_LIBRARY_PATH
EOF

chmod +x /opt/Xilinx/14.7/ISE_DS/settings64.sh

echo -e "${GREEN}[4/5] Creating symlink for compatibility...${NC}"
# Create symlink for 64-bit libs
if [ -d "/opt/Xilinx/14.7/ISE_DS/ISE/lib/lin64" ]; then
    cd /opt/Xilinx/14.7/ISE_DS/ISE/lib/lin64
    # Fix libstdc++ linking issue
    if [ -f "libstdc++.so.6" ]; then
        mv libstdc++.so.6 libstdc++.so.6.bak 2>/dev/null || true
    fi
fi

echo -e "${GREEN}[5/5] Cleaning up...${NC}"
cd /
rm -rf "$TEMP_DIR"

echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}ISE 14.7 Installation Complete!${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""
echo "To use ISE, run:"
echo "  source /opt/Xilinx/14.7/ISE_DS/settings64.sh"
echo ""
echo "For synthesis, use the build script:"
echo "  ./build_fpga.sh"
echo ""
