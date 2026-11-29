$ErrorActionPreference='Stop'
try{
 $homePath=$PSScriptRoot;$appPath=$homePath
 $pointer=Join-Path $homePath 'active-release.json'
 if(Test-Path -LiteralPath $pointer){
  $p=Get-Content -LiteralPath $pointer -Raw|ConvertFrom-Json
  if($p.format -ne 1 -or $p.path -notmatch '^releases/v\d+\.\d+\.\d+-[a-f0-9]{32}$'){throw 'Invalid active release pointer'}
  $appPath=Join-Path $homePath $p.path
 }
 $psi=[Diagnostics.ProcessStartInfo]::new();$psi.FileName=Join-Path $appPath 'runtime/pwsh.exe';$psi.UseShellExecute=$false;$psi.CreateNoWindow=$true;$psi.WorkingDirectory=$appPath
 foreach($arg in @('-NoLogo','-NoProfile','-STA','-File',(Join-Path $appPath 'manager-ui.ps1'),'-ManagerHome',$homePath)){$psi.ArgumentList.Add($arg)}
 [Diagnostics.Process]::Start($psi)|Out-Null
}catch{Add-Type -AssemblyName System.Windows.Forms;[Windows.Forms.MessageBox]::Show($_.Exception.Message,'TRC Manager')|Out-Null}
