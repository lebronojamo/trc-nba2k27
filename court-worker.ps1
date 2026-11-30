param([Parameter(Mandatory)][string]$Root,[Parameter(Mandatory)][string]$Bundle,[Parameter(Mandatory)][string]$Style,[string]$Court='all',[Parameter(Mandatory)][string]$ManagerHome,[Parameter(Mandatory)][string]$Result)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'manager-install.ps1')
try{
 $state=Set-TrcCourts $Root $Bundle $Style $Court
 $message=if($Style -eq 'stock'){'Previous courts restored for the selected venues.'}else{'Selected courts applied. Ready for the next game launch.'}
 $message+=' Scoreboard and skip mode preserved.'
 $response=@{status='courts-applied';message=$message;selectedVenues=$state.courts.Count}
}catch{$response=@{status='error';message="Court change stopped: $($_.Exception.Message)"}}
Write-TrcAtomic $ManagerHome $Result ([Text.Encoding]::UTF8.GetBytes(($response|ConvertTo-Json)))
