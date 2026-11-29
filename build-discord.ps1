$ErrorActionPreference='Stop'
$output=Join-Path $PSScriptRoot 'build/discord';[IO.Directory]::CreateDirectory($output)|Out-Null
$compiler=Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
& $compiler /nologo /target:exe /platform:x64 /optimize+ /warnaserror+ '/reference:System.Web.Extensions.dll,System.IO.Compression.dll,System.IO.Compression.FileSystem.dll' ('/out:'+(Join-Path $output 'Install TRC.exe')) (Join-Path $PSScriptRoot 'DiscordSetup.cs')
if($LASTEXITCODE -ne 0){throw 'Installer compilation failed'}
'Built standalone Windows .NET Framework installer. Verify a full package with --verify-package ZIP DESTINATION TAG SHA256 BYTES; test an online install with --install-root TEST_FOLDER --no-launch.'