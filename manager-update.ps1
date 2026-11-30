. (Join-Path $PSScriptRoot 'manager-install.ps1')
$script:TrcRepository='lebronojamo/trc-nba2k27'
function Test-TrcBetaCode([string]$Code){
 if([string]::IsNullOrEmpty($Code)){return $false}
 $digest=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($Code))).ToLowerInvariant()
 return $digest -ceq '4b60f829a0cb53b789bf1a810892dc61c20b154c59b4b0092a7724f5dfdbb19a'
}
function Get-TrcReleaseVersion([string]$Tag){
 if($Tag -notmatch '^v(\d+)\.(\d+)\.(\d+)$'){throw 'Unsupported release version'}
 return [version]$Tag.Substring(1)
}
function Select-TrcRelease($Release,[string]$Current,[ValidateSet('Stable','Beta')][string]$Channel='Stable'){
 if($Release.draft){throw 'Draft releases are not supported'}
 if($Channel -eq 'Stable' -and $Release.prerelease){throw 'Only stable published releases are supported'}
 if($Channel -eq 'Beta' -and !$Release.prerelease){throw 'Beta test requires a published prerelease'}
 $version=Get-TrcReleaseVersion $Release.tag_name
 if($version -le (Get-TrcReleaseVersion $Current)){return $null}
 $assets=@($Release.assets|Where-Object {$_.name -ceq 'TRC-Manager-Windows-x64.zip' -and $_.state -eq 'uploaded'})
 if($assets.Count -ne 1){throw 'Release must contain exactly one TRC Windows package'}
 $asset=$assets[0]
 $expected="https://github.com/$script:TrcRepository/releases/download/$($Release.tag_name)/TRC-Manager-Windows-x64.zip"
 if($asset.browser_download_url -cne $expected){throw 'Unexpected release download address'}
 if($asset.digest -notmatch '^sha256:[a-fA-F0-9]{64}$' -or $asset.size -le 0 -or $asset.size -gt 536870912){throw 'Release checksum or size is unavailable/invalid'}
 return @{tag=$Release.tag_name;url=$expected;sha256=$asset.digest.Substring(7).ToLowerInvariant();size=[long]$asset.size}
}
function Get-TrcLatestRelease([string]$Current){
 $r=Invoke-RestMethod -Uri "https://api.github.com/repos/$script:TrcRepository/releases/latest" -Headers @{'User-Agent'='TRC-Manager';Accept='application/vnd.github+json';'X-GitHub-Api-Version'='2022-11-28'} -TimeoutSec 30
 return Select-TrcRelease $r $Current
}
function Get-TrcLatestBetaRelease([string]$Current){
 $releases=@()
 for($page=1;$page -le 10;$page++){
  $response=Invoke-RestMethod -Uri "https://api.github.com/repos/$script:TrcRepository/releases?per_page=100&page=$page" -Headers @{'User-Agent'='TRC-Manager';Accept='application/vnd.github+json';'X-GitHub-Api-Version'='2022-11-28'} -TimeoutSec 30
  # Invoke-RestMethod emits a JSON array as one pipeline item. Assign it before
  # normalizing so filtering sees releases, not a nested array of releases.
  $batch=@($response)
  $releases+=@($batch|Where-Object {$_.prerelease -and !$_.draft -and $_.tag_name -match '^v\d+\.\d+\.\d+$'})
  if($batch.Count -lt 100){break}
  if($page -eq 10){throw 'Too many releases to select a beta safely'}
 }
 $latest=$releases|Sort-Object {Get-TrcReleaseVersion $_.tag_name} -Descending|Select-Object -First 1
 if(!$latest){return $null}
 return Select-TrcRelease $latest $Current Beta
}
function Expand-TrcUpdate([string]$Zip,[string]$Destination,$Release){
 if((Get-Item -LiteralPath $Zip).Length -ne $Release.size -or (Get-TrcHash $Zip) -ne $Release.sha256){throw 'Download checksum or size mismatch'}
 if(Test-Path -LiteralPath $Destination){throw 'Update staging folder already exists'}
 $archive=[IO.Compression.ZipFile]::OpenRead($Zip)
 try{
  $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase);$total=0L
  if($archive.Entries.Count -gt 3000){throw 'Too many archive entries'}
  foreach($entry in $archive.Entries){
   $name=$entry.FullName
   if($name -match '\\|:|[\x00-\x1f]' -or $name -match '(^|/)(\.|\.\.)(/|$)' -or $name -match '[. ](/|$)' -or $name -match '(?i)(^|/)(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|/|$)'){throw 'Unsafe archive path'}
   Get-TrcPath $Destination $name|Out-Null
   if(!$seen.Add($name.TrimEnd('/'))){throw 'Duplicate archive path'}
   if((($entry.ExternalAttributes -shr 16) -band 0xF000) -eq 0xA000){throw 'Archive links are not supported'}
   $total+=$entry.Length;if($total -gt 1073741824){throw 'Expanded update is too large'}
  }
  [IO.Directory]::CreateDirectory($Destination)|Out-Null
  foreach($entry in $archive.Entries){
   $dest=Get-TrcPath $Destination $entry.FullName
   if(!$entry.Name){[IO.Directory]::CreateDirectory($dest)|Out-Null;continue}
   [IO.Directory]::CreateDirectory((Split-Path $dest -Parent))|Out-Null
   $entryStream=$entry.Open();$outputStream=[IO.File]::Open($dest,[IO.FileMode]::CreateNew)
   try{$entryStream.CopyTo($outputStream)}finally{$entryStream.Dispose();$outputStream.Dispose()}
  }
 }finally{$archive.Dispose()}
 $manifest=Get-Content -LiteralPath (Get-TrcPath $Destination 'SHA256SUMS.json') -Raw|ConvertFrom-Json -AsHashtable
 $files=@(Get-ChildItem -LiteralPath $Destination -File -Recurse|Where-Object {$_.FullName -ne (Join-Path $Destination 'SHA256SUMS.json')})
 if($files.Count -ne $manifest.Count){throw 'Manifest file count mismatch'}
 foreach($file in $files){$relative=[IO.Path]::GetRelativePath($Destination,$file.FullName).Replace('\','/');if(!$manifest.ContainsKey($relative) -or (Get-TrcHash $file.FullName) -ne $manifest[$relative]){throw "Package verification failed: $relative"}}
 foreach($required in 'manager-ui.ps1','manager-engine.ps1','manager-install.ps1','manager-update.ps1','manager-start.ps1','update-worker.ps1','release.json','bundle/catalog.json','runtime/pwsh.exe','TRC Manager.exe'){if(!$manifest.ContainsKey($required)){throw "Required release file missing: $required"}}
 $info=Get-Content -LiteralPath (Get-TrcPath $Destination 'release.json') -Raw|ConvertFrom-Json
 if($info.version -cne $Release.tag -or $info.repository -cne $script:TrcRepository -or $info.format -ne 1){throw 'Release identity mismatch'}
 return $Destination
}
function Update-TrcSoftware([string]$ManagerHome,[string]$Root,[string]$Current,[ValidateSet('Stable','Beta','RemoveBeta')][string]$Channel='Stable',[string]$BetaCode=''){
 if($Channel -eq 'Beta' -and !(Test-TrcBetaCode $BetaCode)){throw 'Incorrect beta access code'}
 $BetaCode=$null
 $gameRootPath=$Root
 Invoke-TrcLocked $ManagerHome {
  Assert-TrcClosed
  $release=if($Channel -eq 'Beta'){Get-TrcLatestBetaRelease $Current}elseif($Channel -eq 'RemoveBeta'){Get-TrcLatestRelease 'v0.0.0'}else{Get-TrcLatestRelease $Current}
  if(!$release){return @{status='current';channel=$Channel;message="No newer $($Channel.ToLowerInvariant()) release is available. Installed: $Current."}}
  $id=$release.tag+'-'+[Guid]::NewGuid().ToString('N');$relative='releases/'+$id
  $zip=Get-TrcPath $ManagerHome ('downloads/'+$id+'.zip');[IO.Directory]::CreateDirectory((Split-Path $zip -Parent))|Out-Null
  Invoke-WebRequest -Uri $release.url -OutFile $zip -Headers @{'User-Agent'='TRC-Manager'} -TimeoutSec 600
  $destination=Expand-TrcUpdate $zip (Get-TrcPath $ManagerHome $relative) $release
  Assert-TrcClosed
  # Removal restores stable payloads before activation; failures keep beta active.
  if($Channel -eq 'RemoveBeta' -and (Test-Path -LiteralPath (Get-TrcPath $gameRootPath 'NBA2K27.exe'))){
   Invoke-TrcLocked $gameRootPath {
    $installed=Read-TrcInstallation $gameRootPath
    if($installed -and $installed.status -ne 'restored'){
     $mode=if($installed.status -eq 'installed-observation'){'OBSERVE'}else{'AUTOSKIP'}
     Install-TrcAll $gameRootPath (Join-Path $destination 'bundle') $mode -CourtSelection @{}|Out-Null
    }
   }
  }
  # Activate a complete verified software directory atomically. Old software remains intact.
  # The game installation has its own recoverable transaction; a failure leaves the new
  # manager available so Install all can retry without redownloading the software.
  $previous=Get-TrcPath $ManagerHome 'active-release.json'
  if(Test-Path -LiteralPath $previous){Write-TrcAtomic $ManagerHome 'previous-release.json' ([IO.File]::ReadAllBytes($previous))}
  Write-TrcAtomic $ManagerHome 'active-release.json' ([Text.Encoding]::UTF8.GetBytes((@{format=1;path=$relative;version=$release.tag}|ConvertTo-Json)))
  $result=@{status='updated';message="Updated software to $($release.tag) ($($Channel.ToLowerInvariant())).";version=$release.tag;channel=$Channel}
  if($Channel -eq 'RemoveBeta'){$result.message="Beta removed. Returned to stable $($release.tag). Installed beta court overrides removed; previous mode preserved."}
  try{
   if($Channel -ne 'RemoveBeta' -and (Test-Path -LiteralPath (Get-TrcPath $gameRootPath 'NBA2K27.exe'))){
    Invoke-TrcLocked $gameRootPath {
     $installed=Read-TrcInstallation $gameRootPath
     if($installed -and $installed.status -ne 'restored'){
      $mode=if($installed.status -eq 'installed-observation'){'OBSERVE'}else{'AUTOSKIP'}
      Install-TrcAll $gameRootPath (Join-Path $destination 'bundle') $mode|Out-Null
      $result.message+=' Installed mod updated; previous mode preserved.'
     }else{$result.message+=' Click Install all to install the mod.'}
    }
   }elseif($Channel -ne 'RemoveBeta'){$result.message+=' Choose the game folder, then click Install all.'}
  }catch{$result.status='software-only';$result.message+=" Game update stopped: $($_.Exception.Message) Use Install all to retry."}
  Write-TrcAtomic $ManagerHome 'last-update.json' ([Text.Encoding]::UTF8.GetBytes(($result|ConvertTo-Json)))
  return $result
 }
}
