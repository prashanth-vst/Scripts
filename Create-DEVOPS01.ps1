
# ==========================================
# DEVOPS-01 - Hyper-V VM Creation
# Windows 11 Pro
# ==========================================

$ErrorActionPreference = "Stop"

$VMName       = "DEVOPS-01"
$VMRoot       = "C:\HyperV"
$VMPath       = "$VMRoot\$VMName"
$VHDPath      = "$VMPath\Virtual Hard Disks\DEVOPS-01.vhdx"
$SwitchName   = "DevOps-LAN"
$Memory       = 5GB
$DiskSize     = 100GB
$Processors   = 2

Write-Host "`nDEVOPS-01 VM SETUP" -ForegroundColor Cyan

# 1. Request ISO location
$ISOPath = Read-Host "Enter full path of downloaded Ubuntu Server ISO"

if (!(Test-Path $ISOPath)) {
    throw "Ubuntu ISO not found: $ISOPath"
}

# 2. Check existing VM
if (Get-VM -Name $VMName -ErrorAction SilentlyContinue) {
    throw "VM $VMName already exists. No changes made."
}

# 3. Create folder structure
New-Item -ItemType Directory -Path $VMRoot -Force | Out-Null
New-Item -ItemType Directory -Path "$VMPath\Virtual Hard Disks" -Force | Out-Null
New-Item -ItemType Directory -Path "$VMPath\Checkpoints" -Force | Out-Null
New-Item -ItemType Directory -Path "$VMRoot\ISO" -Force | Out-Null
New-Item -ItemType Directory -Path "$VMRoot\Backups" -Force | Out-Null

# 4. Create or reuse external switch
$Switch = Get-VMSwitch -Name $SwitchName -ErrorAction SilentlyContinue

if (!$Switch) {
    Write-Host "`nAvailable physical adapters:" -ForegroundColor Yellow
    Get-NetAdapter -Physical |
        Where-Object Status -eq "Up" |
        Format-Table Name, InterfaceDescription, Status

    $AdapterName = Read-Host "Enter the Ethernet adapter Name shown above"

    $Adapter = Get-NetAdapter -Name $AdapterName -ErrorAction Stop

    if ($Adapter.Status -ne "Up" -or !$Adapter.HardwareInterface) {
        throw "Selected adapter is not an active physical network adapter."
    }

    New-VMSwitch -Name $SwitchName `
        -NetAdapterName $AdapterName `
        -AllowManagementOS $true
}
else {
    Write-Host "Existing DevOps-LAN switch found. Reusing it."
}

# 5. Create Generation 2 VM
New-VM -Name $VMName `
    -Generation 2 `
    -MemoryStartupBytes $Memory `
    -NewVHDPath $VHDPath `
    -NewVHDSizeBytes $DiskSize `
    -Path $VMRoot `
    -SwitchName $SwitchName

# 6. Configure CPU and memory
Set-VMProcessor -VMName $VMName -Count $Processors

Set-VMMemory -VMName $VMName `
    -DynamicMemoryEnabled $false `
    -StartupBytes $Memory

# 7. Disable automatic checkpoints
Set-VM -Name $VMName -AutomaticCheckpointsEnabled $false

# 8. Attach Ubuntu ISO
Add-VMDvdDrive -VMName $VMName -Path $ISOPath

# 9. Configure Secure Boot for Ubuntu
$DVD = Get-VMDvdDrive -VMName $VMName

Set-VMFirmware -VMName $VMName `
    -FirstBootDevice $DVD `
    -EnableSecureBoot On `
    -SecureBootTemplate MicrosoftUEFICertificateAuthority

# 10. Configure checkpoint folder
Set-VM -Name $VMName -SnapshotFileLocation "$VMPath\Checkpoints"

# 11. Display VM configuration
Write-Host "`nVM CREATED SUCCESSFULLY" -ForegroundColor Green

Get-VM -Name $VMName |
    Format-List Name, State, Generation, ProcessorCount, MemoryAssigned

Get-VMHardDiskDrive -VMName $VMName |
    Format-Table Path

Get-VMDvdDrive -VMName $VMName |
    Format-Table Path

# 12. Start VM
Start-VM -Name $VMName

Write-Host "`nDEVOPS-01 is now starting." -ForegroundColor Green
Write-Host "Open Hyper-V Manager and select DEVOPS-01 > Connect."
