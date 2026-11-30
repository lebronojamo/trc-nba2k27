param([Parameter(Mandatory)][string]$ManagerHome,[Parameter(Mandatory)][string]$Root,[Parameter(Mandatory)][string]$Current,[Parameter(Mandatory)][string]$Result,[ValidateSet('Stable','Beta','RemoveBeta')][string]$Channel='Stable')
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'manager-update.ps1')
try{
 $code=if($Channel -eq 'Beta'){[Console]::In.ReadToEnd()}else{''}
 $outcome=Update-TrcSoftware $ManagerHome $Root $Current -Channel $Channel -BetaCode $code
}catch{$outcome=@{status='error';message=$_.Exception.Message}}finally{$code=$null}
Write-TrcAtomic $ManagerHome $Result ([Text.Encoding]::UTF8.GetBytes(($outcome|ConvertTo-Json -Depth 5)))
