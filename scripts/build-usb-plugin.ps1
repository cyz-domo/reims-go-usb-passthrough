[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $ReimsGoExe,
    [Parameter(Mandatory)] [string] $OutputPath,
    [string] $GoExe = 'go'
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$reims = (Get-Item -LiteralPath $ReimsGoExe).FullName
$go = (Get-Command $GoExe -CommandType Application | Select-Object -First 1).Source
$output = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputPath)
$plugin = Join-Path $repo 'plugins/usb-passthrough'
$tempTool = Join-Path $PSScriptRoot 'debug/tmp.mjs'
$stage = & node $tempTool new usb-plugin
if ($LASTEXITCODE -ne 0 -or !$stage) { throw 'Could not create a plugin build session.' }

$buildVars = @{
    GOOS = 'windows'
    GOARCH = 'amd64'
    CGO_ENABLED = '0'
    REIMS_GO_DATA_ROOT = Join-Path $stage 'data-root'
    TEMP = $stage
    TMP = $stage
}
$previous = @{}
$packaged = $false
Push-Location $repo
try {
    foreach ($name in $buildVars.Keys) {
        $previous[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
        [Environment]::SetEnvironmentVariable($name, $buildVars[$name], 'Process')
    }
    $pkg = (New-Item -ItemType Directory -Path (Join-Path $stage 'package')).FullName
    Copy-Item -LiteralPath (Join-Path $plugin 'plugin.json'), (Join-Path $plugin 'README.md'), (Join-Path $repo 'LICENSE') -Destination $pkg
    $panel = (New-Item -ItemType Directory -Path (Join-Path $pkg 'panel')).FullName
    $src = Join-Path $plugin 'panel/usb.html'
    Copy-Item -LiteralPath $src -Destination $panel
    # v0.2.10 scans panelDir/entry but renders entry relative to the package root.
    Copy-Item -LiteralPath $src -Destination $pkg
    $locales = (New-Item -ItemType Directory -Path (Join-Path $pkg 'locales')).FullName
    foreach ($locale in 'en-US', 'zh-CN') {
        Copy-Item -LiteralPath (Join-Path $plugin "locales/$locale.json") -Destination $locales
    }
    & $go build -trimpath '-ldflags=-s -w' -o (Join-Path $pkg 'reims-usb-passthrough.exe') ./plugins/usb-passthrough
    if ($LASTEXITCODE -ne 0) { throw 'USB plugin sidecar build failed.' }
    & $reims plugin pack --out $output $pkg
    if ($LASTEXITCODE -ne 0) { throw 'Reims-Go plugin packaging failed.' }
    $packaged = $true
} finally {
    Pop-Location
    foreach ($name in $previous.Keys) {
        [Environment]::SetEnvironmentVariable($name, $previous[$name], 'Process')
    }
    if ($packaged) {
        & node $tempTool close $stage
    } else {
        Write-Host "Build files: $stage"
    }
}
