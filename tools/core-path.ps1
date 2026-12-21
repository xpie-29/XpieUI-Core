<#
.SYNOPSIS
  Finds the XpieUI-Core repo for an addon repo's PowerShell tools. Dot-source it, then call
  Get-XpieUICore. Same rules as core-path.lua:
    1. the XPIEUI_CORE environment variable, if set
    2. otherwise <repo root>\..\XpieUI-Core
    3. otherwise stop with a clear message

.EXAMPLE
  # In an addon repo's script (tools\something.ps1):
  $repo = Split-Path $PSScriptRoot -Parent
  $core = if ($env:XPIEUI_CORE) { $env:XPIEUI_CORE } else { Join-Path $repo '..\XpieUI-Core' }
  . (Join-Path $core 'tools\core-path.ps1')
  $core = Get-XpieUICore -RepoRoot $repo
#>

function Get-XpieUICore {
    param([Parameter(Mandatory = $true)][string]$RepoRoot)

    $isCore = { param($path) Test-Path (Join-Path $path 'tools\test\harness.lua') }

    if ($env:XPIEUI_CORE) {
        if (& $isCore $env:XPIEUI_CORE) {
            return (Resolve-Path $env:XPIEUI_CORE).Path
        }
        throw "XPIEUI_CORE is set to $($env:XPIEUI_CORE), but there is no XpieUI-Core repo there (tools\test\harness.lua missing)."
    }
    $sibling = Join-Path $RepoRoot '..\XpieUI-Core'
    if (& $isCore $sibling) {
        return (Resolve-Path $sibling).Path
    }
    throw "XpieUI-Core not found next to this repo. Clone it to ..\XpieUI-Core or set XPIEUI_CORE."
}
