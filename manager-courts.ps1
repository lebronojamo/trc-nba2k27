# Court assets share the installation transaction and original backups with the
# scoreboard. No process memory, gameplay settings or global textures are edited.
. (Join-Path $PSScriptRoot 'court-materializer.ps1')
function Read-TrcCourtCatalog([string]$Bundle){
 $file=Get-TrcPath $Bundle 'courts/catalog.json'
 if(!(Test-Path -LiteralPath $file)){return $null}
 $index=Get-Content -LiteralPath $file -Raw|ConvertFrom-Json -AsHashtable
 if($index.format -ne 1 -or $index.id -cne 'TRC-Courts'){throw 'Unknown court collection'}
 $ids=@{};$targets=@{}
 foreach($court in $index.courts){
  if($court.id -cnotmatch '^\d{3}$' -or $ids.ContainsKey($court.id)){throw 'Invalid or duplicate court identity'}
  $ids[$court.id]=$true
  foreach($target in $court.paths){
   if($target -cnotmatch '^mods/levels/(arena_\d{3}|floor_\d{3}[a-z0-9]*)_int_floor\.iff$' -or $targets.ContainsKey($target)){throw 'Invalid or duplicate court target'}
   $targets[$target]=$court.id
  }
 }
 $styles=@{}
 $retired=@{}
 foreach($id in @($index.retiredCourts)){
  if(!$id){continue}
  if($id -cnotmatch '^\d{3}$' -or $ids.ContainsKey($id) -or $retired.ContainsKey($id)){throw 'Invalid retired court identity'}
  $retired[$id]=$true
 }
 foreach($style in $index.styles){if($style.id -cnotmatch '^[a-z][a-z0-9-]{0,31}$' -or $styles.ContainsKey($style.id)){throw 'Invalid court style'};$styles[$style.id]=$true}
 if($index.styleMigrations){foreach($migration in $index.styleMigrations.GetEnumerator()){
  if($migration.Key -cnotmatch '^[a-z][a-z0-9-]{0,31}$' -or $styles.ContainsKey($migration.Key) -or !$styles.ContainsKey($migration.Value)){throw 'Invalid court style migration'}
 }}
 if(!$ids.Count -or !$styles.Count){throw 'Empty court collection'}
 return $index
}
function Add-TrcSelectedCourts([string]$Bundle,$Catalog,$Selection){
 if(!$Selection -or $Selection.Count -eq 0){return @{}}
 $index=Read-TrcCourtCatalog $Bundle
 if(!$index){throw 'This release does not contain the selected court collection; installation preserved'}
 if($index.exeSHA256 -ne $Catalog.exeSHA256){throw 'Court and loader build mismatch'}
 $normalized=@{}
 foreach($entry in $Selection.GetEnumerator()){
  # A declared retired venue returns to its saved original through the same
  # install transaction; unrelated missing selections still fail closed.
  if($entry.Key -cin @($index.retiredCourts)){continue}
  $styleId=$entry.Value
  if($index.styleMigrations -and $index.styleMigrations.ContainsKey($styleId)){$styleId=$index.styleMigrations[$styleId]}
  $court=@($index.courts|Where-Object id -CEQ $entry.Key)
  $style=@($index.styles|Where-Object id -CEQ $styleId)
  if($court.Count -ne 1 -or $style.Count -ne 1){throw "Unavailable court selection: $($entry.Key) / $($entry.Value)"}
  $files=$index.variants[$styleId][$entry.Key]
  if(!$files -or $files.Count -ne $court[0].paths.Count){throw 'Incomplete court variant'}
  foreach($target in $court[0].paths){
   $asset=$files[$target]
   if(!$asset -or $asset.sha256 -cnotmatch '^[a-f0-9]{64}$' -or $asset.payload -cnotmatch '^courts/(payload|cache)/[a-z0-9/_.,-]+\.iff$'){throw 'Invalid court payload descriptor'}
   if($Catalog.files.ContainsKey($target)){throw 'Court target overlaps core payload'}
   Get-TrcPath $Bundle $asset.payload|Out-Null
   $Catalog.files[$target]=Get-TrcMaterializedCourt $Bundle $asset
  }
  $normalized[$entry.Key]=$styleId
 }
 return $normalized
}
function Get-TrcCourtTargets($Index,[string]$Court='all'){
 if($Court -eq 'all'){return @($Index.courts.id)}
 if($Court -eq 'nba'){return @($Index.courts|Where-Object {$_.id -notin @('030','032')}|ForEach-Object id)}
 return @($Index.courts|Where-Object id -CEQ $Court|ForEach-Object id)
}
function Get-TrcCourtStyles($Index,[string]$Court='all'){
 $targets=@(Get-TrcCourtTargets $Index $Court)
 if(!$targets.Count){return @()}
 return @($Index.styles|Where-Object {
  $style=$_;$available=$true
  foreach($id in $targets){if(!$Index.variants[$style.id][$id]){$available=$false;break}}
  $available
 })
}
function Set-TrcCourts([string]$Root,[string]$Bundle,[string]$Style,[string]$Court='all'){
 # Hold the same lock across selection read and the complete install transaction.
 $courtGameRoot=$Root;$courtBundlePath=$Bundle;$requestedStyle=$Style;$requestedCourt=$Court
 Invoke-TrcLocked $courtGameRoot {
  Assert-TrcClosed;Repair-TrcInstall $courtGameRoot
  $installed=Read-TrcInstallation $courtGameRoot
  if(!$installed -or $installed.status -notin @('installed-observation','installed-autoskip')){throw 'Click Install all or Scoreboard only before applying courts'}
  $index=Read-TrcCourtCatalog $courtBundlePath;if(!$index){throw 'Court collection is not included in this build'}
  $selection=@{};if($installed.courts){foreach($entry in $installed.courts.GetEnumerator()){$selection[$entry.Key]=$entry.Value}}
  $targets=@(Get-TrcCourtTargets $index $requestedCourt)
  if(!$targets.Count){throw 'Unknown court'}
  if($requestedStyle -ne 'stock' -and !@($index.styles|Where-Object id -CEQ $requestedStyle).Count){throw 'Unknown court style'}
  if($requestedStyle -ne 'stock' -and !@(Get-TrcCourtStyles $index $requestedCourt|Where-Object id -CEQ $requestedStyle).Count){throw 'That court variant is not available for every selected venue. Choose an individual team or another variant.'}
  foreach($target in $targets){if($requestedStyle -eq 'stock'){$selection.Remove($target)}else{$selection[$target]=$requestedStyle}}
  $mode=if($installed.status -eq 'installed-observation'){'OBSERVE'}else{'AUTOSKIP'}
  Install-TrcAll $courtGameRoot $courtBundlePath $mode -CourtSelection $selection
 }
}
