<#
.SYNOPSIS
    Game says "Secure Boot is not enabled" or needs TPM 2.0? Finds out why, in plain English.

.DESCRIPTION
    Check-SecureBoot looks at the settings that games such as Battlefield 6,
    Call of Duty and Valorant check before they start:

      - Boot mode: UEFI or old Legacy (CSM)
      - System disk: GPT or MBR
      - Secure Boot: on or off
      - TPM 2.0: found or not
      - Windows version

    Then it tells you which one is the problem and what to change.

    It is read-only: it changes nothing and sends nothing over the internet.
    It works without administrator rights. Run it as administrator to also
    see the TPM status in detail and the 2023 Secure Boot certificate.

.PARAMETER AsObject
    Return the findings as an object instead of printing them.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\Check-SecureBoot.ps1

.NOTES
    Made by 30 Second PC Tips. MIT License.
    Microsoft and Windows are trademarks of Microsoft. Game names belong to their owners.
    Not affiliated with Microsoft or any game publisher.
#>

[CmdletBinding()]
param(
    [switch]$AsObject
)

$ErrorActionPreference = 'Stop'

function Get-RegValue {
    param([string]$Path, [string]$Name)
    try { return (Get-ItemProperty -Path $Path -Name $Name -ErrorAction Stop).$Name }
    catch { return $null }
}

