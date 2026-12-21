<#
.SYNOPSIS
  Downloads client tables (DB2 exports as CSV) from wago.tools into a repo's references\wago\.
  Shared by every XpieUI repo: run it from Core's tools folder and point -Repo at the repo that
  needs the tables. references\ is gitignored in every XpieUI repo.

.EXAMPLE
  ..\XpieUI-Core\tools\fetch-wago.ps1 -Repo . -Tables Item, ItemSparse, UiMap
  ..\XpieUI-Core\tools\fetch-wago.ps1 -Repo . -Tables Item -Build 12.1.7.71586

.NOTES
  Without -Build, wago.tools serves the latest retail build.
#>
param(
    [string]$Repo = (Get-Location).Path,
    [Parameter(Mandatory = $true)][string[]]$Tables,
    [string]$Build = ''
)

$ErrorActionPreference = 'Stop'
$out = Join-Path $Repo 'references\wago'
New-Item -ItemType Directory -Force $out | Out-Null

foreach ($table in $Tables) {
    $url = "https://wago.tools/db2/$table/csv"
    if ($Build) { $url += "?build=$Build" }
    $file = Join-Path $out "$table.csv"
    Write-Host "Downloading $table..."
    Invoke-WebRequest -Uri $url -OutFile $file -UseBasicParsing
}
Write-Host "Saved to $out"
