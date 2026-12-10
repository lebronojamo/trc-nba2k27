param([switch]$ValidateOnly,[string]$ManagerHome=$PSScriptRoot)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'manager-update.ps1')
$version='v17.0.2'
$candidateBuild=$false
if(Test-Path (Join-Path $PSScriptRoot 'release.json')){$releaseInfo=Get-Content (Join-Path $PSScriptRoot 'release.json') -Raw|ConvertFrom-Json;$version=$releaseInfo.version;$candidateBuild=[bool]$releaseInfo.candidate}
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type 'public sealed class TrcCourtChoice { public string id {get;set;} public string name {get;set;} public TrcCourtChoice(string id,string name){this.id=id;this.name=name;} public override string ToString(){return name;} }'
[Windows.Forms.Application]::EnableVisualStyles()
$form=[Windows.Forms.Form]::new();$form.Text="TRC Manager - $version";$form.Size=[Drawing.Size]::new(840,833);$form.StartPosition='CenterScreen';$form.MinimumSize=$form.Size
$form.Font=[Drawing.Font]::new('Segoe UI',10)
if($candidateBuild){$form.Text+=' - beta test build'}
$title=[Windows.Forms.Label]::new();$title.Text='TRC scoreboard and presentation controls';$title.Location=[Drawing.Point]::new(24,20);$title.Size=[Drawing.Size]::new(770,30);$title.Font=[Drawing.Font]::new('Segoe UI',15,[Drawing.FontStyle]::Bold);$form.Controls.Add($title)
$intro=[Windows.Forms.Label]::new();$intro.Text='Automatic Broadcast camera and shot feedback. Sharper scoreboard and shorter breaks. Install with 2K closed.';$intro.Location=[Drawing.Point]::new(24,60);$intro.Size=[Drawing.Size]::new(770,35);$form.Controls.Add($intro)
$path=[Windows.Forms.TextBox]::new();$path.Text='C:\Program Files (x86)\Steam\steamapps\common\NBA 2K27';$path.Location=[Drawing.Point]::new(24,105);$path.Size=[Drawing.Size]::new(640,28);$form.Controls.Add($path)
$browse=[Windows.Forms.Button]::new();$browse.Text='Choose folder';$browse.Location=[Drawing.Point]::new(675,103);$browse.Size=[Drawing.Size]::new(125,32);$form.Controls.Add($browse)
$browse.Add_Click({$dialog=[Windows.Forms.FolderBrowserDialog]::new();$dialog.Description='Choose the NBA 2K27 installation folder';if($dialog.ShowDialog() -eq 'OK'){$path.Text=$dialog.SelectedPath};$dialog.Dispose()})
$log=[Windows.Forms.TextBox]::new();$log.Multiline=$true;$log.ReadOnly=$true;$log.ScrollBars='Vertical';$log.Location=[Drawing.Point]::new(24,508);$log.Size=[Drawing.Size]::new(775,265);$log.Anchor='Top,Bottom,Left,Right';$form.Controls.Add($log)
$log.Text="Core 28 styling, HD 1/2/3-point animations, restored fonts and native call details.`r`n`r`nBroadcast camera and All Shots timing/coverage apply in both scoreboard-only and auto-skip modes during offline matches. Saved camera preferences and zoom stay unchanged.`r`n`r`nInstall all installs the scoreboard and enables auto-skip together. Update software downloads the latest stable GitHub release and updates an installed mod while preserving its mode. Beta test unlocks unstable releases with a code. Remove beta returns to stable and removes beta courts. Close 2K before updating.`r`n`r`nUse the official offline launch option and fatigue OFF. Sliders and game speed are not changed. Free-throw waits can still occur. Custom transition screens are removed.`r`n`r`nUse this manager on its own; do not apply Sigil packs alongside it. Restore NBA2K returns the files from before TRC was installed."
if(Test-Path (Join-Path $ManagerHome 'settings.json')){try{$path.Text=(Get-Content (Join-Path $ManagerHome 'settings.json') -Raw|ConvertFrom-Json).gameRoot}catch{}}
if(Test-Path (Join-Path $ManagerHome 'last-update.json')){try{$log.AppendText("`r`n`r`n"+(Get-Content (Join-Path $ManagerHome 'last-update.json') -Raw|ConvertFrom-Json).message)}catch{}}
$bundle=Join-Path $PSScriptRoot 'bundle'
function Invoke-UiAction([scriptblock]$Action){
 $form.UseWaitCursor=$true;$buttons|ForEach-Object{$_.Enabled=$false}
 try{& $Action}catch{$log.AppendText("`r`nStopped: $($_.Exception.Message)`r`n")}finally{$buttons|ForEach-Object{$_.Enabled=$true};$form.UseWaitCursor=$false}
}
$buttons=@();$names=@('Install all','Update software','Inspect','Scoreboard only','Enable auto-skip','Restore NBA2K','Beta test','Remove beta')
for($i=0;$i -lt $names.Count;$i++){$button=[Windows.Forms.Button]::new();$button.Text=$names[$i];$button.Location=[Drawing.Point]::new((24+($i%3)*260),(150+[math]::Floor($i/3)*43));$button.Size=[Drawing.Size]::new(253,38);$buttons+=$button;$form.Controls.Add($button)}
$courtGroup=[Windows.Forms.GroupBox]::new();$courtGroup.Text='Modern NBA courts - apply before starting 2K';$courtGroup.Location=[Drawing.Point]::new(24,288);$courtGroup.Size=[Drawing.Size]::new(775,205);$form.Controls.Add($courtGroup)
$courtScope=[Windows.Forms.ComboBox]::new();$courtScope.DropDownStyle='DropDownList';$courtScope.DisplayMember='name';$courtScope.Location=[Drawing.Point]::new(15,32);$courtScope.Size=[Drawing.Size]::new(290,30);$courtGroup.Controls.Add($courtScope)
$courtStyle=[Windows.Forms.ComboBox]::new();$courtStyle.DropDownStyle='DropDownList';$courtStyle.DisplayMember='name';$courtStyle.Location=[Drawing.Point]::new(15,74);$courtStyle.Size=[Drawing.Size]::new(290,30);$courtGroup.Controls.Add($courtStyle)
$courtPreview=[Windows.Forms.PictureBox]::new();$courtPreview.Visible=$false
$courtExplanation=[Windows.Forms.Label]::new();$courtExplanation.Location=[Drawing.Point]::new(335,32);$courtExplanation.Size=[Drawing.Size]::new(420,115);$courtExplanation.Text='Choose a venue and court design. Apply with 2K closed.';$courtGroup.Controls.Add($courtExplanation)
$courtNote=[Windows.Forms.Label]::new();$courtNote.Location=[Drawing.Point]::new(15,160);$courtNote.Size=[Drawing.Size]::new(500,35);$courtNote.Text='Home and native special variants. 2K selects the event court.';$courtGroup.Controls.Add($courtNote)
$applyCourts=[Windows.Forms.Button]::new();$applyCourts.Text='Apply courts';$applyCourts.Location=[Drawing.Point]::new(15,116);$applyCourts.Size=[Drawing.Size]::new(140,34);$courtGroup.Controls.Add($applyCourts)
$restoreCourts=[Windows.Forms.Button]::new();$restoreCourts.Text='Restore courts';$restoreCourts.Location=[Drawing.Point]::new(165,116);$restoreCourts.Size=[Drawing.Size]::new(140,34);$courtGroup.Controls.Add($restoreCourts)
$buttons+=@($applyCourts,$restoreCourts)
$courtScope.Items.Add([TrcCourtChoice]::new('nba','All NBA team venues'))|Out-Null
$courtScope.SelectedIndex=0
try{$courtCatalog=Read-TrcCourtCatalog $bundle;if($courtCatalog){foreach($entry in $courtCatalog.courts|Sort-Object name){$courtScope.Items.Add([TrcCourtChoice]::new($entry.id,$entry.name))|Out-Null}}else{$courtNote.Text='Court collection is not included in this build.'}}catch{$courtNote.Text='Court collection could not be verified.';$log.AppendText("`r`n$($_.Exception.Message)")}
function Refresh-CourtStyles {
 $prior=if($courtStyle.SelectedItem){$courtStyle.SelectedItem.id}else{'authentic'}
 $courtStyle.Items.Clear()
 if($courtCatalog -and $courtScope.SelectedItem){foreach($entry in Get-TrcCourtStyles $courtCatalog $courtScope.SelectedItem.id){$courtStyle.Items.Add([TrcCourtChoice]::new($entry.id,$entry.name))|Out-Null}}
 for($n=0;$n -lt $courtStyle.Items.Count;$n++){if($courtStyle.Items[$n].id -eq $prior){$courtStyle.SelectedIndex=$n;break}}
 if($courtStyle.SelectedIndex -lt 0 -and $courtStyle.Items.Count){$courtStyle.SelectedIndex=0}
}
$courtScope.Add_SelectedIndexChanged({Refresh-CourtStyles})
$courtStyle.Add_SelectedIndexChanged({
 if($courtStyle.SelectedItem){
  $courtExplanation.Text=if($courtStyle.SelectedItem.id -like 'force-*'){"$($courtStyle.SelectedItem.name)`r`n`r`nUse each selected home team's design in its modern floor slots. Apply Automatic to let 2K choose again."}else{'Automatic: 2K chooses the home team court and event variant, with TRC league logos.'}
  $courtNote.Text='Only designs available for every selected venue are listed.'
 }
})
Refresh-CourtStyles
if(!$courtCatalog){$courtGroup.Visible=$false;$form.MinimumSize=[Drawing.Size]::new(840,613);$form.Size=$form.MinimumSize;$log.Location=[Drawing.Point]::new(24,288);$log.Size=[Drawing.Size]::new(775,265)}
function Start-CourtAction([string]$SelectedStyle){
 try{
  Assert-TrcClosed;Save-UiSettings
  $script:updateResult='update-results/'+[Guid]::NewGuid().ToString('N')+'.json'
  $psi=[Diagnostics.ProcessStartInfo]::new();$psi.FileName=Join-Path $PSScriptRoot 'runtime/pwsh.exe';$psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
  foreach($arg in @('-NoLogo','-NoProfile','-File',(Join-Path $PSScriptRoot 'court-worker.ps1'),'-Root',$path.Text,'-Bundle',$bundle,'-Style',$SelectedStyle,'-Court',$courtScope.SelectedItem.id,'-ManagerHome',$ManagerHome,'-Result',$script:updateResult)){$psi.ArgumentList.Add($arg)}
  $script:updateProcess=[Diagnostics.Process]::Start($psi)
  $buttons|ForEach-Object{$_.Enabled=$false};$browse.Enabled=$false;$path.Enabled=$false;$courtScope.Enabled=$false;$courtStyle.Enabled=$false
  $courtNote.Text='Preparing and verifying selected courts. Please keep 2K closed.'
  $log.AppendText("`r`n$($courtNote.Text) The first application can take a few minutes.`r`n");$timer.Start()
 }catch{$log.AppendText("`r`nCourt change stopped: $($_.Exception.Message)`r`n")}
}
$applyCourts.Add_Click({if($courtStyle.SelectedItem){Start-CourtAction $courtStyle.SelectedItem.id}else{$log.AppendText("`r`nNo court styles are available.`r`n")}})
$restoreCourts.Add_Click({Start-CourtAction stock})
function Save-UiSettings {Write-TrcAtomic $ManagerHome 'settings.json' ([Text.Encoding]::UTF8.GetBytes((@{gameRoot=$path.Text}|ConvertTo-Json)))}
$buttons[0].Add_Click({Invoke-UiAction {Install-TrcAll $path.Text $bundle|Out-Null;Save-UiSettings;$log.AppendText("`r`nInstalled scoreboard and enabled auto-skip. Ready for the next offline game start.`r`n")}})
$script:updateProcess=$null;$script:updateResult=$null
$timer=[Windows.Forms.Timer]::new();$timer.Interval=500
function Start-SoftwareUpdate([ValidateSet('Stable','Beta','RemoveBeta')][string]$Channel='Stable',[string]$BetaCode=''){
 try{
  if($Channel -eq 'Beta' -and !(Test-TrcBetaCode $BetaCode)){throw 'Incorrect beta access code'}
  Assert-TrcClosed;Save-UiSettings
  $script:updateResult='update-results/'+[Guid]::NewGuid().ToString('N')+'.json'
  $psi=[Diagnostics.ProcessStartInfo]::new();$psi.FileName=Join-Path $PSScriptRoot 'runtime/pwsh.exe';$psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
  foreach($arg in @('-NoLogo','-NoProfile','-File',(Join-Path $PSScriptRoot 'update-worker.ps1'),'-ManagerHome',$ManagerHome,'-Root',$path.Text,'-Current',$version,'-Result',$script:updateResult,'-Channel',$Channel)){$psi.ArgumentList.Add($arg)}
  $psi.RedirectStandardInput=($Channel -eq 'Beta')
  $script:updateProcess=[Diagnostics.Process]::Start($psi)
  if($Channel -eq 'Beta'){$script:updateProcess.StandardInput.Write($BetaCode);$script:updateProcess.StandardInput.Close()}
  $buttons|ForEach-Object{$_.Enabled=$false};$browse.Enabled=$false;$path.Enabled=$false;$courtScope.Enabled=$false;$courtStyle.Enabled=$false
  $log.AppendText("`r`nChecking GitHub ($Channel) and downloading/verifying the selected release. This can take a few minutes...`r`n");$timer.Start()
 }catch{$log.AppendText("`r`nUpdate stopped: $($_.Exception.Message)`r`n")}finally{$BetaCode=$null}
}
$buttons[1].Add_Click({Start-SoftwareUpdate Stable})
$buttons[6].Add_Click({
 $dialog=[Windows.Forms.Form]::new();$dialog.Text='Beta test access';$dialog.ClientSize=[Drawing.Size]::new(420,170);$dialog.StartPosition='CenterParent';$dialog.FormBorderStyle='FixedDialog';$dialog.MaximizeBox=$false;$dialog.MinimizeBox=$false
 $label=[Windows.Forms.Label]::new();$label.Text='Unstable releases may have bugs. Enter the beta code.';$label.Location=[Drawing.Point]::new(15,15);$label.Size=[Drawing.Size]::new(390,40);$dialog.Controls.Add($label)
 $entry=[Windows.Forms.TextBox]::new();$entry.UseSystemPasswordChar=$true;$entry.Location=[Drawing.Point]::new(15,65);$entry.Size=[Drawing.Size]::new(390,25);$dialog.Controls.Add($entry)
 $unlock=[Windows.Forms.Button]::new();$unlock.Text='Continue';$unlock.Location=[Drawing.Point]::new(195,115);$unlock.DialogResult='OK';$dialog.Controls.Add($unlock)
 $cancel=[Windows.Forms.Button]::new();$cancel.Text='Cancel';$cancel.Location=[Drawing.Point]::new(290,115);$cancel.DialogResult='Cancel';$dialog.Controls.Add($cancel);$dialog.AcceptButton=$unlock;$dialog.CancelButton=$cancel
 try{if($dialog.ShowDialog($form) -eq 'OK'){if(Test-TrcBetaCode $entry.Text){Start-SoftwareUpdate Beta $entry.Text}else{$log.AppendText("`r`nIncorrect beta access code. Nothing changed.`r`n")}}}finally{$entry.Clear();$dialog.Dispose()}
})
$buttons[7].Add_Click({Start-SoftwareUpdate RemoveBeta})
$timer.Add_Tick({
 if($script:updateProcess -and $script:updateProcess.HasExited){
  $timer.Stop();$script:updateProcess.Dispose();$script:updateProcess=$null
  $buttons|ForEach-Object{$_.Enabled=$true};$browse.Enabled=$true;$path.Enabled=$true;$courtScope.Enabled=$true;$courtStyle.Enabled=$true
  try{
   $r=Get-Content -LiteralPath (Get-TrcPath $ManagerHome $script:updateResult) -Raw|ConvertFrom-Json
   $log.AppendText("`r`n$($r.message)`r`n")
   if($r.status -eq 'courts-applied'){$courtNote.Text="Court change complete. $($r.selectedVenues) venues have custom courts."}
   if($r.status -eq 'error'){$courtNote.Text='Operation stopped. See details below.'}
   if($r.status -in @('updated','software-only')){
    $psi=[Diagnostics.ProcessStartInfo]::new();$psi.FileName=Join-Path $ManagerHome 'TRC Manager.exe';$psi.UseShellExecute=$false
    [Diagnostics.Process]::Start($psi)|Out-Null;$form.Close()
   }
  }catch{$log.AppendText("`r`nUpdate did not finish: $($_.Exception.Message). The previous software files remain available.`r`n")}
 }
})
$form.Add_FormClosing({param($sender,$eventArgs) if($script:updateProcess -and !$script:updateProcess.HasExited){$eventArgs.Cancel=$true;$log.AppendText("`r`nPlease let the update finish before closing the manager.`r`n")}})
$buttons[2].Add_Click({Invoke-UiAction {$s=Read-TrcInstallation $path.Text;if($s -and $s.status -ne 'restored'){foreach($op in $s.operations){if((Get-TrcHash (Get-TrcPath $path.Text $op.path)) -notin (@($op.newSHA256)+@($op.acceptedNewHashes))){throw "Changed installed file: $($op.path)"}};$log.AppendText("`r`nInstalled files verified. State: $($s.status).`r`n")}else{$p=Get-TrcPlan $path.Text $bundle;$log.AppendText("`r`nReady to install. $($p.operations.Count) managed file operations.`r`n")}}})
$buttons[3].Add_Click({Invoke-UiAction {Install-TrcAll $path.Text $bundle OBSERVE|Out-Null;Save-UiSettings;$log.AppendText("`r`nScoreboard installed; automatic skipping disabled.`r`n")}})
$buttons[4].Add_Click({Invoke-UiAction {Set-TrcMode $path.Text AUTOSKIP;$log.AppendText("`r`nAuto-skip enabled for the next offline game start.`r`n")}})
$restoreTip=[Windows.Forms.ToolTip]::new();$restoreTip.SetToolTip($buttons[5],'Restores pre-TRC backups. Earlier mods may return; this is not a verified clean-game reinstall.')
$buttons[5].Add_Click({Invoke-UiAction {
 Invoke-TrcLocked $path.Text {Repair-TrcInstall $path.Text;Restore-Trc $path.Text|Out-Null}
 $report=Get-TrcRestoreReport $path.Text
 $log.AppendText("`r`n$($report.message)`r`n")
 if($report.remainingPotentialOverrides.Count){$log.AppendText("Potential mod files still present ($($report.remainingPotentialOverrides.Count)); preserved for review:`r`n"+(@($report.remainingPotentialOverrides|Select-Object -First 20)-join "`r`n")+"`r`n")}
 else{$log.AppendText("No files found in the checked mod folders or common loader locations. This is not proof that every game file is stock.`r`n")}
}})
if($ValidateOnly){if($courtScope.Text -ne 'All NBA team venues'){throw 'Court scope label missing'};if($courtCatalog -and ($courtStyle.Items.Count -ne @(Get-TrcCourtStyles $courtCatalog $courtScope.SelectedItem.id).Count -or [string]::IsNullOrWhiteSpace($courtStyle.Text))){throw 'Court styles not displayed'};Write-Output ("Court selectors: $($courtScope.Text) / $($courtStyle.Text); $($courtScope.Items.Count) scopes, $($courtStyle.Items.Count) styles" );if($buttons.Count -ne 10){throw 'UI controls missing'};$create=[Windows.Forms.Control].GetMethod('CreateControl',[Reflection.BindingFlags]'Instance,NonPublic',$null,[type[]]@([bool]),$null);$create.Invoke($form,@($true))|Out-Null;$bitmap=[Drawing.Bitmap]::new($form.Width,$form.Height);try{$form.DrawToBitmap($bitmap,[Drawing.Rectangle]::new(0,0,$form.Width,$form.Height));$bitmap.Save((Join-Path $PSScriptRoot 'build/manager-preview.png'))}finally{$bitmap.Dispose();$timer.Dispose();if($courtPreview.Image){$courtPreview.Image.Dispose()};$form.Dispose()};'PASS: manager form constructs and renders without showing a window';return}
[void]$form.ShowDialog();$form.Dispose()
