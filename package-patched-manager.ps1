param(
 [string]$Version='v18.2.0',
 [Parameter(Mandatory)][string]$SourceArchive,
 [Parameter(Mandatory)][string]$NativeDll,
 [Parameter(Mandatory)][string]$OutputDirectory,
 [string]$Python='python'
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'manager-update.ps1')
Get-TrcReleaseVersion $Version | Out-Null
$source=Get-Content (Join-Path $PSScriptRoot 'PATCH-SOURCE.json') -Raw | ConvertFrom-Json -AsHashtable
$native=(Resolve-Path -LiteralPath $NativeDll).Path
$nativeHash=Get-TrcHash $native
$archive=(Resolve-Path -LiteralPath $SourceArchive).Path
if((Get-Item -LiteralPath $archive).Length -ne $source.bytes -or (Get-TrcHash $archive) -cne $source.sha256){throw 'Upstream patch archive checksum or size mismatch'}
$out=[IO.Path]::GetFullPath($OutputDirectory)
if(Test-Path -LiteralPath $out){throw 'Output directory already exists'}
$package=Join-Path $out 'package'
# The upstream package retains v18.1.1 identity. Verify its complete manifest and
# the same safe-path/size rules used by existing managers before repackaging.
Expand-TrcUpdate $archive $package @{size=$source.bytes;sha256=$source.sha256;tag='v18.1.1'} | Out-Null
$core=Get-Content (Join-Path $package 'bundle/catalog.json') -Raw | ConvertFrom-Json -AsHashtable
$courts=Get-Content (Join-Path $package 'bundle/courts/catalog.json') -Raw | ConvertFrom-Json -AsHashtable
if($core.exeSHA256 -cne $source.gameExeSHA256 -or $courts.exeSHA256 -cne $source.gameExeSHA256){throw 'Unexpected supported game executable'}
if((Get-TrcHash (Join-Path $package 'bundle/payload/trc_presentation.dll')) -cne $source.nativeDLLSHA256 -or $core.files['trc_presentation.dll'].sha256 -cne $source.nativeDLLSHA256){throw 'Unexpected native patch'}
$bundleBefore=@{}
Get-ChildItem -LiteralPath (Join-Path $package 'bundle') -File -Recurse | ForEach-Object {
 $bundleBefore[[IO.Path]::GetRelativePath($package,$_.FullName)]=Get-TrcHash $_.FullName
}
Copy-Item -LiteralPath $native -Destination (Join-Path $package 'bundle/payload/trc_presentation.dll')
$core.files['trc_presentation.dll'].sha256=$nativeHash
$scoreboardKey='mods/gooey_scenes/scorebug_broadcast.iff'
$scoreboardPath=Join-Path $package ('bundle/'+$core.files[$scoreboardKey].payload)
$optimized=Join-Path $out 'scorebug_broadcast.iff'
& $Python (Join-Path $PSScriptRoot 'scoreboard/optimize-scoreboard.py') --input $scoreboardPath --output $optimized
if($LASTEXITCODE){throw 'Scoreboard optimization failed'}
Copy-Item -LiteralPath $optimized -Destination $scoreboardPath
$core.files[$scoreboardKey].sha256=Get-TrcHash $scoreboardPath
$core.release=$Version+' native Broadcast camera, shot feedback HUD and scoreboard clarity'
[IO.File]::WriteAllText((Join-Path $package 'bundle/catalog.json'),($core | ConvertTo-Json -Depth 30))
foreach($name in 'manager-engine.ps1','manager-install.ps1','manager-courts.ps1','court-materializer.ps1','court-worker.ps1','manager-update.ps1','manager-ui.ps1','manager-start.ps1','update-worker.ps1'){
 Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination (Join-Path $package $name)
}
foreach($name in 'README.md','DEVELOPING.md','COURTS.md','RUNTIME-CHECK.json','PATCH.md','PATCH-SOURCE.json'){
 Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination (Join-Path $package $name)
}
[IO.Directory]::CreateDirectory((Join-Path $package 'scoreboard')) | Out-Null
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'scoreboard/README.md') -Destination (Join-Path $package 'scoreboard/README.md')
$info=Get-Content (Join-Path $package 'release.json') -Raw | ConvertFrom-Json -AsHashtable
$info.version=$Version
$info.repository=$script:TrcRepository
$info.candidate=$false
$coverage=Get-Content (Join-Path $package 'RUNTIME-CHECK.json') -Raw | ConvertFrom-Json -AsHashtable
$info.gameplayPayload='v16 presentation / December 7 retarget / native Broadcast camera and shot feedback HUD'
$info.nativeDLLSHA256=$nativeHash
$info.shotFeedbackHUD=$true
$info.broadcastCamera=$true
$info.broadcastCameraPreset='Broadcast'
$info.scoreboardClarityFix=$true
$info.runtimeValidated=[bool]$coverage.runtimeValidated
$info.runtimeSmokeTestPassed=[bool]$coverage.runtimeSmokeTestPassed
$info.runtimeCoverage=$coverage.coverage
$info.patchSource=$source
[IO.File]::WriteAllText((Join-Path $package 'release.json'),($info | ConvertTo-Json -Depth 10))
$readme=@'
TRC Manager

