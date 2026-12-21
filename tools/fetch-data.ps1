<#
.SYNOPSIS
  Downloads the client tables tools/build-data.lua reads (the core's shared data), from wago.tools into
  this repo's references/wago/, with fetch-wago.ps1. This file only holds the table list.
.EXAMPLE
  .\tools\fetch-data.ps1
  .\tools\fetch-data.ps1 -Build 12.1.7.71586
.NOTES
  Without -Build, wago.tools serves the latest retail build. references/ is gitignored. An addon repo that
  already has these tables can be read instead: luajit tools/build-data.lua ..\XpieUI-FishingForFun\references\wago
#>
param(
    [string]$Build = ''
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$tables = 'UiMap', 'ContentTuning', 'SkillLine'
& (Join-Path $PSScriptRoot 'fetch-wago.ps1') -Repo $repo -Tables $tables -Build $Build
