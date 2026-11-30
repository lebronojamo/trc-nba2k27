$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'manager-engine.ps1')
$checks=0;$script:processNames=@();$script:enumerationFails=$false
function Get-Process {[CmdletBinding()]param();if($script:enumerationFails){throw 'Process enumeration failed'};foreach($n in $script:processNames){[pscustomobject]@{ProcessName=$n}}}
function CheckGuard([string[]]$Names,[bool]$MustReject){$script:processNames=$Names;$rejected=$false;try{Assert-TrcClosed}catch{$rejected=$true};if($rejected -ne $MustReject){throw "Unexpected game guard result: $Names"};$script:checks++}
CheckGuard @() $false
CheckGuard @('EasyAntiCheat_EOS','steam') $false
CheckGuard @('NBA2K27') $true
CheckGuard @('nba2k27') $true
CheckGuard @('NBA2K27_EAC') $true
CheckGuard @('start_protected_game') $true
CheckGuard @('EasyAntiCheat_EOS','NBA2K27') $true
$script:enumerationFails=$true;CheckGuard @() $true
@{status='PASS';checks=$checks;serviceLeftUntouched=$true}|ConvertTo-Json|Set-Content (Join-Path $PSScriptRoot 'build/closed-guard-tests.json')
"PASS: $checks game/launcher guard checks"
