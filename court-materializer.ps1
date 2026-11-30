function Read-TrcCourtBlob([string]$Bundle,$Blob){
 # Original 8192-square floor atlases with mipmaps occupy about 86 MiB.
 if($Blob.payload -cnotmatch '^courts/assets/[a-f0-9]{64}\.deflate$' -or $Blob.sha256 -cnotmatch '^[a-f0-9]{64}$' -or $Blob.length -lt 32 -or $Blob.length -gt 134217728){throw 'Invalid court texture descriptor'}
 $input=[IO.File]::OpenRead((Get-TrcPath $Bundle $Blob.payload))
 try{
  $inflate=[IO.Compression.DeflateStream]::new($input,[IO.Compression.CompressionMode]::Decompress,$true)
  try{
   $bytes=[byte[]]::new([int]$Blob.length);$inflate.ReadExactly($bytes)
   if($inflate.ReadByte() -ne -1){throw 'Court texture exceeds declared size'}
  }finally{$inflate.Dispose()}
 }finally{$input.Dispose()}
 if([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant() -ne $Blob.sha256){throw 'Court texture checksum mismatch'}
 return ,$bytes
}
function Get-TrcMaterializedCourt([string]$Bundle,$Asset){
 if(!$Asset.recipe){return $Asset} # Prebuilt assets remain supported for fixtures.
 if($Asset.recipe -cnotmatch '^courts/recipes/[a-z0-9-]+/[a-z0-9_.-]+\.json$' -or $Asset.recipeSHA256 -cnotmatch '^[a-f0-9]{64}$' -or $Asset.payload -cnotmatch '^courts/cache/[a-z0-9-]+/[a-z0-9_.-]+\.iff$'){throw 'Invalid court recipe address'}
 $recipePath=Get-TrcPath $Bundle $Asset.recipe
 if((Get-TrcHash $recipePath) -ne $Asset.recipeSHA256){throw 'Court recipe checksum mismatch'}
 $recipe=Get-Content -LiteralPath $recipePath -Raw|ConvertFrom-Json -AsHashtable
 if($recipe.format -ne 1 -or $recipe.source.payload -cnotmatch '^courts/base/[a-z0-9_.-]+\.iff$' -or $recipe.source.sha256 -cnotmatch '^[a-f0-9]{64}$' -or $recipe.sceneBefore -cnotmatch '^[a-f0-9]{64}$' -or $recipe.sceneAfter -cnotmatch '^[a-f0-9]{64}$'){throw 'Invalid court recipe'}
 $source=Get-TrcPath $Bundle $recipe.source.payload
 if((Get-TrcHash $source) -ne $recipe.source.sha256){throw 'Court base archive checksum mismatch'}
 $destination=Get-TrcPath $Bundle $Asset.payload
 if((Get-TrcHash $destination) -eq $Asset.sha256){return $Asset}
 if(Test-Path -LiteralPath $destination){throw 'Court cache changed outside TRC; preserved'}
 $archive=[IO.Compression.ZipFile]::OpenRead($source)
 try{
  $entry=$archive.GetEntry('level_floor.SCNE');if(!$entry -or $entry.Length -gt 4194304){throw 'Invalid base floor scene'}
  $stream=$entry.Open();try{$scene=[byte[]]::new([int]$entry.Length);$stream.ReadExactly($scene)}finally{$stream.Dispose()}
 }finally{$archive.Dispose()}
 if([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($scene)).ToLowerInvariant() -ne $recipe.sceneBefore){throw 'Unexpected base court scene'}
 $end=0
 foreach($patch in $recipe.patches){
  $offset=[long]$patch.offset;$before=[Convert]::FromBase64String($patch.before);$after=[Convert]::FromBase64String($patch.after)
  if($offset -lt $end -or !$before.Length -or $before.Length -ne $after.Length -or $offset+$before.Length -gt $scene.Length){throw 'Invalid or overlapping court patch'}
  for($n=0;$n -lt $before.Length;$n++){if($scene[$offset+$n] -ne $before[$n]){throw 'Court patch precondition failed'}}
  [Array]::Copy($after,0,$scene,$offset,$after.Length);$end=$offset+$after.Length
 }
 if([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($scene)).ToLowerInvariant() -ne $recipe.sceneAfter){throw 'Court scene checksum mismatch'}
 $names=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
 foreach($blob in $recipe.textures){
  $isTexture=$blob.name -cmatch '^[a-z0-9_]+\.[a-f0-9]{16}\.tld$'
  $isFloorScript=$blob.name -cmatch '^floor\.[a-f0-9]{16}\.script$'
  if((!$isTexture -and !$isFloorScript) -or !$names.Add($blob.name)){throw 'Invalid or duplicate court resource name'}
  if($isFloorScript -and ($blob.length -gt 65536 -or $blob.sha256 -cnotmatch '^[a-f0-9]{64}$' -or $blob.name -cne ('floor.'+$blob.sha256.Substring(0,16)+'.script'))){throw 'Invalid private floor script descriptor'}
 }
 [IO.Directory]::CreateDirectory((Split-Path $destination -Parent))|Out-Null
 $temporary=Get-TrcPath $Bundle ($Asset.payload+'.'+[Guid]::NewGuid().ToString('N')+'.tmp')
 try{
  Copy-Item -LiteralPath $source -Destination $temporary
  $archive=[IO.Compression.ZipFile]::Open($temporary,[IO.Compression.ZipArchiveMode]::Update)
  try{
   $archive.GetEntry('level_floor.SCNE').Delete()
   $entry=$archive.CreateEntry('level_floor.SCNE',[IO.Compression.CompressionLevel]::Optimal);$entry.LastWriteTime=[DateTimeOffset]::new(2000,1,1,0,0,0,[TimeSpan]::Zero);$stream=$entry.Open();try{$stream.Write($scene)}finally{$stream.Dispose()}
   foreach($blob in $recipe.textures){
    if($archive.GetEntry($blob.name)){throw 'Court texture collides with base archive'}
    $bytes=Read-TrcCourtBlob $Bundle $blob
    $entry=$archive.CreateEntry($blob.name,[IO.Compression.CompressionLevel]::Optimal);$entry.LastWriteTime=[DateTimeOffset]::new(2000,1,1,0,0,0,[TimeSpan]::Zero);$stream=$entry.Open();try{$stream.Write($bytes)}finally{$stream.Dispose()}
   }
  }finally{$archive.Dispose()}
  if((Get-TrcHash $temporary) -ne $Asset.sha256){throw 'Built court archive does not match the verified release'}
  [IO.File]::Move($temporary,$destination,$true)
 }finally{if(Test-Path -LiteralPath $temporary){Remove-Item -LiteralPath $temporary}}
 return $Asset
}