Extract the entire ZIP, then open TRC Manager.exe. Close NBA 2K27, choose its
installation folder and click Install all. Launch using the game's official
offline option and keep fatigue OFF. The Discord installer has been removed.

This includes MateeTheGod's native compatibility patch for the December 7 game
update, automatically selects the game's Broadcast camera, and equips the shot
feedback HUD with All Shots, Timing and Coverage in offline matches. Both modes
keep saved camera preferences and zoom unchanged. The scoreboard logo/footer use
native full-resolution sampling with the original textures. Existing managers
can use Update software. See PATCH.md and RUNTIME-CHECK.json for test coverage.

The launcher is unsigned. If Windows blocks this trusted download, first verify
the ZIP's SHA-256 against the release. In ZIP Properties, select Unblock if
present, then extract again. This also clears the downloaded-script marks that
can prevent the hidden PowerShell interface from opening under RemoteSigned.
Do not disable SmartScreen, Defender or change global execution policy.

Keep the runtime, scripts and bundle folders beside TRC Manager.exe. Full
installation, update, restoration and troubleshooting instructions: README.md.
'@
[IO.File]::WriteAllText((Join-Path $package 'README.txt'),$readme)
foreach($item in $bundleBefore.GetEnumerator()){
 if($item.Key.Replace('\','/') -in @('bundle/catalog.json','bundle/payload/trc_presentation.dll',('bundle/'+$core.files[$scoreboardKey].payload))){continue}
 if((Get-TrcHash (Join-Path $package $item.Key)) -cne $item.Value){throw "Imported payload changed: $($item.Key)"}
}
$manifest=@{}
Get-ChildItem -LiteralPath $package -File -Recurse | Where-Object {$_.FullName -ne (Join-Path $package 'SHA256SUMS.json')} | ForEach-Object {
 $manifest[[IO.Path]::GetRelativePath($package,$_.FullName).Replace('\','/')]=Get-TrcHash $_.FullName
}
[IO.File]::WriteAllText((Join-Path $package 'SHA256SUMS.json'),($manifest | ConvertTo-Json))
$zip=Join-Path $out 'TRC-Manager-Windows-x64.zip'
[IO.Compression.ZipFile]::CreateFromDirectory($package,$zip,[IO.Compression.CompressionLevel]::Optimal,$false)
$hash=Get-TrcHash $zip
[IO.File]::WriteAllText(($zip+'.sha256'),($hash+'  TRC-Manager-Windows-x64.zip'+"`n"))
$verified=Join-Path $out 'verified'
Expand-TrcUpdate $zip $verified @{size=(Get-Item $zip).Length;sha256=$hash;tag=$Version} | Out-Null
$validation=@{version=$Version;zip=$zip;sha256=$hash;bytes=(Get-Item $zip).Length;files=$manifest.Count;bundleFilesUnchanged=($bundleBefore.Count-3);nativeDLLSHA256=$nativeHash;changedBundleFiles=@('bundle/catalog.json','bundle/payload/trc_presentation.dll',('bundle/'+$core.files[$scoreboardKey].payload));verified=$true;upstream=$source}
$validation | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $out 'validation.json')
$validation | ConvertTo-Json -Depth 10
