$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$bundle = Join-Path $root 'app/build/windows/x64/runner/Release'
$artifacts = Join-Path $root 'artifacts'
$name = 'VntApp-1.2.13-windows-x64'
foreach ($required in @('vnt_app.exe', 'flutter_windows.dll', 'rust_lib_vnt_app.dll',
    'dlls/amd64/wintun.dll', 'data/icudtl.dat', 'data/app.so')) {
    if (!(Test-Path -LiteralPath (Join-Path $bundle $required))) {
        throw "Windows package is missing $required"
    }
}
Copy-Item (Join-Path $bundle 'dlls/amd64/wintun.dll') (Join-Path $bundle 'wintun.dll')

# Include the app-local Visual C++ runtime for a standalone ZIP.
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
$studio = & $vswhere -latest -property installationPath
$redist = Get-ChildItem -Path (Join-Path $studio 'VC/Redist/MSVC/*/x64/Microsoft.VC*.CRT') -Directory |
    Sort-Object { [version]$_.Parent.Parent.Name } -Descending | Select-Object -First 1
if (!$redist) { throw 'Visual C++ x64 redistributable files were not found' }
Copy-Item (Join-Path $redist.FullName '*.dll') $bundle

New-Item -ItemType Directory -Force $artifacts | Out-Null
Compress-Archive -Path (Join-Path $bundle '*') -DestinationPath (Join-Path $artifacts "$name.zip")

$iscc = Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6/ISCC.exe'
if (!(Test-Path $iscc)) {
    choco install innosetup -y --no-progress
    if ($LASTEXITCODE -ne 0) { throw 'Could not install Inno Setup' }
}
& $iscc "/DSourceDir=$bundle" "/O$artifacts" "/F$name-setup" (Join-Path $PSScriptRoot 'windows.iss')
if ($LASTEXITCODE -ne 0) { throw 'Inno Setup failed' }

Get-ChildItem $artifacts -File | ForEach-Object {
    "$((Get-FileHash $_.FullName).Hash.ToLowerInvariant())  $($_.Name)"
} | Set-Content -Encoding ascii (Join-Path $artifacts 'SHA256SUMS.txt')
