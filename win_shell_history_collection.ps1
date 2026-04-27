#Requires -Version 5.1
$ErrorActionPreference = 'SilentlyContinue'

# --- Helper Functions ---

function Get-ConsoleUser {
    # Method 1: WMI ComputerSystem
    try {
        $u = (Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).UserName
        if ($u -and $u -ne '') { return $u.Split('\')[-1] }
    } catch {}

    # Method 2: quser
    try {
        $q = & quser 2>$null
        $line = $q | Where-Object { $_ -match 'Active' } | Select-Object -First 1
        if ($line -match '^\s*>?\s*(\S+)') { return $Matches[1].TrimStart('>') }
    } catch {}

    # Method 3: Explorer process owner
    try {
        $proc  = Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" | Select-Object -First 1
        $owner = $proc | Invoke-CimMethod -MethodName GetOwner
        if ($owner.User) { return $owner.User }
    } catch {}

    throw "Could not determine logged-in console user."
}

function Get-7ZipPath {
    $candidates = @(
        "$env:ProgramFiles\7-Zip\7z.exe",
        "${env:ProgramFiles(x86)}\7-Zip\7z.exe",
        "C:\Program Files\7-Zip\7z.exe",
        "C:\Program Files (x86)\7-Zip\7z.exe"
    )
    foreach ($p in $candidates) {
        if (Test-Path $p) { return $p }
    }
    $inPath = Get-Command 7z -ErrorAction SilentlyContinue
    if ($inPath) { return $inPath.Source }
    return $null
}

# --- Initialization ---

$HostName  = $env:COMPUTERNAME
$Timestamp = [int](New-TimeSpan -Start ([datetime]"1970-01-01T00:00:00Z").ToUniversalTime() `
                                -End   (Get-Date).ToUniversalTime()).TotalSeconds
$OutputDir = "C:\Windows\Temp\${HostName}_shellhistory_${Timestamp}"
New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

# --- Part 1: Known Shell History Paths (all users) ---

$KnownShells = @(
    @{ Name="PowerShell"; SubPath="AppData\Roaming\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt" }
    @{ Name="bash";       SubPath=".bash_history" }
    @{ Name="zsh";        SubPath=".zsh_history" }
)

$AllUsers = Get-ChildItem -Path "C:\Users" -Directory -ErrorAction SilentlyContinue

foreach ($user in $AllUsers) {
    foreach ($shell in $KnownShells) {
        $fullPath = Join-Path $user.FullName $shell.SubPath
        if (-not (Test-Path $fullPath)) { continue }
        $destPath = Join-Path $OutputDir "$($user.Name)\$($shell.Name)"
        New-Item -ItemType Directory -Path $destPath -Force | Out-Null
        Copy-Item -Path $fullPath -Destination $destPath -Force -ErrorAction SilentlyContinue
    }
}

# --- Part 2: WSL Rootfs Scan ---

$WslDistroPattern = 'Ubuntu|Debian|kali|openSUSE|fedora|SUSE|Pengwin|Alpine|CanonicalGroup'

foreach ($user in $AllUsers) {
    $packagesPath = Join-Path $user.FullName "AppData\Local\Packages"
    if (-not (Test-Path $packagesPath)) { continue }

    $distros = Get-ChildItem -Path $packagesPath -Directory -ErrorAction SilentlyContinue |
               Where-Object { $_.Name -match $WslDistroPattern }

    foreach ($distro in $distros) {
        $rootfsHome = Join-Path $distro.FullName "LocalState\rootfs\home"
        if (-not (Test-Path $rootfsHome)) { continue }

        $linuxUsers = Get-ChildItem -Path $rootfsHome -Directory -ErrorAction SilentlyContinue
        foreach ($linuxUser in $linuxUsers) {
            $histPath = Join-Path $linuxUser.FullName ".bash_history"
            if (-not (Test-Path $histPath)) { continue }
            $destPath = Join-Path $OutputDir "$($user.Name)\WSL_$($distro.Name)\$($linuxUser.Name)"
            New-Item -ItemType Directory -Path $destPath -Force | Out-Null
            Copy-Item -Path $histPath -Destination $destPath -Force -ErrorAction SilentlyContinue
        }
    }
}

# --- Zip and Cleanup ---

$ZipFile  = "$OutputDir.zip"
$SevenZip = Get-7ZipPath

if ($SevenZip) {
    & $SevenZip a -tzip -p"infected" -mhe=on "$ZipFile" "$OutputDir" | Out-Null
} else {
    Compress-Archive -Path $OutputDir -DestinationPath $ZipFile -Force
    Write-Host "WARNING: 7-Zip not found. Archive is NOT password-protected."
}

Remove-Item -Path $OutputDir -Recurse -Force -ErrorAction SilentlyContinue
if (Test-Path $OutputDir) {
    & cmd /c rmdir /s /q "$OutputDir"
}

# --- Output ---

Write-Host ""
Write-Host "=== Collection Complete ==="
Write-Host "File : $ZipFile"
Write-Host ""
Write-Host "Once zip is copied, delete it with:"
Write-Host "  Remove-Item -Path `"$ZipFile`" -Force"
Write-Host ""
Write-Host "Also delete this script from the device:"
Write-Host "  Remove-Item -Path `"$PSCommandPath`" -Force"
