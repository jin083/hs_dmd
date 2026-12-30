#!/bin/bash
# =============================================================================
# ISE 14.7 Download Watcher & Auto-Installer
# =============================================================================
# This script waits for ISE tarball download to complete, then installs it
# =============================================================================

DOWNLOAD_DIR="/mnt/c/Users/wlsgu/Downloads"
TARBALL_PATTERN="Xilinx_ISE_DS_Lin_14.7*.tar"
INSTALL_SCRIPT="/mnt/c/Users/wlsgu/project/Git repos/hs_dmd/APPSFPGA_MEM/install_ise.sh"

echo "========================================"
echo "ISE 14.7 Download Watcher"
echo "========================================"
echo ""
echo "Watching: $DOWNLOAD_DIR"
echo "Pattern:  $TARBALL_PATTERN"
echo ""

# Check for tarball
TARBALL=$(find "$DOWNLOAD_DIR" -name "$TARBALL_PATTERN" -type f 2>/dev/null | head -1)

if [ -n "$TARBALL" ]; then
    echo "Found: $TARBALL"
    SIZE=$(stat -c%s "$TARBALL" 2>/dev/null || stat -f%z "$TARBALL" 2>/dev/null)
    SIZE_GB=$((SIZE / 1024 / 1024 / 1024))
    echo "Size:   ${SIZE_GB}GB"
    
    # Check if download is complete (file not growing)
    echo ""
    echo "Checking if download is complete..."
    SIZE1=$(stat -c%s "$TARBALL" 2>/dev/null || stat -f%z "$TARBALL" 2>/dev/null)
    sleep 5
    SIZE2=$(stat -c%s "$TARBALL" 2>/dev/null || stat -f%z "$TARBALL" 2>/dev/null)
    
    if [ "$SIZE1" = "$SIZE2" ]; then
        echo "Download complete!"
        echo ""
        echo "To install, run:"
        echo "  cd \"/mnt/c/Users/wlsgu/project/Git repos/hs_dmd/APPSFPGA_MEM\""
        echo "  ./install_ise.sh \"$TARBALL\""
        echo ""
        read -p "Install now? (y/n) " -n 1 -r
        echo ""
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            "$INSTALL_SCRIPT" "$TARBALL"
        fi
    else
        echo "Download still in progress..."
        echo "Run this script again after download completes."
    fi
else
    echo "No ISE tarball found in Downloads folder."
    echo ""
    echo "Please download from:"
    echo "  https://www.xilinx.com/support/download/index.html/content/xilinx/en/downloadNav/vivado-design-tools/archive-ise.html"
    echo ""
    echo "Required file: Xilinx_ISE_DS_Lin_14.7_1015_1.tar (~5.8GB)"
    echo ""
    echo "After download, run this script again or:"
    echo "  ./install_ise.sh /mnt/c/Users/wlsgu/Downloads/Xilinx_ISE_DS_Lin_14.7_1015_1.tar"
fi
