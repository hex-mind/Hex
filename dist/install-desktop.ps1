# Install a HEX desktop shortcut. OpenCode starts hidden (no console).
#   irm https://hex-mind.github.io/install-desktop.ps1 | iex
$ErrorActionPreference = 'Stop'
$origin = if ($env:HEX_ORIGIN) { $env:HEX_ORIGIN.TrimEnd('/') } else { 'https://hex-mind.github.io' }
$desktop = if ($env:HEX_DESKTOP) { $env:HEX_DESKTOP } else { [Environment]::GetFolderPath('Desktop') }
$dir = Join-Path $env:LOCALAPPDATA 'HEX'
New-Item -ItemType Directory -Force -Path $dir | Out-Null

$cmd = Join-Path $dir 'HEX-Launcher.cmd'
$png = Join-Path $dir 'favicon.png'
Invoke-WebRequest -UseBasicParsing -Uri "$origin/HEX-Launcher.cmd" -OutFile $cmd
Invoke-WebRequest -UseBasicParsing -Uri "$origin/favicon.png" -OutFile $png
$launcher = Get-Content -Raw -Path $cmd
$launcher = $launcher.Replace('https://hex-mind.github.io', $origin)
Set-Content -Path $cmd -Value $launcher -NoNewline

$lnk = Join-Path $desktop 'HEX.lnk'
$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($lnk)
$shortcut.TargetPath = $cmd
$shortcut.WorkingDirectory = $dir
$shortcut.WindowStyle = 7
$shortcut.Description = 'HEX for OpenCode'
$shortcut.IconLocation = $png
$shortcut.Save()
Write-Host "Installed $lnk"
Write-Host 'Double-click it to start OpenCode in the background and open HEX.'
