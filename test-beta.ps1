$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'test-update-game-path.ps1')
$checks=0
function CheckBeta($ok,$why){if(!$ok){throw "FAIL: $why"};$script:checks++}
CheckBeta (Test-TrcBetaCode 'austinreaves') 'Correct code rejected'
foreach($code in '', 'wrong', 'Austinreaves', 'austinreaves '){
 CheckBeta (!(Test-TrcBetaCode $code)) 'Wrong code accepted'
 $untouched=Join-Path $fixture ([Guid]::NewGuid().ToString('N'))
 $rejected=$false
 try{Update-TrcSoftware $untouched $game 'v17.0.1' Beta $code|Out-Null}catch{$rejected=$_.Exception.Message -eq 'Incorrect beta access code'}
 CheckBeta ($rejected -and !(Test-Path $untouched)) 'Invalid code caused side effects'
}
# Test failed removal while an outside tool has modified a managed file.
$pointer=Get-TrcHash (Join-Path $manager 'active-release.json')
$failed=$false
try{Update-TrcSoftware $manager $game 'v18.0.1' RemoveBeta|Out-Null}catch{$failed=$_.Exception.Message -match 'Externally changed'}
CheckBeta ($failed -and (Get-TrcHash (Join-Path $manager 'active-release.json')) -eq $pointer) 'Failed beta removal changed active manager'
CheckBeta ([IO.File]::ReadAllText((Join-Path $game 'mods/score.iff')) -eq 'external user edit') 'Removal overwrote external edit'
Copy-Item -LiteralPath (Join-Path $old 'payload/mods/score.iff') -Destination (Join-Path $game 'mods/score.iff')
Set-TrcCourts $game $old finals 015|Out-Null
$r=Update-TrcSoftware $manager $game 'v18.0.1' RemoveBeta
CheckBeta ($r.status -eq 'updated' -and $r.channel -eq 'RemoveBeta') 'Beta removal failed'
CheckBeta ((Read-TrcInstallation $game).status -eq 'installed-autoskip') 'Removal changed mode'
CheckBeta ((Read-TrcInstallation $game).courts.Count -eq 0 -and !(Test-Path (Join-Path $game 'mods/levels/arena_015_int_floor.iff'))) 'Beta court was left installed'
CheckBeta ((Get-TrcHash (Join-Path $game 'mods/score.iff')) -eq $catalog.files['mods/score.iff'].sha256) 'Stable scoreboard not installed'
Restore-Trc $game|Out-Null
CheckBeta ((Get-TrcHash (Join-Path $game 'mods/score.iff')) -eq $original) 'Removal lost original backup'
function Release($tag,$beta=$true,$draft=$false){@{tag_name=$tag;prerelease=$beta;draft=$draft;assets=@(@{name='TRC-Manager-Windows-x64.zip';state='uploaded';size=100;digest=('sha256:'+('a'*64));browser_download_url="https://github.com/lebronojamo/trc-nba2k27/releases/download/$tag/TRC-Manager-Windows-x64.zip"})}}
$script:requests=@()
function Invoke-RestMethod {param($Uri,$Headers,$TimeoutSec) $script:requests+= $Uri; if($Uri -match 'page=1$'){return @((1..99|ForEach-Object {Release 'v19.0.0' $false}), (Release 'v18.0.1'))|ForEach-Object {$_}};return @((Release 'v18.0.2'),(Release 'v99.0.0' $true $true),(Release 'garbage'))}
$selected=Get-TrcLatestBetaRelease 'v17.0.2'
CheckBeta ($selected.tag -eq 'v18.0.2' -and $requests.Count -eq 2) 'Beta pagination, draft filtering or version ordering failed'
function Invoke-RestMethod {param($Uri,$Headers,$TimeoutSec) return ,@((Release 'v17.0.2' $false),(Release 'v18.0.2'),(Release 'v99.0.0' $true $true))}
CheckBeta ((Get-TrcLatestBetaRelease 'v17.0.2').tag -eq 'v18.0.2') 'Actual REST array emission shape failed'
CheckBeta ($null -eq (Get-TrcLatestBetaRelease 'v18.0.2')) 'Beta allowed a downgrade'
$rejected=$false;try{Select-TrcRelease (Release 'v18.0.2') 'v17.0.2' Stable|Out-Null}catch{$rejected=$true};CheckBeta $rejected 'Stable accepted prerelease'
$rejected=$false;try{Select-TrcRelease (Release 'v18.0.2' $false) 'v17.0.2' Beta|Out-Null}catch{$rejected=$true};CheckBeta $rejected 'Beta accepted stable'
$bad=Release 'v18.0.2';$bad.assets[0].digest='';$rejected=$false;try{Select-TrcRelease $bad 'v17.0.2' Beta|Out-Null}catch{$rejected=$true};CheckBeta $rejected 'Beta bypassed digest validation'
# Exercise the actual worker with redirected input, never a command-line code.
$psi=[Diagnostics.ProcessStartInfo]::new();$psi.FileName=(Get-Process -Id $PID).Path;$psi.UseShellExecute=$false;$psi.CreateNoWindow=$true;$psi.RedirectStandardInput=$true
foreach($arg in @('-NoProfile','-File',(Join-Path $PSScriptRoot 'update-worker.ps1'),'-ManagerHome',$manager,'-Root',$game,'-Current','v17.0.2','-Result','beta-denied.json','-Channel','Beta')){$psi.ArgumentList.Add($arg)}
$worker=[Diagnostics.Process]::Start($psi);$worker.StandardInput.Write('wrong');$worker.StandardInput.Close();$worker.WaitForExit();$worker.Dispose()
$result=Get-Content (Join-Path $manager 'beta-denied.json') -Raw|ConvertFrom-Json
CheckBeta ($result.status -eq 'error' -and $result.message -eq 'Incorrect beta access code') 'Worker code gate failed'
"PASS: $checks beta access, channel selection, worker and removal checks."
