@echo off
REM =============================================================================
REM DMD FPGA Build Launcher for Windows
REM =============================================================================
REM This script launches the WSL2 build environment and runs FPGA synthesis
REM =============================================================================

echo ========================================
echo DMD FPGA Build Launcher
echo ========================================

REM Get the directory where this script is located
set SCRIPT_DIR=%~dp0

REM Convert Windows path to WSL path
set WSL_PATH=/mnt/c/%SCRIPT_DIR:C:\=%
set WSL_PATH=%WSL_PATH:\=/%
set WSL_PATH=%WSL_PATH: =\ %

REM Run build in WSL
echo Launching WSL2 build...
echo.

wsl -d Ubuntu -- bash -c "cd '%WSL_PATH%' && chmod +x build_fpga.sh && ./build_fpga.sh %1"

if %ERRORLEVEL% EQU 0 (
    echo.
    echo ========================================
    echo Build completed successfully!
    echo ========================================
) else (
    echo.
    echo ========================================
    echo Build FAILED with error code %ERRORLEVEL%
    echo ========================================
)

pause
