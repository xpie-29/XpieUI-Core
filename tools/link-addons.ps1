<#
.SYNOPSIS
  Links a repo's addon folders into a WoW retail AddOns folder with directory junctions, so edits
  show up in game after /reload (new files and TOC changes need a full client restart).
  Shared by every XpieUI repo: an addon folder is any XpieUI-* folder at the repo root with a TOC
  of the same name.

.EXAMPLE
  .\tools\link-addons.ps1 -WowPath "D:\World of Warcraft"
  ..\XpieUI-Core\tools\link-addons.ps1 -WowPath "D:\World of Warcraft" -Repo .
  .\tools\link-addons.ps1 -WowPath "D:\World of Warcraft" -Unlink
#>
param(
    [Parameter(Mandatory = $true)][string]$WowPath,
    [string]$Repo = (Split-Path $PSScriptRoot -Parent),
    [switch]$Unlink
)

$ErrorActionPreference = 'Stop'

$addOns = Join-Path $WowPath '_retail_\Interface\AddOns'
if (-not (Test-Path $addOns)) {
    throw "AddOns folder not found: $addOns"
}

$folders = Get-ChildItem -Path $Repo -Directory -Filter 'XpieUI-*' |
    Where-Object { Test-Path (Join-Path $_.FullName "$($_.Name).toc") }

foreach ($folder in $folders) {
    $link = Join-Path $addOns $folder.Name
    $existing = Get-Item -LiteralPath $link -Force -ErrorAction SilentlyContinue

    if ($Unlink) {
        if ($existing -and $existing.LinkType -eq 'Junction') {
            # rmdir removes only the junction, never the repo folder it points to.
            cmd /c rmdir "$link"
            Write-Host "Removed junction $link"
        } elseif ($existing) {
            Write-Warning "$link is not a junction. Left it alone."
        }
        continue
    }

    if ($existing) {
        if ($existing.LinkType -eq 'Junction') {
            Write-Host "Already linked: $link -> $($existing.Target)"
        } else {
            Write-Warning "$link already exists and is not a junction. Move it out of the way, then run again."
        }
        continue
    }

    New-Item -ItemType Junction -Path $link -Target $folder.FullName | Out-Null
    Write-Host "Linked $link -> $($folder.FullName)"
}
