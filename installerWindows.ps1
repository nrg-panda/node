# ========================================
# Cygnus Node Windows Installer (PowerShell)
# ========================================

$ErrorActionPreference = "Stop"

# ----------------------
# CONFIG
# ----------------------
$CYGNUS_DATADIR = "$env:USERPROFILE\cygnus_data"
$INSTALL_DIR = "C:\Program Files\Cygnus"
$WORKDIR = Join-Path $env:TEMP "cygnus_build"

# Create directories
if (!(Test-Path $INSTALL_DIR)) {
    New-Item -ItemType Directory -Path $INSTALL_DIR -Force | Out-Null
}

# ----------------------
# Check prerequisites
# ----------------------
Write-Host "Checking prerequisites..." -ForegroundColor Yellow

$prereqs = @("git", "go", "openssl")
foreach ($cmd in $prereqs) {
    if (!(Get-Command $cmd -ErrorAction SilentlyContinue)) {
        Write-Host "ERROR: $cmd is not installed. Please install it first." -ForegroundColor Red
        exit 1
    }
}

Write-Host "All prerequisites found" -ForegroundColor Green

# ----------------------
# Build from LOCAL source
# ----------------------
Write-Host "==> Using local Cygnus core source code..." -ForegroundColor Yellow

# Use local core directory (no version dependency)
$LOCAL_SRC_DIR = ".\core"
if (!(Test-Path $LOCAL_SRC_DIR)) {
    Write-Host "ERROR: Local source directory '$LOCAL_SRC_DIR' not found!" -ForegroundColor Red
    Write-Host "Please make sure the core folder is in the same directory as this script" -ForegroundColor Yellow
    exit 1
}

Write-Host "==> Building geth.exe from local source..." -ForegroundColor Yellow

# Go to the source folder and compile
Push-Location $LOCAL_SRC_DIR
go build -o "$INSTALL_DIR\geth.exe" ./cmd/geth
Pop-Location

# Check that the binary has been created
if (Test-Path "$INSTALL_DIR\geth.exe") {
    Write-Host "✅ Geth built successfully!" -ForegroundColor Green
} else {
    Write-Host "ERROR: Build failed!" -ForegroundColor Red
    exit 1
}

# ----------------------
# Init Chain
# ----------------------
Write-Host "Initializing Cygnus chain..." -ForegroundColor Yellow

if (!(Test-Path $CYGNUS_DATADIR)) { 
    New-Item -ItemType Directory -Path $CYGNUS_DATADIR -Force | Out-Null 
}

# Copy genesis.json
if (Test-Path ".\genesis.json") {
    Copy-Item ".\genesis.json" "$CYGNUS_DATADIR\genesis.json" -Force
    Write-Host "Using local genesis.json" -ForegroundColor Green
}
else {
    Write-Host "ERROR: genesis.json not found in current directory" -ForegroundColor Red
    exit 1
}

# Initialize blockchain
if (!(Test-Path "$CYGNUS_DATADIR\geth\chaindata")) {
    Write-Host "Initializing blockchain..."
    & "$INSTALL_DIR\geth.exe" --datadir "$CYGNUS_DATADIR" init "$CYGNUS_DATADIR\genesis.json"
    if ($LASTEXITCODE -ne 0) {
        Write-Host "ERROR: Failed to initialize blockchain" -ForegroundColor Red
        exit 1
    }
}
else {
    Write-Host "Blockchain already initialized" -ForegroundColor Green
}

# ----------------------
# Static Nodekey
# ----------------------
$NodekeyFile = "$CYGNUS_DATADIR\geth\nodekey"
if (!(Test-Path $NodekeyFile)) {
    Write-Host "Generating static nodekey..."
    if (!(Test-Path "$CYGNUS_DATADIR\geth")) {
        New-Item -ItemType Directory -Path "$CYGNUS_DATADIR\geth" -Force | Out-Null
    }
    # Generate random 32-byte hex string using openssl
    openssl rand -hex 32 | Out-File -Encoding ASCII $NodekeyFile
    Write-Host "Nodekey generated: $NodekeyFile" -ForegroundColor Green
}
else {
    Write-Host "Static nodekey already exists: $NodekeyFile" -ForegroundColor Green
}

# ----------------------
# Create startup script
# ----------------------
Write-Host "Creating startup script..." -ForegroundColor Yellow

$WRAPPER = @"
@echo off
echo Starting Cygnus Node...
echo Data directory: $CYGNUS_DATADIR
echo.
"$INSTALL_DIR\geth.exe" --datadir "$CYGNUS_DATADIR" --http --http.addr 127.0.0.1 --http.port 8545 --http.api eth,net,web3,personal,admin
pause
"@

Set-Content "$INSTALL_DIR\cygnusd.bat" $WRAPPER -Encoding ASCII
Write-Host "Startup script created: $INSTALL_DIR\cygnusd.bat" -ForegroundColor Green

# ----------------------
# Final instructions
# ----------------------
Write-Host "=== INSTALLATION COMPLETE ===" -ForegroundColor Green
Write-Host "Data directory: $CYGNUS_DATADIR" -ForegroundColor Yellow
Write-Host "Geth binary: $INSTALL_DIR\geth.exe" -ForegroundColor Yellow
Write-Host "Start script: $INSTALL_DIR\cygnusd.bat" -ForegroundColor Yellow
Write-Host "To start the node manually, run:" -ForegroundColor White
Write-Host "  $INSTALL_DIR\cygnusd.bat" -ForegroundColor Cyan
Write-Host "To attach to console:" -ForegroundColor White
Write-Host "  $INSTALL_DIR\geth.exe attach $CYGNUS_DATADIR\geth.ipc" -ForegroundColor Cyan

Write-Host "Cygnus node installation completed successfully!" -ForegroundColor Green