$ErrorActionPreference='Stop'
function Get-TrcHash([string]$Path){if(Test-Path -LiteralPath $Path -PathType Leaf){return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()};return $null}
function Assert-TrcFlowNotRejected([string]$Hash){
 # Rejected artifacts must never be reactivated just because their catalog
 # hashes agree. OBSERVE and restoration remain available for existing installs.
 if($Hash -in @(
  'ac423c875948e43fa9df94bce0180b9eabd12fbb92deb9afecd1c5766dff45c1', # v4/v5 partial studio lifecycle: black screen
  '1b1a51ab741ee5ec751f93465b31c9ba6910949d5651567031850bc1ee83cf3f', # v6 malformed group references
  'e678646ca94f3dc8480be040c467567dc2e0a4dfe5fc5658ec7f1f0eb3efe58e'  # v7 quarter crash
 )){throw 'This presentation build was rejected after a crash or black-screen failure. Keep OBSERVE enabled; do not reinstall or reactivate this candidate.'}
}
function Get-TrcPath([string]$Root,[string]$Relative){
 if([IO.Path]::IsPathRooted($Relative) -or $Relative.Contains(':')){throw "Invalid relative path: $Relative"}
 if(@($Relative -split '[/\\]'|Where-Object {$_ -in @('.','..')}).Count){throw "Relative traversal segment refused: $Relative"}
 $base=[IO.Path]::GetFullPath($Root).TrimEnd('\')+'\';$target=[IO.Path]::GetFullPath((Join-Path $base $Relative))
 if(!$target.StartsWith($base,[StringComparison]::OrdinalIgnoreCase)){throw "Path escapes installation: $Relative"}
 $cursor=$target
 while($cursor.Length -ge $base.TrimEnd('\').Length){
  if(Test-Path -LiteralPath $cursor){if((Get-Item -LiteralPath $cursor -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw "Linked path refused: $cursor"}}
  $parent=Split-Path $cursor -Parent;if(!$parent -or $parent -eq $cursor){break};$cursor=$parent
 }
 return $target
}
function Assert-TrcClosed {
 # EasyAntiCheat_EOS is a shared background service, not an open 2K game.
 # Leave that service untouched. Block the game and the protected launch phase.
 $running=@(Get-Process -ErrorAction Stop|Where-Object {$_.ProcessName -match '^(NBA2K27(?:_.*)?|start_protected_game)$'})
 if($running.Count){throw 'Close the game before changing TRC. No process or security setting will be changed by this manager.'}
}
function Get-TrcEngineOverlay([string]$Root){
 # Engine keeps either "overlayHash stock" or "overlayHash originalHash".
 # The second form must have a matching backup beside the live scoreboard.
 $relative='mods/gooey_scenes/scorebug_broadcast.iff'
 $marker=Get-TrcPath $Root ($relative+'.trc-state')
 $original=Get-TrcPath $Root ($relative+'.trc-original')
 $recovery='Open TRC Engine and close it normally to recover the scoreboard. Manager will preserve the files.'
 if(!(Test-Path -LiteralPath $marker)){
  if(Test-Path -LiteralPath $original){throw "Engine backup has no state file. $recovery"}
  return
 }
 $item=Get-Item -LiteralPath $marker -Force
 if($item.PSIsContainer -or $item.Length -gt 256){throw "Invalid Engine state. $recovery"}
 $pair=[IO.File]::ReadAllText($marker).Trim() -split '\s+'
 if($pair.Count -ne 2 -or $pair[0] -notmatch '^[a-f0-9]{64}$' -or $pair[1] -notmatch '^(stock|[a-f0-9]{64})$'){
  throw "Unrecognized Engine state. $recovery"
 }
 if((Get-TrcHash (Get-TrcPath $Root $relative)) -ne $pair[0]){throw "Engine scoreboard changed. $recovery"}
 $baseHash=$null
 if($pair[1] -eq 'stock'){
  if(Test-Path -LiteralPath $original){throw "Unexpected Engine backup for a stock scoreboard. $recovery"}
 }else{
  $baseHash=Get-TrcHash $original
  if($baseHash -ne $pair[1]){throw "Engine scoreboard backup is missing or changed. $recovery"}
 }
 return @{relative=$relative;overlayHash=$pair[0];baseHash=$baseHash}
}
function Assert-TrcScoreboardFree([string]$Root){
 if(Get-TrcEngineOverlay $Root){
  throw 'TRC Engine still owns the scoreboard. Close Engine normally before retrying. Reopen and close it if recovery is needed.'
 }
}
function Write-TrcAtomic([string]$Root,[string]$Relative,[byte[]]$Bytes){
 $path=Get-TrcPath $Root $Relative;[IO.Directory]::CreateDirectory((Split-Path $path -Parent))|Out-Null
 $temp=Get-TrcPath $Root ($Relative+'.trc-'+[Guid]::NewGuid().ToString('N')+'.tmp')
 try{[IO.File]::WriteAllBytes($temp,$Bytes);[IO.File]::Move($temp,$path,$true)}finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp}}
}
function Save-TrcState([string]$Root,$State){Write-TrcAtomic $Root 'TRC-manager/state.json' ([Text.Encoding]::UTF8.GetBytes(($State|ConvertTo-Json -Depth 20)))}
function Get-TrcPlan([string]$Root,[string]$Bundle,[switch]$InspectOnly){
 $rootPath=(Resolve-Path -LiteralPath $Root).Path;$bundlePath=(Resolve-Path -LiteralPath $Bundle).Path
 $overlay=Get-TrcEngineOverlay $rootPath
 if($overlay -and !$InspectOnly){throw 'Close TRC Engine normally before installing the scoreboard.'}
 $catalog=Get-Content -LiteralPath (Join-Path $bundlePath 'catalog.json') -Raw|ConvertFrom-Json -AsHashtable
 if($catalog.format -ne 1 -or $catalog.id -ne 'TRC-Custom-Loader'){throw 'Unknown TRC bundle'}
 if($catalog.files.ContainsKey('mods/maingameflow.iff')){Assert-TrcFlowNotRejected $catalog.files['mods/maingameflow.iff'].sha256}
 if((Get-TrcHash (Get-TrcPath $rootPath 'NBA2K27.exe')) -ne $catalog.exeSHA256){throw 'This game executable is not the validated build. Nothing changed.'}
 foreach($r in $catalog.files.GetEnumerator()){
  if($r.Key -notmatch '^mods/' -and $r.Key -notin @('version.dll','trc_presentation.dll','TRC-loader.mode')){throw "Unsupported installation target: $($r.Key)"}
  $source=Get-TrcPath $bundlePath $r.Value.payload
  if((Get-TrcHash $source) -ne $r.Value.sha256){throw "Bundle verification failed: $($r.Key)"}
 }
 # Optional clean presentation asset for genuine observation-mode comparisons.
 # Each variant is verified before it can enter the installation journal.
 $modeAssets=@{}
 if($catalog.ContainsKey('observationFiles')){
  foreach($r in $catalog.observationFiles.GetEnumerator()){
   if($r.Key -ne 'mods/maingameflow.iff' -or !$catalog.files.ContainsKey($r.Key)){throw 'Unsupported observation variant'}
   if((Get-TrcHash (Get-TrcPath $bundlePath $r.Value.payload)) -ne $r.Value.sha256){throw 'Observation variant verification failed'}
   $modeAssets[$r.Key]=@{OBSERVE=$r.Value;AUTOSKIP=$catalog.files[$r.Key]}
  }
 }
 $keys=@($catalog.files.Keys)+@($catalog.legacyCore30.Keys)|Sort-Object -Unique;$operations=@()
 foreach($key in $keys){
  if($catalog.legacyCore30.ContainsKey($key) -and $key -notmatch '^mods/'){throw 'Legacy rollback target must be a mod asset'}
  $current=Get-TrcHash (Get-TrcPath $rootPath $key);$new=$catalog.files[$key]
  if($InspectOnly -and $overlay -and $key -eq $overlay.relative){$current=$overlay.baseHash}
  if(!$current -and !$new){continue}
  if($current -and $current -ne $new.sha256 -and $current -ne $catalog.legacyCore30[$key]){throw "Unrecognized existing file; preserved: $key"}
  if($current -eq $new.sha256 -and $key -ne 'TRC-loader.mode'){continue}
  $operations+=@{path=$key;oldSHA256=$current;newSHA256=$new.sha256;payload=$new.payload}
 }
 # An already-identical asset still needs a journal entry if modes can change it.
 foreach($key in $modeAssets.Keys){if(!@($operations|Where-Object path -eq $key).Count){$new=$catalog.files[$key];$operations+=@{path=$key;oldSHA256=(Get-TrcHash (Get-TrcPath $rootPath $key));newSHA256=$new.sha256;payload=$new.payload}}}
 return @{format=1;id=$catalog.id;root=$rootPath;bundle=$bundlePath;status='planned';operations=$operations;modeAssets=$modeAssets}
}
function Get-TrcLockName([string]$Root){
 $canonical=(Resolve-Path -LiteralPath $Root).Path.TrimEnd('\','/').ToUpperInvariant()
 $digest=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($canonical)))
 return 'Local\TRC-Manager-'+$digest
}
function Invoke-TrcLocked([string]$Root,[scriptblock]$Action){
 $mutex=[Threading.Mutex]::new($false,(Get-TrcLockName $Root));$owned=$false
 try{
  try{$owned=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$owned=$true}
  if(!$owned){throw 'Another TRC manager operation is in progress for this installation. Nothing changed.'}
  & $Action
 }finally{if($owned){$mutex.ReleaseMutex()};$mutex.Dispose()}
}
function Restore-Trc([string]$Root){Invoke-TrcLocked $Root {Restore-TrcUnlocked $Root}}
function Install-Trc([string]$Root,[string]$Bundle){Invoke-TrcLocked $Root {Install-TrcUnlocked $Root $Bundle}}
function Set-TrcMode([string]$Root,[ValidateSet('OBSERVE','AUTOSKIP')][string]$Mode){Invoke-TrcLocked $Root {Set-TrcModeUnlocked $Root $Mode}}
function Restore-TrcUnlocked([string]$Root){
 Assert-TrcClosed
 Assert-TrcScoreboardFree $Root
 $statePath=Get-TrcPath $Root 'TRC-manager/state.json'
 if(!(Test-Path -LiteralPath $statePath)){throw 'No TRC installation journal found'}
 $s=Get-Content -LiteralPath $statePath -Raw|ConvertFrom-Json -AsHashtable
 if($s.id -ne 'TRC-Custom-Loader' -or $s.root -ne (Resolve-Path -LiteralPath $Root).Path){throw 'Journal installation mismatch'}
 # Inspect the entire rollback first, before changing any file.
 foreach($op in $s.operations){
  if($op.path -notmatch '^mods/' -and $op.path -notin @('version.dll','trc_presentation.dll','TRC-loader.mode')){throw 'Unsupported rollback target'}
  $hash=Get-TrcHash (Get-TrcPath $Root $op.path)
  $allowed=@($op.oldSHA256,$op.newSHA256)+@($op.acceptedNewHashes)
  if($hash -notin $allowed){throw "File changed outside TRC; rollback stopped: $($op.path)"}
  if($op.oldSHA256 -and (Get-TrcHash (Get-TrcPath $Root $op.backup)) -ne $op.oldSHA256){throw "Backup verification failed: $($op.path)"}
 }
 foreach($op in $s.operations){
  if($op.path -eq 'mods/gooey_scenes/scorebug_broadcast.iff'){Assert-TrcClosed;Assert-TrcScoreboardFree $Root}
  $hash=Get-TrcHash (Get-TrcPath $Root $op.path)
  if($hash -notin (@($op.oldSHA256,$op.newSHA256)+@($op.acceptedNewHashes))){throw "File changed during rollback: $($op.path)"}
  if($op.oldSHA256){Write-TrcAtomic $Root $op.path ([IO.File]::ReadAllBytes((Get-TrcPath $Root $op.backup)))}
  else{$p=Get-TrcPath $Root $op.path;if(Test-Path -LiteralPath $p){Remove-Item -LiteralPath $p}}
 }
 $s.status='restored';Save-TrcState $Root $s
 return $s
}
function Install-TrcUnlocked([string]$Root,[string]$Bundle){
 Assert-TrcClosed
 $journal=Get-TrcPath $Root 'TRC-manager/state.json'
 if(Test-Path -LiteralPath $journal){$previous=Get-Content -LiteralPath $journal -Raw|ConvertFrom-Json;if($previous.status -ne 'restored'){throw 'TRC already has an active installation journal. Restore it before installing another build.'}}
 $s=Get-TrcPlan $Root $Bundle;$id=[Guid]::NewGuid().ToString('N');$s.transaction=$id
 foreach($op in $s.operations){
  if($op.oldSHA256){$op.backup='TRC-manager/backups/'+$id+'/'+$op.path;Write-TrcAtomic $Root $op.backup ([IO.File]::ReadAllBytes((Get-TrcPath $Root $op.path)));if((Get-TrcHash (Get-TrcPath $Root $op.backup)) -ne $op.oldSHA256){throw 'Backup changed while reading'}}
  if($s.modeAssets.ContainsKey($op.path)){
   $op.modeVariants=@{}
   foreach($mode in @('OBSERVE','AUTOSKIP')){
    $variant=$s.modeAssets[$op.path][$mode];$cache='TRC-manager/variants/'+$id+'/'+$mode+'/'+$op.path
    Write-TrcAtomic $Root $cache ([IO.File]::ReadAllBytes((Get-TrcPath $Bundle $variant.payload)))
    if((Get-TrcHash (Get-TrcPath $Root $cache)) -ne $variant.sha256){throw 'Mode variant changed while caching'}
    $op.modeVariants[$mode]=@{path=$cache;sha256=$variant.sha256}
   }
  }
 }
 $s.status='prepared';Save-TrcState $Root $s
 try{
  foreach($op in $s.operations){
   if($op.path -eq 'mods/gooey_scenes/scorebug_broadcast.iff'){Assert-TrcClosed;Assert-TrcScoreboardFree $Root}
   $dest=Get-TrcPath $Root $op.path
   if((Get-TrcHash $dest) -ne $op.oldSHA256){throw "File changed during installation: $($op.path)"}
   if($op.newSHA256){Write-TrcAtomic $Root $op.path ([IO.File]::ReadAllBytes((Get-TrcPath $Bundle $op.payload)))}
   elseif(Test-Path -LiteralPath $dest){Remove-Item -LiteralPath $dest}
   if((Get-TrcHash $dest) -ne $op.newSHA256){throw "Install verification failed: $($op.path)"}
  }
  $s.status='installed-observation';Save-TrcState $Root $s
  if($s.modeAssets.Count){Set-TrcMode $Root OBSERVE;$s=Get-Content -LiteralPath $journal -Raw|ConvertFrom-Json -AsHashtable}
  return $s
 }catch{$reason=$_;try{Restore-Trc $Root|Out-Null}catch{throw "Installation stopped. Automatic rollback also stopped to preserve changed files. $reason / $_"};throw $reason}
}
function Set-TrcModeUnlocked([string]$Root,[ValidateSet('OBSERVE','AUTOSKIP')][string]$Mode){
 Assert-TrcClosed
 $path=Get-TrcPath $Root 'TRC-manager/state.json';$s=Get-Content -LiteralPath $path -Raw|ConvertFrom-Json -AsHashtable
 if($s.id -ne 'TRC-Custom-Loader' -or $s.root -ne (Resolve-Path -LiteralPath $Root).Path){throw 'Journal installation mismatch'}
 if($s.status -notin @('installed-observation','installed-autoskip')){throw 'Install TRC before changing its mode'}
 $op=@($s.operations|Where-Object path -eq 'TRC-loader.mode');if($op.Count -ne 1){throw 'Mode journal entry missing'}
 $bytes=[Text.Encoding]::ASCII.GetBytes("TRC1`n$Mode`n");$hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()
 $current=Get-TrcHash (Get-TrcPath $Root 'TRC-loader.mode')
 if($current -notin (@($op[0].newSHA256)+@($op[0].acceptedNewHashes))){throw 'Mode marker changed outside TRC'}
 $previousMarker=[IO.File]::ReadAllBytes((Get-TrcPath $Root 'TRC-loader.mode'))
 if([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($previousMarker)).ToLowerInvariant() -ne $current){throw 'Mode marker changed while reading'}
 $previousStatus=$s.status
 $assetWrites=@()
 foreach($asset in $s.operations){
  if(!$asset.ContainsKey('modeVariants')){continue}
  if($asset.path -ne 'mods/maingameflow.iff'){throw 'Unsupported mode-managed asset'}
  $variant=$asset.modeVariants[$Mode]
  if($Mode -eq 'AUTOSKIP'){Assert-TrcFlowNotRejected $variant.sha256}
  $cachePrefix='TRC-manager/variants/'+$s.transaction+'/'+$Mode+'/'
  if(!$variant.path.StartsWith($cachePrefix,[StringComparison]::Ordinal)){throw 'Mode variant cache mismatch'}
  if((Get-TrcHash (Get-TrcPath $Root $variant.path)) -ne $variant.sha256){throw 'Mode variant cache verification failed'}
  $assetHash=Get-TrcHash (Get-TrcPath $Root $asset.path)
  if($assetHash -notin (@($asset.newSHA256)+@($asset.acceptedNewHashes))){throw 'Presentation asset changed outside TRC'}
  $asset.acceptedNewHashes=@($asset.acceptedNewHashes)+@($variant.sha256)|Sort-Object -Unique
  $previousBytes=[IO.File]::ReadAllBytes((Get-TrcPath $Root $asset.path))
  if([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($previousBytes)).ToLowerInvariant() -ne $assetHash){throw 'Presentation asset changed while reading'}
  $assetWrites+=@{path=$asset.path;bytes=[IO.File]::ReadAllBytes((Get-TrcPath $Root $variant.path));sha256=$variant.sha256;previous=$assetHash;previousBytes=$previousBytes}
 }
 $op[0].acceptedNewHashes=@($op[0].acceptedNewHashes)+@($hash)|Sort-Object -Unique
 $s.status='mode-switching'
 Save-TrcState $Root $s # Interrupted switches must not advertise a completed mode.
 try{
  foreach($write in $assetWrites){
   if((Get-TrcHash (Get-TrcPath $Root $write.path)) -ne $write.previous){throw 'Presentation asset changed during mode switch'}
   Write-TrcAtomic $Root $write.path $write.bytes
   if((Get-TrcHash (Get-TrcPath $Root $write.path)) -ne $write.sha256){throw 'Mode asset verification failed'}
  }
  if((Get-TrcHash (Get-TrcPath $Root 'TRC-loader.mode')) -ne $current){throw 'Mode marker changed during switch'}
  Write-TrcAtomic $Root 'TRC-loader.mode' $bytes
  if((Get-TrcHash (Get-TrcPath $Root 'TRC-loader.mode')) -ne $hash){throw 'Mode marker verification failed'}
  $s.status=if($Mode -eq 'AUTOSKIP'){'installed-autoskip'}else{'installed-observation'};Save-TrcState $Root $s
 }catch{
  $switchFailure=$_
  try{
   $markerNow=Get-TrcHash (Get-TrcPath $Root 'TRC-loader.mode')
   if($markerNow -eq $hash -and $markerNow -ne $current){Write-TrcAtomic $Root 'TRC-loader.mode' $previousMarker}
   elseif($markerNow -ne $current){throw 'Mode marker changed outside the interrupted switch'}
   foreach($write in $assetWrites){
    $assetNow=Get-TrcHash (Get-TrcPath $Root $write.path)
    if($assetNow -eq $write.sha256 -and $assetNow -ne $write.previous){Write-TrcAtomic $Root $write.path $write.previousBytes}
    elseif($assetNow -ne $write.previous){throw 'Presentation asset changed outside the interrupted switch'}
    if((Get-TrcHash (Get-TrcPath $Root $write.path)) -ne $write.previous){throw 'Mode rollback verification failed'}
   }
   if((Get-TrcHash (Get-TrcPath $Root 'TRC-loader.mode')) -ne $current){throw 'Marker rollback verification failed'}
   $s.status=$previousStatus;Save-TrcState $Root $s
  }catch{throw "Mode switch and recovery stopped; use Restore before launching. Changed files were preserved. $switchFailure / $_"}
  throw "Mode switch failed; the previous mode was restored. $switchFailure"
 }
}
