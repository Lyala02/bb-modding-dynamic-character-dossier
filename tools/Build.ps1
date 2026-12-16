[CmdletBinding()]
param(
    [ValidateSet('Preview','Release')][string]$Mode='Preview',
    [Parameter(Mandatory)][string]$Sq,
    [string]$GameData,
    [string]$Python='python'
)
$ErrorActionPreference='Stop'
$buildArgs=@('-B',(Join-Path $PSScriptRoot 'package.py'),'--mode',$Mode.ToLower(),'--sq',$Sq)
if ($GameData) { $buildArgs+=@('--game-data',$GameData) }
& $Python @buildArgs
if ($LASTEXITCODE -ne 0) { throw 'Package validation/build failed' }
