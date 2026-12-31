# Build a ready-to-run copy of the scan on Windows.
# usage (from the repository folder):
#   powershell -ExecutionPolicy Bypass -File tools\build_scan.ps1 [-Root D:\sites\myapp] [-Type lucee]
# -Root sets the folder to scan on the server, for code that is not in the folder above gdm-healthscan.
# Writes out\gdm-healthscan\ (all three files) and prints the key to use in the link.
param([string]$Root = "", [ValidateSet("health","lucee")][string]$Type = "health")
$ErrorActionPreference = "Stop"
if ($Root.Contains('"') -or $Root.Contains('#')) { throw 'Root cannot contain " or #' }
$repo = Split-Path -Parent $PSScriptRoot
$bytes = New-Object byte[] 24
[System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$key = [Convert]::ToBase64String($bytes).Replace('+','-').Replace('/','_').TrimEnd('=')
$built = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$out = Join-Path $repo "out\gdm-healthscan"
New-Item -ItemType Directory -Force -Path $out | Out-Null
$src = Get-Content -Raw -Path (Join-Path $repo "gdm-healthscan\healthscan.cfm")
$src = $src.Replace("__SCAN_KEY__", $key).Replace("__BUILT_EPOCH__", "$built").Replace('"__SCAN_ROOT__"', '"' + $Root + '"').Replace('"__SCAN_TYPE__"', '"' + $Type + '"')
[System.IO.File]::WriteAllText((Join-Path $out "healthscan.cfm"), $src, (New-Object System.Text.UTF8Encoding($false)))
Copy-Item (Join-Path $repo "gdm-healthscan\Application.cfc") $out -Force
Copy-Item (Join-Path $repo "gdm-healthscan\index.cfm") $out -Force
Write-Output "Built out\gdm-healthscan. Key: $key"
Write-Output "Open: https://YOURSITE/gdm-healthscan/healthscan.cfm?key=$key"
