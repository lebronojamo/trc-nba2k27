param([Parameter(Mandatory)][string]$Zig)
$ErrorActionPreference='Stop'
Push-Location $PSScriptRoot
try{
 [IO.Directory]::CreateDirectory((Join-Path $PSScriptRoot 'build'))|Out-Null
 & $Zig cc -target x86_64-windows-gnu -O2 -Wall -Wextra -Werror -municode '-Wl,--subsystem,windows' launcher.c -o build/TRC-Manager.exe
 if($LASTEXITCODE -ne 0){throw 'Launcher build failed'}
 & $Zig cc -DTRC_EXPERIMENTAL_PRESENTATION_PREFS -target x86_64-windows-gnu -shared -O2 -Wall -Wextra -Werror native.c -lbcrypt -o build/trc_presentation.dll
 if($LASTEXITCODE -ne 0){throw 'Native build failed'}
 & $Zig cc -target x86_64-windows-gnu -shared -O2 -Wall -Wextra -Werror proxy.c proxy.generated.S proxy.generated.def -o build/version.dll
 if($LASTEXITCODE -ne 0){throw 'Proxy build failed'}
 foreach($name in 'policy','native','pregame','timeout-delay','free-throw-settings','shot-feedback','shot-feedback-native','broadcast-camera','broadcast-camera-native','huddle-delay','protected-write','actions','scoped-actions','proxy'){
  & $Zig cc -DTRC_EXPERIMENTAL_PRESENTATION_PREFS -target x86_64-windows-gnu -O2 -Wall -Wextra -Werror "test-$name.c" -lbcrypt -o "build/test-$name.exe"
  if($LASTEXITCODE -ne 0){throw "Test build failed: $name"}
  & "./build/test-$name.exe"
  if($LASTEXITCODE -ne 0){throw "Test failed: $name"}
 }
 & ./test-updates.ps1
 & ./test-update-game-path.ps1
 & ./test-courts.ps1
}finally{Pop-Location}
