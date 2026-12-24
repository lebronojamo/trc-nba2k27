# Package the Manager script update using the unchanged public v18.2.0 payload.
param(
 [Parameter(Mandatory)][string]$SourceArchive,
 [Parameter(Mandatory)][string]$OutputDirectory
)
$ErrorActionPreference='Stop'
$base='a568b9b265d8ea5b9b00bfe2148fd6c063661af3b7190002611eca2791a420b1'
if((Get-FileHash -LiteralPath $SourceArchive -Algorithm SHA256).Hash -ne $base){throw 'Expected the published v18.2.0 Windows ZIP.'}
$out=[IO.Directory]::CreateDirectory($OutputDirectory).FullName
$target=Join-Path $out 'TRC-Manager-Windows-x64.zip'
$stage=Join-Path $out ([Guid]::NewGuid().ToString('N')+'.tmp')
function Read-PackageText($Archive,[string]$Name){
 $reader=[IO.StreamReader]::new($Archive.GetEntry($Name).Open())
 try{return $reader.ReadToEnd()}finally{$reader.Dispose()}
}
function Write-PackageEntry($Archive,[string]$Name,[byte[]]$Data){
 $Archive.GetEntry($Name).Delete()
 $stream=$Archive.CreateEntry($Name).Open()
 try{$stream.Write($Data,0,$Data.Length)}finally{$stream.Dispose()}
 if($Name -ne 'SHA256SUMS.json'){
  $manifest[$Name]=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Data)).ToLowerInvariant()
 }
}
[IO.File]::Copy((Resolve-Path -LiteralPath $SourceArchive).Path,$stage)
try{
 $zip=[IO.Compression.ZipFile]::Open($stage,[IO.Compression.ZipArchiveMode]::Update)
 try{
  $manifest=Read-PackageText $zip 'SHA256SUMS.json' | ConvertFrom-Json -AsHashtable
  $release=Read-PackageText $zip 'release.json' | ConvertFrom-Json -AsHashtable
  $release.version='v18.2.1'
  $release.runtimeValidated=$false
  $release.runtimeSmokeTestPassed=$false
  $release.runtimeCoverage='Manager compatibility changes are untested. RUNTIME-CHECK.json describes the unchanged v18.2.0 gameplay payload only.'
  $release.engineCompatibility=$true
  Write-PackageEntry $zip 'release.json' ([Text.Encoding]::UTF8.GetBytes(($release|ConvertTo-Json -Depth 12)))
  foreach($name in 'manager-ui.ps1','manager-engine.ps1','manager-install.ps1','README.md'){
   Write-PackageEntry $zip $name ([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $name)))
  }
  $intro="TRC Manager v18.2.1 - TRC Engine compatibility`r`n`r`nClose 2K and Engine before upgrading from an older Manager. The new Manager changes are untested. See README.md for Engine usage.`r`n`r`n"
  Write-PackageEntry $zip 'README.txt' ([Text.Encoding]::UTF8.GetBytes($intro+(Read-PackageText $zip 'README.txt')))
  Write-PackageEntry $zip 'SHA256SUMS.json' ([Text.Encoding]::UTF8.GetBytes(($manifest|ConvertTo-Json -Depth 6)))
 }finally{$zip.Dispose()}
 [IO.File]::Move($stage,$target)
}finally{if([IO.File]::Exists($stage)){[IO.File]::Delete($stage)}}
$hash=(Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant()
[IO.File]::WriteAllText(($target+'.sha256'),($hash+'  TRC-Manager-Windows-x64.zip'+"`n"))
Write-Output $hash
