$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'manager-update.ps1')
$fixture=Join-Path $PSScriptRoot ('tests/game-update-'+[Guid]::NewGuid().ToString('N'))
$game=Join-Path $fixture 'selected-game';$manager=Join-Path $fixture 'manager';$package=Join-Path $fixture 'package';$old=Join-Path $fixture 'old-bundle'
foreach($d in $game,$manager,$package,$old){[IO.Directory]::CreateDirectory($d)|Out-Null}
function Assert-TrcClosed {if($Root -and ![IO.Path]::GetFullPath($Root).StartsWith($fixture,[StringComparison]::OrdinalIgnoreCase)){throw 'Test attempted access outside synthetic fixture'}}
function Put($base,$relative,$text){Write-TrcAtomic $base $relative ([Text.Encoding]::UTF8.GetBytes($text))}
function Check($ok,$why){if(!$ok){throw "FAIL: $why"}}
Put $game 'NBA2K27.exe' 'synthetic game, not executable'
Put $game 'mods/score.iff' 'original scoreboard'
$original=Get-TrcHash (Get-TrcPath $game 'mods/score.iff')
$catalog=@{format=1;id='TRC-Custom-Loader';exeSHA256=(Get-TrcHash (Get-TrcPath $game 'NBA2K27.exe'));files=@{};legacyCore30=@{'mods/score.iff'=$original};observationFiles=@{}}
foreach($file in 'mods/score.iff','TRC-loader.mode','mods/maingameflow.iff'){
 Put $old ('payload/'+$file) ('old '+$file);$catalog.files[$file]=@{payload=('payload/'+$file);sha256=(Get-TrcHash (Get-TrcPath $old ('payload/'+$file)))}
}
Put $old 'observe.flow' 'stock flow';$catalog.observationFiles['mods/maingameflow.iff']=@{payload='observe.flow';sha256=(Get-TrcHash (Get-TrcPath $old 'observe.flow'))}
Put $old 'catalog.json' ($catalog|ConvertTo-Json -Depth 10)
Put $old 'courts/payload/finals/arena_015_int_floor.iff' 'old finals court'
$courtAsset=@{payload='courts/payload/finals/arena_015_int_floor.iff';sha256=(Get-TrcHash (Get-TrcPath $old 'courts/payload/finals/arena_015_int_floor.iff'))}
$courtCatalog=@{format=1;id='TRC-Courts';exeSHA256=$catalog.exeSHA256;styles=@(@{id='finals';name='Finals'});courts=@(@{id='015';name='Lakers';paths=@('mods/levels/arena_015_int_floor.iff')});variants=@{finals=@{'015'=@{'mods/levels/arena_015_int_floor.iff'=$courtAsset}}}}
Put $old 'courts/catalog.json' ($courtCatalog|ConvertTo-Json -Depth 20)
Install-TrcAll $game $old OBSERVE|Out-Null
Set-TrcCourts $game $old finals 015|Out-Null
Copy-Item -LiteralPath $old -Destination (Join-Path $package 'bundle') -Recurse
Put $package 'bundle/courts/payload/finals/arena_015_int_floor.iff' 'updated finals court'
$courtAsset.sha256=Get-TrcHash (Get-TrcPath $package 'bundle/courts/payload/finals/arena_015_int_floor.iff')
Put $package 'bundle/courts/catalog.json' ($courtCatalog|ConvertTo-Json -Depth 20)
Put $package 'bundle/payload/mods/score.iff' 'updated scoreboard'
$catalog.files['mods/score.iff'].sha256=Get-TrcHash (Get-TrcPath $package 'bundle/payload/mods/score.iff')
Put $package 'bundle/catalog.json' ($catalog|ConvertTo-Json -Depth 10)
foreach($file in 'manager-ui.ps1','manager-engine.ps1','manager-install.ps1','manager-update.ps1','manager-start.ps1','update-worker.ps1','runtime/pwsh.exe','TRC Manager.exe'){Put $package $file 'Synthetic fixture; never execute'}
Put $package 'release.json' (@{format=1;version='v17.0.1';repository='lebronojamo/trc-nba2k27'}|ConvertTo-Json)
$manifest=@{};Get-ChildItem $package -Recurse -File|ForEach-Object {$manifest[[IO.Path]::GetRelativePath($package,$_.FullName).Replace('\','/')]=Get-TrcHash $_.FullName}
Put $package 'SHA256SUMS.json' ($manifest|ConvertTo-Json)
$fixtureZip=Join-Path $fixture 'release.zip';[IO.Compression.ZipFile]::CreateFromDirectory($package,$fixtureZip)
function Get-TrcLatestRelease([string]$Current){@{tag='v17.0.1';url='fixture';sha256=(Get-TrcHash $fixtureZip);size=(Get-Item $fixtureZip).Length}}
function Invoke-WebRequest {param($Uri,$OutFile,$Headers,$TimeoutSec) Copy-Item -LiteralPath $fixtureZip -Destination $OutFile}
$r=Update-TrcSoftware $manager $game 'v17.0.0'
Check ($r.status -eq 'updated' -and $r.message.Contains('Installed mod updated')) 'Selected game was skipped by software update'
Check ((Read-TrcInstallation $game).status -eq 'installed-observation') 'Observation mode was not preserved'
Check ((Read-TrcInstallation $game).courts['015'] -eq 'finals') 'Court selection lost during software update'
Check ((Get-TrcHash (Get-TrcPath $game 'mods/levels/arena_015_int_floor.iff')) -eq $courtAsset.sha256) 'Selected court payload not updated'
Check ((Get-TrcHash (Get-TrcPath $game 'mods/score.iff')) -eq $catalog.files['mods/score.iff'].sha256) 'Selected game payload not updated'
Check (!(Test-Path (Join-Path $manager 'TRC-manager/state.json'))) 'Game journal accidentally written inside manager folder'
Set-TrcMode $game AUTOSKIP
$r=Update-TrcSoftware $manager $game 'v17.0.0'
Check ((Read-TrcInstallation $game).status -eq 'installed-autoskip') 'Auto-skip mode was not preserved'
Restore-Trc $game|Out-Null
Check ((Get-TrcHash (Get-TrcPath $game 'mods/score.iff')) -eq $original) 'Original pre-mod backup lost across update'
Check (!(Test-Path (Get-TrcPath $game 'mods/levels/arena_015_int_floor.iff'))) 'Restoration left updated court behind'
$journal=Get-TrcHash (Get-TrcPath $game 'TRC-manager/state.json')
$r=Update-TrcSoftware $manager $game 'v17.0.0'
Check ($r.message.Contains('Click Install all') -and (Get-TrcHash (Get-TrcPath $game 'TRC-manager/state.json')) -eq $journal) 'Restored game was reinstalled without request'
Install-TrcAll $game $old|Out-Null
Put $game 'mods/score.iff' 'external user edit'
$r=Update-TrcSoftware $manager $game 'v17.0.0'
Check ($r.status -eq 'software-only' -and [IO.File]::ReadAllText((Get-TrcPath $game 'mods/score.iff')) -eq 'external user edit') 'Foreign game files not preserved/reported'
'PASS: 11 full update workflow checks, including court selection, court replacement and court restoration.'
