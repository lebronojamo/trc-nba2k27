param([Parameter(Mandatory)][string]$Version,[Parameter(Mandatory)][string]$BaseFolder,[switch]$Beta)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'manager-update.ps1')
$base=(Resolve-Path -LiteralPath $BaseFolder).Path
$out=Join-Path (Resolve-Path outputs).Path ('TRC-'+$Version+'-Release')
if(Test-Path -LiteralPath $out){throw 'Release output already exists'}
$package=Join-Path $out 'package'
[IO.Directory]::CreateDirectory($package)|Out-Null
foreach($name in 'bundle','runtime','TRC Manager.exe') {Copy-Item -LiteralPath (Join-Path $base $name) -Destination (Join-Path $package $name) -Recurse}
foreach($name in 'manager-engine.ps1','manager-install.ps1','manager-courts.ps1','court-materializer.ps1','court-worker.ps1','manager-update.ps1','manager-ui.ps1','manager-start.ps1','update-worker.ps1'){Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination (Join-Path $package $name)}
foreach($name in 'COURTS.md','RUNTIME-CHECK.json','Lakers-live-check.jpg','trophy-scale-validation.json','Finals-layout-guides'){if(Test-Path (Join-Path $base $name)){Copy-Item -LiteralPath (Join-Path $base $name) -Destination (Join-Path $package $name) -Recurse}}
$release=Get-Content (Join-Path $base 'release.json') -Raw|ConvertFrom-Json -AsHashtable
$release.version=$Version;$release.candidate=[bool]$Beta;$release.betaAccess=$true
[IO.File]::WriteAllText((Join-Path $package 'release.json'),($release|ConvertTo-Json -Depth 8))
$readme=@'
TRC Manager

Install all: scoreboard and auto-skip. Scoreboard only: no automatic skipping.
Update software: latest stable release only; it never opts you into a beta.
Beta test: enter the organizer's code to check and install the latest prerelease.
Remove beta: returns to the latest stable manager and payloads, removes beta
court overrides, and keeps the installed scoreboard/auto-skip mode and backups.
No code is required to leave beta. Previous downloaded software remains on disk
for recovery but is no longer active. Close NBA 2K27 before changing the mod.

The code is an opt-in gate, not private distribution: GitHub assets are public.
An update never overwrites an unknown external change. Resolve any reported
conflict before retrying. Restore NBA2K restores pre-TRC backups; those backups
may contain earlier mods and do not prove a clean game installation.

Use the official offline launch option, fatigue OFF, and this manager alone.
Gameplay/native files are unchanged by this manager update. No slider, game
speed or Windows security changes. Free-throw waits can still occur.
Beta court runtime coverage remains limited; see RUNTIME-CHECK.json when present.
'@
[IO.File]::WriteAllText((Join-Path $package 'README.txt'),$readme)
# Require byte-identical gameplay and court bundles compared with the base.
$before=@(Get-ChildItem (Join-Path $base 'bundle') -File -Recurse)
$after=@(Get-ChildItem (Join-Path $package 'bundle') -File -Recurse)
if($before.Count -ne $after.Count){throw 'Bundle file count changed'}
foreach($file in $before){$relative=[IO.Path]::GetRelativePath((Join-Path $base 'bundle'),$file.FullName);if((Get-TrcHash $file.FullName) -ne (Get-TrcHash (Join-Path $package ('bundle/'+$relative)))){throw "Payload changed: $relative"}}
[IO.Directory]::CreateDirectory((Join-Path $package 'build'))|Out-Null
& (Join-Path $package 'runtime/pwsh.exe') -NoProfile -STA -File (Join-Path $package 'manager-ui.ps1') -ValidateOnly
if($LASTEXITCODE){throw 'UI validation failed'}
$manifest=@{}
Get-ChildItem $package -File -Recurse|ForEach-Object {$manifest[[IO.Path]::GetRelativePath($package,$_.FullName).Replace('\','/')]=Get-TrcHash $_.FullName}
[IO.File]::WriteAllText((Join-Path $package 'SHA256SUMS.json'),($manifest|ConvertTo-Json))
$zip=Join-Path $out 'TRC-Manager-Windows-x64.zip'
[IO.Compression.ZipFile]::CreateFromDirectory($package,$zip,[IO.Compression.CompressionLevel]::Optimal,$false)
$hash=Get-TrcHash $zip
[IO.File]::WriteAllText(($zip+'.sha256'),($hash+'  TRC-Manager-Windows-x64.zip'+"`n"))
$verify=Join-Path $out 'verified'
Expand-TrcUpdate $zip $verify @{size=(Get-Item $zip).Length;sha256=$hash;tag=$Version}|Out-Null
# This exact extraction is disposable and contained within the new output.
if(!(Resolve-Path $verify).Path.StartsWith($out+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Unsafe verify folder'}
Remove-Item -LiteralPath $verify -Recurse -Force
@{version=$Version;beta=[bool]$Beta;zip=$zip;sha256=$hash;bytes=(Get-Item $zip).Length;files=$manifest.Count;unchangedBundleFiles=$before.Count;verified=$true}|ConvertTo-Json|Set-Content (Join-Path $out 'validation.json')
Get-Content (Join-Path $out 'validation.json')
