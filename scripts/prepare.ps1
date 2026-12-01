param(
    [Parameter(Mandatory)] [string] $AppPath,
    [Parameter(Mandatory)] [ValidateSet('windows', 'macos')] [string] $Platform
)

$ErrorActionPreference = 'Stop'
$app = (Resolve-Path $AppPath).Path
$core = Join-Path $app 'vnt-source'
$patches = Join-Path $PSScriptRoot '../patches'
$coreCommit = '13df028cd9e4eb178c83a966d8aa0207956c5b66'

function Apply-Patch([string] $Repository, [string] $Name) {
    $file = Join-Path $patches $Name
    git -C $Repository apply --whitespace=nowarn $file
    if ($LASTEXITCODE -ne 0) { throw "Could not apply $Name" }
}

if ((git -C $app rev-parse HEAD) -ne '4e7356d7e499325fd00a9e178faebac384a0652e' -or
    (git -C $core rev-parse HEAD) -ne $coreCommit) {
    throw 'Unexpected VntApp or VNT core checkout'
}

if ($Platform -eq 'macos') {
    Apply-Patch $app 'r6-dart.patch'
    /usr/libexec/PlistBuddy -c 'Delete :com.apple.security.app-sandbox' `
        (Join-Path $app 'macos/Runner/Release.entitlements')
    if ($LASTEXITCODE -ne 0) { throw 'Could not apply the r6 sandbox setting' }
}

# The upstream 1.2.x branch was removed. Use the exact locked source checkout.
$manifest = Join-Path $app 'rust/Cargo.toml'
$gitDependency = 'git = "https://github.com/vnt-dev/vnt.git", branch = "1.2.x"'
$text = [IO.File]::ReadAllText($manifest)
if (!$text.Contains($gitDependency)) { throw 'Unexpected VNT dependency' }
[IO.File]::WriteAllText($manifest, $text.Replace($gitDependency, 'path = "../vnt-source/vnt"'))

$lock = Join-Path $app 'rust/Cargo.lock'
$text = [IO.File]::ReadAllText($lock)
$sourceLine = 'source = "git+https://github.com/vnt-dev/vnt.git?branch=1.2.x#' + $coreCommit + '"'
$sourcePattern = '(?m)^' + [regex]::Escape($sourceLine) + '\r?\n'
if ([regex]::Matches($text, $sourcePattern).Count -ne 3) { throw 'Unexpected Cargo.lock VNT packages' }
[IO.File]::WriteAllText($lock, [regex]::Replace($text, $sourcePattern, ''))

$options = Join-Path $app 'rust/cargokit.yaml'
[IO.File]::WriteAllText($options, @'
cargo:
  release:
    flags: ["--locked"]
'@)
