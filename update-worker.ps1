param([Parameter(Mandatory)][string]$ManagerHome,[Parameter(Mandatory)][string]$Root,[Parameter(Mandatory)][string]$Current,[Parameter(Mandatory)][string]$Result)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'manager-update.ps1')
try{$outcome=Update-TrcSoftware $ManagerHome $Root $Current}catch{$outcome=@{status='error';message=$_.Exception.Message}}
Write-TrcAtomic $ManagerHome $Result ([Text.Encoding]::UTF8.GetBytes(($outcome|ConvertTo-Json -Depth 5)))
