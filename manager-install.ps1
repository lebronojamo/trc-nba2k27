. (Join-Path $PSScriptRoot 'manager-engine.ps1')
. (Join-Path $PSScriptRoot 'manager-courts.ps1')

function Read-TrcInstallation([string]$Root){
 $p=Get-TrcPath $Root 'TRC-manager/state.json'
 if(!(Test-Path -LiteralPath $p)){return $null}
 $s=Get-Content -LiteralPath $p -Raw|ConvertFrom-Json -AsHashtable
 if($s.id -ne 'TRC-Custom-Loader' -or $s.root -ne (Resolve-Path -LiteralPath $Root).Path){throw 'Installation journal mismatch'}
 return $s
}
function Assert-TrcTarget([string]$Path){
 if($Path -notmatch '^mods/' -and $Path -notin @('version.dll','trc_presentation.dll','TRC-loader.mode')){throw "Unsupported target: $Path"}
}
function Get-TrcRestoreReport([string]$Root){
 $findings=[Collections.Generic.List[string]]::new()
 # Report potential overrides without deleting or classifying unknown DLLs as safe.
 foreach($dir in 'mods','plugins','scripts'){
  $folder=Get-TrcPath $Root $dir
  if(Test-Path -LiteralPath $folder){foreach($file in Get-ChildItem -LiteralPath $folder -File -Recurse -Force){$findings.Add([IO.Path]::GetRelativePath($Root,$file.FullName))}}
 }
 foreach($name in 'version.dll','trc_presentation.dll','dinput8.dll','dxgi.dll','d3d11.dll','d3d12.dll','winmm.dll','dsound.dll','xinput1_3.dll','xinput9_1_0.dll'){
  if(Test-Path -LiteralPath (Get-TrcPath $Root $name)){$findings.Add($name)}
 }
 foreach($file in Get-ChildItem -LiteralPath $Root -File -Filter '*.asi'){$findings.Add($file.Name)}
 return @{cleanGameVerified=$false;remainingPotentialOverrides=@($findings.ToArray()|Sort-Object -Unique);message='TRC backup restoration completed. This does not verify an unmodded NBA 2K installation. Backups may contain earlier mods; original game archives have not been fully checked against a clean-install manifest.'}
}
function Repair-TrcInstall([string]$Root){
 Assert-TrcClosed
 $pending=Get-TrcPath $Root 'TRC-manager/install-pending.json'
 if(!(Test-Path -LiteralPath $pending)){return}
 Assert-TrcScoreboardFree $Root
 $p=Get-Content -LiteralPath $pending -Raw|ConvertFrom-Json -AsHashtable
 if($p.root -ne (Resolve-Path -LiteralPath $Root).Path -or $p.id -ne 'TRC-Install-Transaction'){throw 'Recovery journal mismatch'}
 foreach($op in $p.operations){
  Assert-TrcTarget $op.path
  if((Get-TrcHash (Get-TrcPath $Root $op.path)) -notin @($op.before,$op.after)){throw "Recovery preserved externally changed file: $($op.path)"}
  if($op.before -and (Get-TrcHash (Get-TrcPath $Root $op.snapshot)) -ne $op.before){throw 'Recovery snapshot damaged'}
 }
 foreach($op in $p.operations){
  if($op.path -eq 'mods/gooey_scenes/scorebug_broadcast.iff'){Assert-TrcClosed;Assert-TrcScoreboardFree $Root}
  if((Get-TrcHash (Get-TrcPath $Root $op.path)) -notin @($op.before,$op.after)){throw 'File changed during recovery'}
  if($op.before){Write-TrcAtomic $Root $op.path ([IO.File]::ReadAllBytes((Get-TrcPath $Root $op.snapshot)))}
  else{$dest=Get-TrcPath $Root $op.path;if(Test-Path -LiteralPath $dest){Remove-Item -LiteralPath $dest}}
 }
 if($p.previous){Save-TrcState $Root $p.previous}else{$s=Get-TrcPath $Root 'TRC-manager/state.json';if(Test-Path -LiteralPath $s){Remove-Item -LiteralPath $s}}
 Remove-Item -LiteralPath $pending
}
function Install-TrcAll([string]$Root,[string]$Bundle,[ValidateSet('AUTOSKIP','OBSERVE')][string]$Mode='AUTOSKIP',[hashtable]$CourtSelection){
 $explicitCourts=$PSBoundParameters.ContainsKey('CourtSelection')
 Invoke-TrcLocked $Root {
  Assert-TrcClosed
  Assert-TrcScoreboardFree $Root
  Repair-TrcInstall $Root
  $previous=Read-TrcInstallation $Root
  if($previous -and $previous.status -notin @('restored','installed-observation','installed-autoskip')){throw 'Interrupted older installation: use Restore NBA2K first'}
  $active=$previous -and $previous.status -ne 'restored'
  $rootPath=(Resolve-Path -LiteralPath $Root).Path
  $catalog=Get-Content -LiteralPath (Get-TrcPath $Bundle 'catalog.json') -Raw|ConvertFrom-Json -AsHashtable
  if($catalog.format -ne 1 -or $catalog.id -ne 'TRC-Custom-Loader'){throw 'Unknown bundle'}
  if(!$catalog.ContainsKey('observationFiles')){$catalog.observationFiles=@{}}
  if(!$catalog.ContainsKey('legacyCore30')){$catalog.legacyCore30=@{}}
  if((Get-TrcHash (Get-TrcPath $Root 'NBA2K27.exe')) -ne $catalog.exeSHA256){throw 'Unsupported game executable. Nothing changed.'}
  $selectedCourts=if($explicitCourts){$CourtSelection}elseif($active -and $previous.courts){$previous.courts}else{@{}}
  $selectedCourts=Add-TrcSelectedCourts $Bundle $catalog $selectedCourts
  foreach($item in $catalog.files.GetEnumerator()){
   Assert-TrcTarget $item.Key
   if((Get-TrcHash (Get-TrcPath $Bundle $item.Value.payload)) -ne $item.Value.sha256){throw "Corrupt payload: $($item.Key)"}
  }
  foreach($item in $catalog.observationFiles.GetEnumerator()){
   if($item.Key -ne 'mods/maingameflow.iff' -or !$catalog.files.ContainsKey($item.Key)){throw 'Unsupported mode variant'}
   if((Get-TrcHash (Get-TrcPath $Bundle $item.Value.payload)) -ne $item.Value.sha256){throw 'Corrupt observation variant'}
  }
  if(!$catalog.files.ContainsKey('TRC-loader.mode')){throw 'Mode payload missing'}
  Assert-TrcFlowNotRejected $catalog.files['mods/maingameflow.iff'].sha256
  $old=@{};if($active){foreach($op in $previous.operations){$old[$op.path]=$op}}
  $id=[Guid]::NewGuid().ToString('N');$ops=@();$changes=@();$modeAssets=@{}
  $keys=@($old.Keys)+@($catalog.files.Keys)+@($catalog.legacyCore30.Keys)|Sort-Object -Unique
  foreach($key in $keys){
   Assert-TrcTarget $key
   if($catalog.legacyCore30.ContainsKey($key) -and $key -notmatch '^mods/'){throw 'Invalid legacy target'}
   $before=Get-TrcHash (Get-TrcPath $Root $key);$prior=$old[$key];$new=$catalog.files[$key]
   if($prior){
    if($before -notin (@($prior.newSHA256)+@($prior.acceptedNewHashes))){throw "Externally changed file preserved: $key"}
    if($prior.oldSHA256 -and (Get-TrcHash (Get-TrcPath $Root $prior.backup)) -ne $prior.oldSHA256){throw 'Original backup damaged'}
   }elseif($before -and $before -ne $new.sha256 -and $before -ne $catalog.legacyCore30[$key]){throw "Unrecognized existing file preserved: $key"}
   $op=@{path=$key;oldSHA256=$before;newSHA256=$new.sha256;payload=$new.payload}
   if($prior){$op.oldSHA256=$prior.oldSHA256;$op.backup=$prior.backup}
   elseif($before){$op.backup="TRC-manager/backups/$id/$key";Write-TrcAtomic $Root $op.backup ([IO.File]::ReadAllBytes((Get-TrcPath $Root $key)));if((Get-TrcHash (Get-TrcPath $Root $op.backup)) -ne $before){throw 'Backup changed while reading'}}
   $source=$null;$bytes=$null
   if($new){$source=Get-TrcPath $Bundle $new.payload}
   elseif($prior -and $prior.oldSHA256){$op.newSHA256=$prior.oldSHA256;$source=Get-TrcPath $Root $prior.backup}
   if($catalog.observationFiles.ContainsKey($key)){
    $op.modeVariants=@{};$modeAssets[$key]=@{OBSERVE=$catalog.observationFiles[$key];AUTOSKIP=$new}
    foreach($m in 'OBSERVE','AUTOSKIP'){
     $v=$modeAssets[$key][$m];$cache="TRC-manager/variants/$id/$m/$key"
     Write-TrcAtomic $Root $cache ([IO.File]::ReadAllBytes((Get-TrcPath $Bundle $v.payload)))
     if((Get-TrcHash (Get-TrcPath $Root $cache)) -ne $v.sha256){throw 'Variant cache verification failed'}
     $op.modeVariants[$m]=@{path=$cache;sha256=$v.sha256}
    }
    $op.newSHA256=$op.modeVariants[$Mode].sha256;$source=Get-TrcPath $Root $op.modeVariants[$Mode].path
   }
   if($key -eq 'TRC-loader.mode'){$bytes=[Text.Encoding]::ASCII.GetBytes("TRC1`n$Mode`n");$op.newSHA256=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()}
   $snapshot="TRC-manager/recovery/$id/$key"
   if($before){Write-TrcAtomic $Root $snapshot ([IO.File]::ReadAllBytes((Get-TrcPath $Root $key)));if((Get-TrcHash (Get-TrcPath $Root $snapshot)) -ne $before){throw 'Snapshot changed while reading'}}
   $changes+=@{path=$key;before=$before;after=$op.newSHA256;snapshot=$snapshot;source=$source;bytes=$bytes};$ops+=$op
  }
  $pending=@{id='TRC-Install-Transaction';root=$rootPath;previous=$previous;operations=@($changes|ForEach-Object {@{path=$_.path;before=$_.before;after=$_.after;snapshot=$_.snapshot}})}
  Write-TrcAtomic $Root 'TRC-manager/install-pending.json' ([Text.Encoding]::UTF8.GetBytes(($pending|ConvertTo-Json -Depth 30)))
  try{
   foreach($change in $changes){
    Assert-TrcClosed
    if($change.path -eq 'mods/gooey_scenes/scorebug_broadcast.iff'){Assert-TrcScoreboardFree $Root}
    if((Get-TrcHash (Get-TrcPath $Root $change.path)) -ne $change.before){throw 'File changed during install'}
    if($change.after){
     $data=if($null -ne $change.bytes){$change.bytes}else{[IO.File]::ReadAllBytes($change.source)}
     if([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([byte[]]$data)).ToLowerInvariant() -ne $change.after){throw 'Payload changed during install'}
     Write-TrcAtomic $Root $change.path $data
    }else{$dest=Get-TrcPath $Root $change.path;if(Test-Path -LiteralPath $dest){Remove-Item -LiteralPath $dest}}
    if((Get-TrcHash (Get-TrcPath $Root $change.path)) -ne $change.after){throw 'Installed hash mismatch'}
   }
   $state=@{format=1;id=$catalog.id;root=$rootPath;bundle=[IO.Path]::GetFullPath($Bundle);release=$catalog.release;transaction=$id;status=$(if($Mode -eq 'AUTOSKIP'){'installed-autoskip'}else{'installed-observation'});operations=$ops;modeAssets=$modeAssets;courts=$selectedCourts}
   Save-TrcState $Root $state
   Remove-Item -LiteralPath (Get-TrcPath $Root 'TRC-manager/install-pending.json')
   return $state
  }catch{$failure=$_;try{Repair-TrcInstall $Root}catch{throw "Install stopped; recovery pending. $failure / $_"};throw "Install failed; previous installation restored. $failure"}
 }
}
