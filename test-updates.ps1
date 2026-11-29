$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'manager-update.ps1')
$fixture=Join-Path $PSScriptRoot ('tests/update-'+[Guid]::NewGuid().ToString('N'))
$root=Join-Path $fixture 'game';$bundle=Join-Path $fixture 'bundle';$checks=0
[IO.Directory]::CreateDirectory($root)|Out-Null
function Assert-TrcClosed {if($script:simulateRunning){throw 'Game running'}}
function Check($condition,$reason){if(!$condition){throw "FAIL: $reason"};$script:checks++}
function Reject([scriptblock]$action,$reason){$failed=$false;try{& $action|Out-Null}catch{$failed=$true};Check $failed $reason}
function Put($base,$path,$text){Write-TrcAtomic $base $path ([Text.Encoding]::UTF8.GetBytes($text))}
Put $root 'NBA2K27.exe' 'synthetic non-executable'
Put $root 'mods/score.iff' 'original'
$original=Get-TrcHash (Get-TrcPath $root 'mods/score.iff')
$c=@{format=1;id='TRC-Custom-Loader';release='fixture 1';exeSHA256=(Get-TrcHash (Get-TrcPath $root 'NBA2K27.exe'));files=@{};legacyCore30=@{'mods/score.iff'=$original};observationFiles=@{}}
foreach($name in 'mods/score.iff','version.dll','TRC-loader.mode','mods/maingameflow.iff'){
 Put $bundle ('payload/'+$name) ('new '+$name)
 $c.files[$name]=@{payload=('payload/'+$name);sha256=(Get-TrcHash (Get-TrcPath $bundle ('payload/'+$name)))}
}
Put $bundle 'observe.flow' 'stock flow'
$c.observationFiles['mods/maingameflow.iff']=@{payload='observe.flow';sha256=(Get-TrcHash (Get-TrcPath $bundle 'observe.flow'))}
function Catalog {Put $bundle 'catalog.json' ($c|ConvertTo-Json -Depth 10)}
Catalog
$script:simulateRunning=$true;Reject {Install-TrcAll $root $bundle} 'running game accepted';$script:simulateRunning=$false
Install-TrcAll $root $bundle|Out-Null
Check ((Read-TrcInstallation $root).status -eq 'installed-autoskip') 'Install all did not enable skipping'
Check ((Get-TrcHash (Get-TrcPath $root 'mods/maingameflow.iff')) -eq $c.files['mods/maingameflow.iff'].sha256) 'Wrong FLOW'
Install-TrcAll $root $bundle|Out-Null
Check ((Read-TrcInstallation $root).status -eq 'installed-autoskip') 'Repeated install failed'
Put $bundle 'payload/mods/score.iff' 'v2 score';$c.files['mods/score.iff'].sha256=Get-TrcHash (Get-TrcPath $bundle 'payload/mods/score.iff');Catalog
Install-TrcAll $root $bundle OBSERVE|Out-Null
Check ((Read-TrcInstallation $root).status -eq 'installed-observation') 'Mode preservation failed'
Check ((Get-TrcHash (Get-TrcPath $root 'mods/score.iff')) -eq $c.files['mods/score.iff'].sha256) 'Upgrade missing'
Restore-Trc $root|Out-Null
Check ((Get-TrcHash (Get-TrcPath $root 'mods/score.iff')) -eq $original) 'Upgrade lost original backup'
Check (!(Test-Path (Get-TrcPath $root 'version.dll'))) 'Restore retained introduced DLL'
Install-TrcAll $root $bundle|Out-Null
$before=[IO.File]::ReadAllText((Get-TrcPath $root 'TRC-manager/state.json'))
$scoreBefore=Get-TrcHash (Get-TrcPath $root 'mods/score.iff')
Put $bundle 'payload/mods/score.iff' 'v3 score';$c.files['mods/score.iff'].sha256=Get-TrcHash (Get-TrcPath $bundle 'payload/mods/score.iff');Catalog
$locked=[IO.File]::Open((Get-TrcPath $root 'version.dll'),[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
try{Reject {Install-TrcAll $root $bundle} 'Locked target accepted'}finally{$locked.Dispose()}
Repair-TrcInstall $root
Check ((Get-TrcHash (Get-TrcPath $root 'mods/score.iff')) -eq $scoreBefore) 'Failure did not roll back earlier writes'
Check ((Read-TrcInstallation $root).transaction -eq ($before|ConvertFrom-Json).transaction) 'Previous journal lost'
Put $root 'mods/score.iff' 'external change'
Reject {Install-TrcAll $root $bundle} 'Foreign edit overwritten'
Check ([IO.File]::ReadAllText((Get-TrcPath $root 'mods/score.iff')) -eq 'external change') 'Foreign edit lost'
Put $root 'mods/score.iff' 'v2 score'
Put $bundle 'payload/mods/score.iff' 'corruption'
Reject {Install-TrcAll $root $bundle} 'Corrupt bundle accepted'
Put $bundle 'payload/mods/score.iff' 'v3 score'
# Simulate a process interruption after one write and before journal commit.
$prev=Read-TrcInstallation $root;$snap='TRC-manager/recovery/test/score';Put $root $snap 'v2 score';Put $root 'mods/score.iff' 'v3 score'
$pending=@{id='TRC-Install-Transaction';root=$root;previous=$prev;operations=@(@{path='mods/score.iff';before=$scoreBefore;after=$c.files['mods/score.iff'].sha256;snapshot=$snap})}
Put $root 'TRC-manager/install-pending.json' ($pending|ConvertTo-Json -Depth 30)
Repair-TrcInstall $root
Check ((Get-TrcHash (Get-TrcPath $root 'mods/score.iff')) -eq $scoreBefore) 'Interrupted write not recovered'
Install-TrcAll $root $bundle|Out-Null
# Removal of an obsolete owned asset restores its original pre-TRC contents.
$c.files.Remove('mods/score.iff');Catalog
Install-TrcAll $root $bundle|Out-Null
Check ((Get-TrcHash (Get-TrcPath $root 'mods/score.iff')) -eq $original) 'Retired override did not restore original'
Restore-Trc $root|Out-Null
Check ((Get-TrcHash (Get-TrcPath $root 'mods/score.iff')) -eq $original) 'Restore after retirement failed'
$r=@{tag_name='v18.0.0';draft=$false;prerelease=$false;assets=@(@{name='TRC-Manager-Windows-x64.zip';state='uploaded';size=123;digest=('sha256:'+('a'*64));browser_download_url='https://github.com/lebronojamo/trc-nba2k27/releases/download/v18.0.0/TRC-Manager-Windows-x64.zip'})}
Check ((Select-TrcRelease $r 'v17.0.0').tag -eq 'v18.0.0') 'New version not selected'
Check ($null -eq (Select-TrcRelease $r 'v18.0.0')) 'Current version redownloaded'
Check ($null -eq (Select-TrcRelease $r 'v19.0.0')) 'Downgrade selected'
$r.assets[0].digest=$null;Reject {Select-TrcRelease $r 'v17.0.0'} 'Missing digest accepted';$r.assets[0].digest='sha256:'+('a'*64)
$r.assets[0].browser_download_url='https://example.com/update.zip';Reject {Select-TrcRelease $r 'v17.0.0'} 'Foreign download accepted'
$r.tag_name='v18.0.0-beta';Reject {Select-TrcRelease $r 'v17.0.0'} 'Nonstable tag accepted'
# All archive checks execute against synthetic ZIPs, never downloaded code.
function TestZip($name,$entries){
 $zip=Join-Path $fixture ($name+'.zip');$z=[IO.Compression.ZipFile]::Open($zip,[IO.Compression.ZipArchiveMode]::Create)
 try{foreach($item in $entries){$e=$z.CreateEntry($item);$stream=$e.Open();try{$b=[Text.Encoding]::UTF8.GetBytes('x');$stream.Write($b)}finally{$stream.Dispose()}}}finally{$z.Dispose()}
 $rel=@{size=(Get-Item $zip).Length;sha256=(Get-TrcHash $zip);tag='v18.0.0'}
 Reject {Expand-TrcUpdate $zip (Join-Path $fixture ($name+'-out')) $rel} "Unsafe archive accepted: $name"
}
TestZip 'traversal' @('../escape')
TestZip 'absolute' @('C:/escape')
TestZip 'duplicate' @('a.txt','A.txt')
TestZip 'reserved' @('NUL.txt')
TestZip 'manifestmissing' @('hello.txt')
TestZip 'trailingspace' @('dir /file')
'PASS: '+$checks+' installation/update checks; fixtures: '+$fixture
