$rojo = Get-Command rojo -ErrorAction SilentlyContinue

if ($rojo) {
    & $rojo.Source serve .
    exit $LASTEXITCODE
}

$fallback = "C:\Users\selli\AppData\Local\Microsoft\WinGet\Packages\Rojo.Rojo_Microsoft.Winget.Source_8wekyb3d8bbwe\rojo.exe"
if (Test-Path $fallback) {
    & $fallback serve .
    exit $LASTEXITCODE
}

Write-Error "Rojo CLI not found. Restart PowerShell, then run: rojo --version"
exit 1
