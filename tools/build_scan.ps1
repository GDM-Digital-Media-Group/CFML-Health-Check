# Build a ready-to-run copy of the scan on Windows.
# usage (from the repository folder):  powershell -ExecutionPolicy Bypass -File tools\build_scan.ps1
# Writes out\gdm-healthscan\ (both files) and prints the key to use in the link.
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$bytes = New-Object byte[] 24
[System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$key = [Convert]::ToBase64String($bytes).Replace('+','-').Replace('/','_').TrimEnd('=')
$built = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$out = Join-Path $root "out\gdm-healthscan"
New-Item -ItemType Directory -Force -Path $out | Out-Null
$src = Get-Content -Raw -Path (Join-Path $root "gdm-healthscan\healthscan.cfm")
$src = $src.Replace("__SCAN_KEY__", $key).Replace("__BUILT_EPOCH__", "$built")
[System.IO.File]::WriteAllText((Join-Path $out "healthscan.cfm"), $src, (New-Object System.Text.UTF8Encoding($false)))
Copy-Item (Join-Path $root "gdm-healthscan\Application.cfc") $out -Force
Write-Output "Built out\gdm-healthscan. Key: $key"
Write-Output "Open: https://YOURSITE/gdm-healthscan/healthscan.cfm?key=$key"
