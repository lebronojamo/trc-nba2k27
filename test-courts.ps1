$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'manager-install.ps1')
$fixture=Join-Path $PSScriptRoot ('tests/courts-'+[Guid]::NewGuid().ToString('N'))
$game=Join-Path $fixture 'game';$bundle=Join-Path $fixture 'bundle';[IO.Directory]::CreateDirectory($game)|Out-Null
$checks=0
function Assert-TrcClosed {if($script:simulateRunning){throw 'Game running'}}
function Check($v,$message){if(!$v){throw "FAIL: $message"};$script:checks++}
function Reject([scriptblock]$action,$message){$failed=$false;try{& $action|Out-Null}catch{$failed=$true};Check $failed $message}
function Put($root,$relative,$text){Write-TrcAtomic $root $relative ([Text.Encoding]::UTF8.GetBytes($text))}
Put $game 'NBA2K27.exe' 'synthetic non-executable'
$catalog=@{format=1;id='TRC-Custom-Loader';exeSHA256=(Get-TrcHash (Join-Path $game 'NBA2K27.exe'));files=@{};legacyCore30=@{};observationFiles=@{}}
foreach($name in 'mods/score.iff','mods/maingameflow.iff','TRC-loader.mode','version.dll'){
 Put $bundle ('payload/'+$name) ('base '+$name);$catalog.files[$name]=@{payload=('payload/'+$name);sha256=(Get-TrcHash (Get-TrcPath $bundle ('payload/'+$name)))}
}
$courtIndex=@{format=1;id='TRC-Courts';exeSHA256=$catalog.exeSHA256;styles=@(@{id='finals';name='Finals'},@{id='city';name='City'});courts=@();variants=@{finals=@{};city=@{}}}
foreach($id in '000','001'){
 $targets=@("mods/levels/arena_${id}_int_floor.iff","mods/levels/floor_${id}cup2026_int_floor.iff")
 $courtIndex.courts+=@{id=$id;name=$id;paths=$targets}
 foreach($style in 'finals','city'){$files=@{};foreach($target in $targets){$payload='courts/payload/'+$style+'/'+(Split-Path $target -Leaf);Put $bundle $payload ($style+' '+$target);$files[$target]=@{payload=$payload;sha256=(Get-TrcHash (Get-TrcPath $bundle $payload))}};$courtIndex.variants[$style][$id]=$files}
}
function SaveCatalogs {Put $bundle 'catalog.json' ($catalog|ConvertTo-Json -Depth 20);Put $bundle 'courts/catalog.json' ($courtIndex|ConvertTo-Json -Depth 20)}
SaveCatalogs
Reject {Set-TrcCourts $game $bundle finals} 'Courts applied without base loader'
Install-TrcAll $game $bundle OBSERVE|Out-Null
$coreHash=Get-TrcHash (Get-TrcPath $game 'mods/score.iff')
Set-TrcCourts $game $bundle finals|Out-Null
$state=Read-TrcInstallation $game
Check ($state.courts.Count -eq 2 -and $state.status -eq 'installed-observation') 'Apply all lost selection or mode'
foreach($id in '000','001'){foreach($entry in $courtIndex.variants.finals[$id].GetEnumerator()){Check ((Get-TrcHash (Get-TrcPath $game $entry.Key)) -eq $entry.Value.sha256) 'Selected floor missing'}}
Set-TrcCourts $game $bundle city 000|Out-Null
Check ((Read-TrcInstallation $game).courts['001'] -eq 'finals') 'Individual selection changed other venue'
Check ((Read-TrcInstallation $game).courts['000'] -eq 'city') 'Individual selection not saved'
Install-TrcAll $game $bundle OBSERVE|Out-Null
Check ((Read-TrcInstallation $game).courts['000'] -eq 'city') 'Reinstall forgot selection'
Check ((Get-TrcHash (Get-TrcPath $game 'mods/score.iff')) -eq $coreHash) 'Court operation changed scoreboard'
$script:simulateRunning=$true;Reject {Set-TrcCourts $game $bundle finals} 'Running game accepted';$script:simulateRunning=$false
Reject {Set-TrcCourts $game $bundle invalid} 'Invalid style accepted'
Reject {Set-TrcCourts $game $bundle city 999} 'Unknown venue accepted'
$before=Read-TrcInstallation $game
$corrupt=$courtIndex.variants.finals['000'].Values|Select-Object -First 1;$original=[IO.File]::ReadAllBytes((Get-TrcPath $bundle $corrupt.payload));Put $bundle $corrupt.payload 'corrupt'
Reject {Set-TrcCourts $game $bundle finals} 'Corrupt artwork accepted'
Check ((Read-TrcInstallation $game).transaction -eq $before.transaction) 'Corruption changed journal'
Write-TrcAtomic $bundle $corrupt.payload $original
$locked=[IO.File]::Open((Get-TrcPath $game 'mods/levels/floor_000cup2026_int_floor.iff'),[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
try{Reject {Set-TrcCourts $game $bundle finals} 'Locked target accepted'}finally{$locked.Dispose()}
Check ((Read-TrcInstallation $game).transaction -eq $before.transaction) 'Failed switch lost previous journal'
Check ((Get-TrcHash (Get-TrcPath $game 'mods/levels/arena_000_int_floor.iff')) -eq $courtIndex.variants.city['000']['mods/levels/arena_000_int_floor.iff'].sha256) 'Failed switch did not recover earlier floor'
Set-TrcCourts $game $bundle stock 000|Out-Null
Check (!(Test-Path (Get-TrcPath $game 'mods/levels/arena_000_int_floor.iff'))) 'Restore one retained custom floor'
Check ((Read-TrcInstallation $game).courts['001'] -eq 'finals') 'Restore one removed another venue'
Set-TrcCourts $game $bundle stock|Out-Null
Check ((Read-TrcInstallation $game).courts.Count -eq 0) 'Restore courts left selection active'
Check ((Get-TrcHash (Get-TrcPath $game 'mods/score.iff')) -eq $coreHash) 'Restore courts removed scoreboard'
Put $game 'mods/levels/arena_000_int_floor.iff' 'foreign mod'
Reject {Set-TrcCourts $game $bundle finals} 'External floor overwritten'
Check ([IO.File]::ReadAllText((Get-TrcPath $game 'mods/levels/arena_000_int_floor.iff')) -eq 'foreign mod') 'Foreign floor changed'
# Preserve the foreign-file fixture and use a separate game for full restoration.
$second=Join-Path $fixture 'second-game';[IO.Directory]::CreateDirectory($second)|Out-Null;Put $second 'NBA2K27.exe' 'synthetic non-executable'
Install-TrcAll $second $bundle|Out-Null;Set-TrcCourts $second $bundle city|Out-Null;Restore-Trc $second|Out-Null
Check (!(Test-Path (Get-TrcPath $second 'mods/levels/arena_001_int_floor.iff'))) 'Full restoration retained court'
Check (!(Test-Path (Get-TrcPath $second 'version.dll'))) 'Full restoration retained loader'
Check ((Read-TrcInstallation $second).status -eq 'restored') 'Full restoration state incorrect'
# Exercise the same out-of-process worker used by the Apply courts button.
Install-TrcAll $second $bundle OBSERVE|Out-Null
$psi=[Diagnostics.ProcessStartInfo]::new();$psi.FileName=(Get-Process -Id $PID).Path;$psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
# Host services must not affect synthetic fixtures. The subprocess stub is
# confined to this test directory; the shipped worker/guard remain unchanged.
$workerHarness=Join-Path $fixture 'worker-harness.ps1'
@'
param($Worker,$Root,$Bundle,$Style,$Court,$ManagerHome,$Result)
$base=[IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\')+'\'
foreach($p in @($Root,$Bundle)){if(![IO.Path]::GetFullPath($p).StartsWith($base,[StringComparison]::OrdinalIgnoreCase)){throw 'Synthetic worker path escaped fixture'}}
if([IO.Path]::GetFullPath($ManagerHome) -ne [IO.Path]::GetFullPath($PSScriptRoot)){throw 'Synthetic result path escaped fixture'}
function global:Get-Process {[CmdletBinding()]param();return @()}
& $Worker -Root $Root -Bundle $Bundle -Style $Style -Court $Court -ManagerHome $ManagerHome -Result $Result
'@|Set-Content $workerHarness
foreach($arg in @('-NoLogo','-NoProfile','-File',$workerHarness,'-Worker',(Join-Path $PSScriptRoot 'court-worker.ps1'),'-Root',$second,'-Bundle',$bundle,'-Style','city','-Court','all','-ManagerHome',$fixture,'-Result','worker-result.json')){$psi.ArgumentList.Add($arg)}
$worker=[Diagnostics.Process]::Start($psi);try{if(!$worker.WaitForExit(60000)){throw 'Court worker did not finish'};Check ($worker.ExitCode -eq 0) 'Court worker failed'}finally{$worker.Dispose()}
$response=Get-Content (Get-TrcPath $fixture 'worker-result.json') -Raw|ConvertFrom-Json
Check ($response.status -eq 'courts-applied' -and $response.selectedVenues -eq 2) 'Court worker response incorrect'
Check ((Read-TrcInstallation $second).courts['001'] -eq 'city') 'Court worker did not apply selection'
Check ((Read-TrcInstallation $second).status -eq 'installed-observation') 'Court worker changed skip mode'
# Retire the rejected preview styles without losing the selected venues or mode.
$courtIndex.variants=@{authentic=$courtIndex.variants.city}
$courtIndex.styles=@(@{id='authentic';name='Original NBA courts - TRC logos'})
$courtIndex.styleMigrations=@{city='authentic';finals='authentic'};SaveCatalogs
Install-TrcAll $second $bundle OBSERVE|Out-Null
$migrated=Read-TrcInstallation $second
Check ($migrated.courts.Count -eq 2 -and $migrated.courts['000'] -eq 'authentic' -and $migrated.courts['001'] -eq 'authentic') 'Retired styles did not migrate to authentic courts'
Check ($migrated.status -eq 'installed-observation') 'Style migration changed skip mode'
Check ((Get-TrcHash (Get-TrcPath $second 'mods/score.iff')) -eq $coreHash) 'Style migration changed scoreboard'
Set-TrcCourts $second $bundle stock 000|Out-Null
Check ((Read-TrcInstallation $second).courts.Count -eq 1 -and (Read-TrcInstallation $second).courts['001'] -eq 'authentic') 'Restore after migration lost other venue'
$migrationBefore=(Read-TrcInstallation $second).transaction
Reject {Install-TrcAll $second $bundle OBSERVE -CourtSelection @{'000'='missing'}} 'Unknown retired style silently accepted'
Check ((Read-TrcInstallation $second).transaction -eq $migrationBefore) 'Invalid selection changed installation'
$courtIndex.styleMigrations['city']='missing';SaveCatalogs
Reject {Read-TrcCourtCatalog $bundle} 'Missing migration target accepted'
$courtIndex.styleMigrations['city']='authentic';$courtIndex.styleMigrations['authentic']='authentic';SaveCatalogs
Reject {Read-TrcCourtCatalog $bundle} 'Active style migration collision accepted'
$courtIndex.styleMigrations.Remove('authentic');SaveCatalogs
# Force one source into every known slot for the same home venue. A variant
# offered for one venue must not be selectable for an unsupported group.
$courtIndex.styles+=@{id='force-regular';name='Regular - forced'}
$forcedAsset=$courtIndex.variants.authentic['000']['mods/levels/arena_000_int_floor.iff']
$courtIndex.variants['force-regular']=@{'000'=@{}}
foreach($p in $courtIndex.courts[0].paths){$courtIndex.variants['force-regular']['000'][$p]=$forcedAsset}
SaveCatalogs
Check (@(Get-TrcCourtStyles $courtIndex '000'|Where-Object id -EQ 'force-regular').Count -eq 1) 'Supported forced variant hidden'
Check (@(Get-TrcCourtStyles $courtIndex 'all'|Where-Object id -EQ 'force-regular').Count -eq 0) 'Unsupported group offered forced variant'
Check (@(Get-TrcCourtStyles $courtIndex '999').Count -eq 0) 'Unknown scope returned styles'
$forceBefore=(Read-TrcInstallation $second).transaction
Reject {Set-TrcCourts $second $bundle force-regular all} 'Partial venue support accepted for all venues'
Check ((Read-TrcInstallation $second).transaction -eq $forceBefore) 'Unsupported forced selection changed journal'
Set-TrcCourts $second $bundle force-regular 000|Out-Null
foreach($p in $courtIndex.courts[0].paths){Check ((Get-TrcHash (Get-TrcPath $second $p)) -eq $forcedAsset.sha256) 'Forced court did not cover every venue slot'}
Install-TrcAll $second $bundle OBSERVE|Out-Null
Check ((Read-TrcInstallation $second).courts['000'] -eq 'force-regular') 'Update lost forced variant'
Set-TrcCourts $second $bundle authentic 000|Out-Null
Check ((Get-TrcHash (Get-TrcPath $second 'mods/levels/floor_000cup2026_int_floor.iff')) -eq $courtIndex.variants.authentic['000']['mods/levels/floor_000cup2026_int_floor.iff'].sha256) 'Automatic did not restore native Cup source'
Check ((Read-TrcInstallation $second).status -eq 'installed-observation') 'Forced court changed skip mode'
$scopeIndex=@{courts=@(@{id='000'},@{id='030'},@{id='032'})}
Check ((@(Get-TrcCourtTargets $scopeIndex nba) -join ',') -eq '000') 'NBA scope included All-Star venues'
$courtIndex.retiredCourts=@('001')
$courtIndex.courts=@($courtIndex.courts|Where-Object id -NE '001')
foreach($variants in $courtIndex.variants.Values){$variants.Remove('001')};SaveCatalogs
Install-TrcAll $second $bundle OBSERVE|Out-Null
Check (!(Read-TrcInstallation $second).courts.ContainsKey('001')) 'Retired venue stayed selected'
Check (!(Test-Path (Get-TrcPath $second 'mods/levels/arena_001_int_floor.iff'))) 'Retired venue override was not restored'
Check ((Read-TrcInstallation $second).courts['000'] -eq 'authentic') 'Retiring a venue lost modern selection'
Check ((Read-TrcInstallation $second).status -eq 'installed-observation') 'Retiring venue changed skip mode'
$courtIndex.retiredCourts=@('000');SaveCatalogs
Reject {Read-TrcCourtCatalog $bundle} 'Active and retired court collision accepted'
$courtIndex.retiredCourts=@('001','001');SaveCatalogs
Reject {Read-TrcCourtCatalog $bundle} 'Duplicate retired venue accepted'
$courtIndex.retiredCourts=@('001');SaveCatalogs
Restore-Trc $second|Out-Null
@{status='PASS';checks=$checks;fixture=$fixture}|ConvertTo-Json|Set-Content (Join-Path $PSScriptRoot 'build/court-manager-tests.json')
"PASS: $checks court installation, switching and restoration checks"