$isAdmin = $false
try {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $isAdmin = ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
catch { $isAdmin = $false }

# ---- Windows version -------------------------------------------------------

$cv = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$build = [int](Get-RegValue $cv 'CurrentBuildNumber')
$displayVersion = [string](Get-RegValue $cv 'DisplayVersion')
$windowsName = $(if ($build -ge 22000) { 'Windows 11' } elseif ($build -ge 10240) { 'Windows 10' } else { 'Older Windows' })
$windowsText = ($windowsName + ' ' + $displayVersion).Trim()

# ---- Boot mode (UEFI or Legacy) --------------------------------------------

$bootMode = 'Unknown'
$fw = Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control' 'PEFirmwareType'
if ($fw -eq 2) { $bootMode = 'UEFI' }
elseif ($fw -eq 1) { $bootMode = 'Legacy' }
elseif ($env:firmware_type) { $bootMode = $(if ($env:firmware_type -match 'UEFI') { 'UEFI' } else { 'Legacy' }) }

# ---- Secure Boot -----------------------------------------------------------

$secureBoot = 'Unknown'
$sb = Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' 'UEFISecureBootEnabled'
if ($sb -eq 1) { $secureBoot = 'On' }
elseif ($sb -eq 0) { $secureBoot = 'Off' }
elseif ($bootMode -eq 'Legacy') { $secureBoot = 'Not possible in Legacy mode' }
if ($isAdmin -and $bootMode -eq 'UEFI') {
    try { $secureBoot = $(if (Confirm-SecureBootUEFI) { 'On' } else { 'Off' }) } catch { }
}

# ---- System disk (GPT or MBR) ----------------------------------------------

$diskStyle = 'Unknown'
try {
    $sysLetter = $env:SystemDrive.TrimEnd(':')
    $disk = Get-Partition -DriveLetter $sysLetter -ErrorAction Stop | Get-Disk -ErrorAction Stop
    $diskStyle = [string]$disk.PartitionStyle
}
catch {
    # Windows can only start from a GPT disk in UEFI mode, and from an MBR disk in Legacy mode.
    if ($bootMode -eq 'UEFI') { $diskStyle = 'GPT' }
    elseif ($bootMode -eq 'Legacy') { $diskStyle = 'MBR (most likely)' }
}

# ---- TPM -------------------------------------------------------------------

$tpm = 'Not found'
$tpmVersion = ''
try {
    $dev = @(Get-PnpDevice -Class SecurityDevices -ErrorAction Stop | Where-Object { $_.FriendlyName -match 'Trusted Platform Module' })
    if ($dev.Count -gt 0) {
        $d = $dev | Select-Object -First 1
        if ($d.FriendlyName -match '(\d\.\d)') { $tpmVersion = $Matches[1] }
        $tpm = $(if ($d.Status -eq 'OK') { 'Found' } else { 'Found, but has a problem' })
    }
}
catch {
    try {
        $dev = @(Get-CimInstance -ClassName Win32_PnPEntity -Filter "PNPClass='SecurityDevices'" | Where-Object { $_.Name -match 'Trusted Platform Module' })
        if ($dev.Count -gt 0) {
            if ($dev[0].Name -match '(\d\.\d)') { $tpmVersion = $Matches[1] }
            $tpm = 'Found'
        }
    }
    catch { $tpm = 'Unknown' }
}
$tpmReady = $null
if ($isAdmin) {
    try { $t = Get-Tpm; $tpmReady = [bool]($t.TpmPresent -and $t.TpmReady) } catch { }
}
$tpmOk = ($tpm -eq 'Found' -and $tpmVersion -eq '2.0' -and $tpmReady -ne $false)

# ---- Memory integrity (some anti-cheats look at it) ------------------------

$memoryIntegrity = 'Unknown'
try {
    $dg = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName Win32_DeviceGuard -ErrorAction Stop
    $memoryIntegrity = $(if (@($dg.SecurityServicesRunning) -contains 2) { 'On' } else { 'Off' })
}
catch { }

# ---- 2023 Secure Boot certificate (needs administrator) --------------------

$cert2023 = 'Run as administrator to check'
if ($isAdmin -and $secureBoot -eq 'On') {
    try {
        $db = [System.Text.Encoding]::ASCII.GetString((Get-SecureBootUEFI -Name db).Bytes)
        $cert2023 = $(if ($db -match 'Windows UEFI CA 2023') { 'Installed' } else { 'Not installed yet' })
    }
    catch { $cert2023 = 'Could not read' }
}

# ---- Work out the problem --------------------------------------------------

$problems = @()
$steps = @()

if ($bootMode -eq 'Legacy') {
    $problems += 'Your PC starts in old Legacy (CSM) mode, so Secure Boot cannot turn on.'
    $steps += 'Back up your files first. Turn off BitLocker if you use it.'
    $steps += 'Convert the system disk from MBR to GPT with Microsoft''s MBR2GPT tool. Open PowerShell as administrator and run:'
    $steps += '    mbr2gpt /validate /allowFullOS'
    $steps += '    mbr2gpt /convert /allowFullOS'
    $steps += 'Only after that, restart into the BIOS. Set Boot Mode to UEFI, turn CSM off, then turn Secure Boot on. (If you turn CSM off while the disk is still MBR, Windows will not start.)'
}
elseif ($secureBoot -eq 'Off') {
    $problems += 'Your PC uses UEFI, so it is ready for Secure Boot. It is just turned off.'
    $steps += 'Restart into the BIOS (usually Del, F2 or F10 while the PC starts).'
    $steps += 'Make sure CSM is off, then set Secure Boot to Enabled.'
    $steps += 'If the BIOS already says Enabled, look for "Restore Factory Keys" or "Install default Secure Boot keys" in the Secure Boot menu, choose it, then save and restart.'
    $steps += 'Run this tool again. Secure Boot should now say On.'
}

if (-not $tpmOk) {
    if ($tpm -eq 'Not found') {
        $problems += 'Windows does not see a TPM. On most PCs it is built in but turned off.'
        $steps += 'In the BIOS, turn on the TPM. It is often called Intel PTT, AMD fTPM, or Security Device Support.'
    }
    elseif ($tpmVersion -and $tpmVersion -ne '2.0') {
        $problems += "Your TPM is version $tpmVersion. Games and Windows 11 need TPM 2.0."
        $steps += 'Check the BIOS for a TPM 2.0 option, or a BIOS update from your PC maker.'
    }
    elseif ($tpmReady -eq $false) {
        $problems += 'A TPM was found, but it is not ready.'
        $steps += 'Open the Windows Security app, then Device security, then Security processor details, and follow what it says.'
    }
    elseif ($tpm -ne 'Found') {
        $problems += 'A TPM was found, but Windows reports a problem with it.'
        $steps += 'Update your BIOS from your PC or motherboard maker, then check again.'
    }
}

$allGood = ($problems.Count -eq 0 -and $secureBoot -eq 'On')
if ($allGood) {
    $problems += 'Secure Boot is on and TPM 2.0 is ready. Your PC passes the usual game checks.'
    $steps += 'If a game still complains, restart the PC fully (not Sleep), update Windows and the game, then try again.'
    $steps += 'Still failing? Update your BIOS, and check the game''s support page for its own anti-cheat steps.'
}
elseif ($problems.Count -eq 0) {
    $problems += 'Secure Boot could not be read on this PC.'
    $steps += 'Press Windows + R, type msinfo32, press Enter, and check "BIOS Mode" and "Secure Boot State".'
}

$result = [pscustomobject]@{
    Windows             = $windowsText
    BootMode            = $bootMode
    SystemDisk          = $diskStyle
    SecureBoot          = $secureBoot
    TPM                 = $(if ($tpmVersion) { "$tpm (version $tpmVersion)" } else { $tpm })
    TpmReady            = $tpmReady
    MemoryIntegrity     = $memoryIntegrity
    SecureBootCert2023  = $cert2023
    RanAsAdministrator  = $isAdmin
    Result              = $(if ($allGood) { 'Ready' } else { 'Needs a change' })
    Problems            = $problems
    WhatToDo            = $steps
}

if ($AsObject) { return $result }

# ---- Print -----------------------------------------------------------------

function Write-Line {
    param([string]$Label, [string]$Value, $Good)
    Write-Host ($Label.PadRight(20) + ': ') -NoNewline
    $color = 'White'
    if ($Good -eq $true) { $color = 'Green' } elseif ($Good -eq $false) { $color = 'Yellow' }
    Write-Host $Value -ForegroundColor $color
}

Write-Host ''
Write-Host 'Secure Boot and TPM check' -ForegroundColor Cyan
Write-Host '-------------------------' -ForegroundColor Cyan
Write-Line 'Windows' $windowsText ($build -ge 19045)
Write-Line 'Boot mode' $bootMode ($bootMode -eq 'UEFI')
Write-Line 'System disk' $diskStyle ($diskStyle -eq 'GPT')
Write-Line 'Secure Boot' $secureBoot ($secureBoot -eq 'On')
Write-Line 'TPM' $result.TPM $tpmOk
Write-Line 'Memory integrity' $memoryIntegrity $null
Write-Line '2023 certificate' $cert2023 $(if ($cert2023 -eq 'Installed') { $true } elseif ($cert2023 -eq 'Not installed yet') { $false } else { $null })
Write-Host ''
Write-Host 'Result' -ForegroundColor Cyan
foreach ($p in $problems) { Write-Host $p -ForegroundColor $(if ($allGood) { 'Green' } else { 'Yellow' }) }
Write-Host ''
Write-Host 'What to do' -ForegroundColor Cyan
$n = 1
foreach ($s in $steps) {
    if ($s.StartsWith('    ')) { Write-Host $s -ForegroundColor White }
    else { Write-Host ("{0}. {1}" -f $n, $s); $n++ }
}
if (-not $isAdmin) {
    Write-Host ''
    Write-Host 'Tip: run PowerShell as administrator to also check the TPM in detail and the 2023 Secure Boot certificate.' -ForegroundColor DarkGray
}
Write-Host ''
