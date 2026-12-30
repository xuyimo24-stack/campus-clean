# disk policy and operations; Windows PowerShell 5.1, no network
$ErrorActionPreference='Stop'
function Full([string]$Path){[IO.Path]::GetFullPath($Path).TrimEnd('\')}
function Under([string]$Path,[string]$Root){$p=Full $Path;$r=Full $Root;return ($p.Equals($r,[StringComparison]::OrdinalIgnoreCase) -or $p.StartsWith($r+'\',[StringComparison]::OrdinalIgnoreCase))}
function SizeText([long]$Bytes){if($Bytes -ge 1GB){'{0:N2} GB' -f ($Bytes/1GB)}elseif($Bytes -ge 1MB){'{0:N1} MB' -f ($Bytes/1MB)}else{'{0:N0} KB' -f ($Bytes/1KB)}}
function Active([string]$Pattern){return [bool](Get-Process -ErrorAction SilentlyContinue | Where-Object {$_.ProcessName -match $Pattern} | Select-Object -First 1)}
function Rendering {Active '^(blender|ffmpeg|Cycles|keyshot.*|rhino|maya|houdini.*|cinema4d|UnrealEditor)$'}
function IsProtected([string]$Path){
 $p=Full $Path
 # Common project, coursework, research, portfolios, cloud sync, tools and game-library directories.
 $p -match '(?i)(^|\\)(projects?[^\\]*|render[^\\]*|portfolio[^\\]*|research[^\\]*|thesis[^\\]*|coursework[^\\]*|workspaces?[^\\]*|作品[^\\]*|建模[^\\]*|渲染[^\\]*|工程[^\\]*|科研[^\\]*|研究[^\\]*|毕业[^\\]*|论文[^\\]*|课程[^\\]*|实习[^\\]*|课题[^\\]*|OneDrive[^\\]*|iCloud[^\\]*|Dropbox[^\\]*|Google Drive[^\\]*|Steam(?:apps)?|Tencent Games|My Games|Saved Games|Epic Games|Windows(?:Apps)?|Program Files(?: \(x86\))?|ProgramData|NVIDIA[^\\]*|CUDA[^\\]*|System Volume Information|\$Recycle\.Bin|\.git|node_modules|\.codex|CampusClean[^\\]*)(\\|$)'
}
function IsLink([string]$Path){
 try{
  $p=Full $Path
  while($p.Length -gt 3){
   if(([IO.File]::GetAttributes($p) -band [IO.FileAttributes]::ReparsePoint) -ne 0){return $true}
   $q=[IO.Path]::GetDirectoryName($p)
   if([string]::IsNullOrEmpty($q) -or $q -eq $p){break};$p=$q
  }
  return $false
 }catch{return $true}
}
function New-Config {
 $h=[Environment]::GetFolderPath('UserProfile');$l=[Environment]::GetFolderPath('LocalApplicationData')
 $sys=$env:SystemDrive
 if(-not $sys){$sys=[IO.Path]::GetPathRoot($l).TrimEnd('\')}
 $fixed=@([IO.DriveInfo]::GetDrives()|Where-Object {try{$_.DriveType -eq [IO.DriveType]::Fixed -and $_.IsReady}catch{$false}})
 $data=@($fixed|Where-Object {$_.Name.TrimEnd('\') -ne $sys}|Sort-Object @{Expression={if($_.Name -eq 'D:\'){0}else{1}}},Name|Select-Object -First 1)
 $hasData=$data.Count -gt 0
 $dataRoot=if($hasData){$data[0].Name}else{$sys+'\'}
 $download=Join-Path $h 'Downloads'
 try{
  $reg=Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction Stop
  $value=$reg.'{374DE290-123F-4565-9164-39C4925E467B}'
  if($value){$download=[Environment]::ExpandEnvironmentVariables($value)}
 }catch{}
 $downloads=@($download)+@(foreach($n in @('Download','Downloads','Downloaded','360Downloads\Software','LeStoreDownload','BaiduNetdiskDownload')){if($hasData){Join-Path $dataRoot $n}})
 $rules=@(
  [pscustomobject]@{Root="$l\pip\cache";Days=14;App='^(pip|python|pythonw)$';Reason='pip 下载缓存'}
  [pscustomobject]@{Root="$l\JianyingPro\User Data\Cache\frameThumbnail";Days=14;App='Jianying|CapCut';Reason='剪映缩略图'}
  [pscustomobject]@{Root="$l\JianyingPro\User Data\Cache\audioWave";Days=14;App='Jianying|CapCut';Reason='剪映波形缓存'}
  [pscustomobject]@{Root="$l\CapCut\User Data\Cache\frameThumbnail";Days=14;App='Jianying|CapCut';Reason='CapCut 缩略图'}
  [pscustomobject]@{Root="$l\CapCut\User Data\Cache\audioWave";Days=14;App='Jianying|CapCut';Reason='CapCut 波形缓存'}
 )
 if($hasData){$rules+= [pscustomobject]@{Root=(Join-Path $dataRoot 'BaiduNetdiskDownload\.accelerate');Days=30;App='BaiduNetdisk';Reason='网盘旧加速缓存'}}
 $protected=@();$configFile=Join-Path $l 'CampusClean\protected-paths.txt'
 if(Test-Path -LiteralPath $configFile -PathType Leaf){
  foreach($line in Get-Content -LiteralPath $configFile -Encoding UTF8){
   $p=[Environment]::ExpandEnvironmentVariables($line.Trim())
   if($p -and -not $p.StartsWith('#') -and $p -match '^[A-Za-z]:\\'){try{$protected+=Full $p}catch{}}
  }
 }
 $userRoots=@([Environment]::GetFolderPath('Desktop'),[Environment]::GetFolderPath('MyDocuments'),$download,[Environment]::GetFolderPath('MyPictures'),[Environment]::GetFolderPath('MyVideos'))|Where-Object {$_}
 $migrateRoot=Join-Path $dataRoot 'CampusCleanArchive\Downloads'
 $quarantine=if($hasData){Join-Path $dataRoot 'CampusCleanQuarantine'}else{Join-Path $l 'CampusClean\Quarantine'}
 [pscustomobject]@{
  TestMode=$false; DownloadRoots=@($downloads|Where-Object {$_}|Select-Object -Unique); Roots=@($userRoots)+@($downloads); Protected=$protected
  Rules=$rules; Quarantine=$quarantine; MigrateRoot=$migrateRoot; MigrateSource=$download; SystemDrive=$sys;DataDrive=$dataRoot.TrimEnd('\');HasDataDrive=$hasData
  LockPattern='(?i)(setup|installer|install|安装|BaiduNetdisk_360search|Bambu_Studio_win|DingTalkGov|Tuanjie|UnitySetup|NFdesigner|纳米AI|mini_installer)'
 }
}
function Protect([string]$Path,$Config) {
 if($Config.TestMode){
  if($Path -match '(?i)(^|\\)protected(\\|$)'){return $true}
  return $false
 }
 foreach($r in @($Config.Protected)){if($r -and (Under $Path $r)){return $true}}
 return (IsProtected $Path)
}
function RuleFor([string]$Path,$Config,$CachedNames=$null,$KnownFile=$null) {
 if(Protect $Path $Config){return $null}
 if($KnownFile){$f=$KnownFile}else{try{$f=Get-Item -LiteralPath $Path -Force -ErrorAction Stop}catch{return $null}}
 if($f.PSIsContainer -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or (-not $KnownFile -and (IsLink $f.FullName))){return $null}
 foreach($r in $Config.Rules){
  if((Under $Path $r.Root) -and $f.LastWriteTimeUtc -lt [DateTime]::UtcNow.AddDays(-$r.Days)){
   if($r.App){if($null -ne $CachedNames){if($CachedNames -match $r.App){return $null}}else{if(Active $r.App){return $null}}}
   return $r.Reason
  }
 }
 if($f.Name -match '(?i)\.(blend\d*|3dm|3mf|stl|step|iges|obj|fbx|glb|gltf|dwg|sldprt|sldasm|mp4|mov|wav|mp3|png|jpe?g|pdf|docx|xlsx|pptx|json|project|psd|ai|db|sqlite|dmp|lnk|lnk2)$'){return $null}
 foreach($r in $Config.DownloadRoots){
  if((Under $Path $r) -and $f.LastWriteTimeUtc -lt [DateTime]::UtcNow.AddDays(-30) -and (($f.Extension -match '^\.(exe|msi)$' -and $f.Name -match $Config.LockPattern) -or $f.Name -eq 'UnityDocumentation.zip')){
   # an executable whose own process is running is never a candidate
   $pat='^'+[regex]::Escape($f.BaseName)+'$';if($null -ne $CachedNames){if($CachedNames -match $pat){return $null}}else{if(Active $pat){return $null}}
   return '30天前下载的安装包（可重新获取）'
  }
 }
 return $null
}
function Row($f,[string]$reason,[string]$group=''){
 [pscustomobject]@{Name=$f.Name;Path=$f.FullName;Bytes=[long]$f.Length;Size=(SizeText $f.Length);Changed=$f.LastWriteTime.ToString('yyyy-MM-dd');Ticks=$f.LastWriteTimeUtc.Ticks.ToString();Reason=$reason;Group=$group}
}
function Walk($Roots,$Config,$State,[int]$Limit=28000) {
 $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
 $result=[Collections.Generic.List[object]]::new()
 $count=0;$full=$false
 foreach($r in $Roots){
  if($State.Cancel -or $full){break}
  if(-not (Test-Path -LiteralPath $r -PathType Container) -or (Protect $r $Config) -or (IsLink $r)){continue}
  $stack=[Collections.Generic.Stack[string]]::new();$stack.Push((Full $r))
  while($stack.Count -gt 0){
   if($State.Cancel -or $full){break}
   $p=$stack.Pop()
   if(-not $seen.Add($p)){continue}
   try{$entries=Get-ChildItem -LiteralPath $p -Force -ErrorAction Stop}catch{continue}
   foreach($f in $entries){
    if($State.Cancel){break}
    $count++;if($count % 150 -eq 0){$State.Message="已读取 $count 项";$State.Percent=[math]::Min(94,[int]($count*95/$Limit));Start-Sleep -Milliseconds 5}
    if($count -gt $Limit){$full=$true;break}
    if(($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or (Protect $f.FullName $Config)){continue}
    if($f.PSIsContainer){
      if($f.Name -match '^(?i)(venv|\.venv|__pycache__|AppData|Packages|WindowsApps|Program Files|System Volume Information)$'){continue}
      $stack.Push($f.FullName)
    }else{if($f.Length -gt 0){$result.Add($f)}}
   }
  }
 }
 $State.Scanned=$count;$State.Truncated=$full
 return ,$result
}
function Scan-Cleanup($Config,$State) {
 $roots=@($Config.Rules|ForEach-Object Root)+@($Config.DownloadRoots)
 $items=Walk $roots $Config $State
 $out=[Collections.Generic.List[object]]::new();$i=0
 foreach($f in $items){
  if($State.Cancel){break}
  $i++;if($i % 100 -eq 0){$State.Message="核对清理规则 $i / $($items.Count)"}
  if($f.Length -lt 1KB){continue}
  $why=RuleFor $f.FullName $Config
  if($why){$out.Add((Row $f $why))}
 }
 return @($out|Sort-Object Bytes -Descending)
}
function Scan-Large($Config,$State) {
 $items=Walk $Config.Roots $Config $State
 return @($items|Where-Object {$_.Length -ge 50MB}|Sort-Object Length -Descending|Select-Object -First 200|ForEach-Object {Row $_ '仅供查看；重要工程与链接已跳过'})
}
function Open-SafeRead([string]$p){return [IO.File]::Open($p,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::None)}
function StreamHash($stream){$alg=[Security.Cryptography.SHA256]::Create();try{$stream.Position=0;return ([BitConverter]::ToString($alg.ComputeHash($stream))).Replace('-','')}finally{$alg.Dispose()}}
function HashFile([string]$p) {$s=Open-SafeRead $p;try{StreamHash $s}finally{$s.Dispose()}}
function SampleHash([string]$p){
 $s=Open-SafeRead $p
 try{$n=[int][math]::Min(65536,$s.Length);$buf=New-Object byte[] ($n*2+8);[BitConverter]::GetBytes([long]$s.Length).CopyTo($buf,0);$a=$s.Read($buf,8,$n);$s.Position=[math]::Max(0,$s.Length-$n);$b=$s.Read($buf,8+$n,$n);if($a -ne $n -or $b -ne $n){throw 'Read failed'};$h=[Security.Cryptography.SHA256]::Create();try{return ([BitConverter]::ToString($h.ComputeHash($buf))).Replace('-','')}finally{$h.Dispose()}}finally{$s.Dispose()}
}
function Scan-Duplicates($Config,$State,[long]$MinBytes=50MB) {
 if(-not $Config.TestMode -and (Rendering)){throw '检测到创作程序 / FFmpeg 运行；为保护任务，请关闭这些程序后再做哈希重复扫描。'}
 $items=Walk $Config.Roots $Config $State
 $out=[Collections.Generic.List[object]]::new();$budget=[long](4GB);$grp=0
 foreach($set in @($items|Where-Object {$_.Length -ge $MinBytes}|Group-Object Length|Where-Object Count -gt 1)){
  if($State.Cancel){break}
  $sample=[Collections.Generic.List[object]]::new()
  foreach($f in $set.Group){try{if(-not (IsLink $f.FullName)){$sample.Add([pscustomobject]@{File=$f;Sample=(SampleHash $f.FullName)})}}catch{}}
  foreach($s in @($sample|Group-Object Sample|Where-Object Count -gt 1)){
   if($State.Cancel){break}
   $full=[Collections.Generic.List[object]]::new()
   foreach($a in $s.Group){
    if($a.File.Length -gt $budget){$State.Truncated=$true;continue}
    $budget-=$a.File.Length;$State.Message="SHA256 核验：$($a.File.Name)"
    try{$full.Add([pscustomobject]@{File=$a.File;Hash=(HashFile $a.File.FullName)})}catch{}
   }
   foreach($h in @($full|Group-Object Hash|Where-Object Count -gt 1)){
    $grp++;foreach($a in $h.Group){$out.Add((Row $a.File '完整 SHA256 相同；仅供核对，不自动删除' ('#{0:D2}' -f $grp)))}
   }
  }
 }
 return @($out)
}
function Check-Directory([string]$p){
 if(-not (Test-Path -LiteralPath $p)){ $parent=Split-Path -Parent $p; while($parent -and -not(Test-Path -LiteralPath $parent)){ $parent=Split-Path -Parent $parent }; if(-not $parent -or (IsLink $parent)){throw '目标父路径不可用或为链接'}; [void][IO.Directory]::CreateDirectory($p)}
 if((IsLink $p) -or -not (Test-Path -LiteralPath $p -PathType Container)){throw "目标路径不可用：$p"}
}
function Json-Write([string]$p,$obj){
 $tmp=$p+'.tmp';$json=$obj|ConvertTo-Json -Depth 6
 [IO.File]::WriteAllText($tmp,$json,[Text.UTF8Encoding]::new($false))
 if(Test-Path -LiteralPath $p){$backup=$p+'.'+[guid]::NewGuid().ToString('N')+'.bak';[IO.File]::Replace($tmp,$p,$backup);try{[IO.File]::Delete($backup)}catch{}}else{[IO.File]::Move($tmp,$p)}
}
function Read-Records($Config){
 if(-not(Test-Path -LiteralPath $Config.Quarantine -PathType Container) -or (IsLink $Config.Quarantine)){return @()}
 $rows=foreach($d in @(Get-ChildItem -LiteralPath $Config.Quarantine -Directory -ErrorAction SilentlyContinue)){
  if($d.Name -notmatch '^[a-f0-9]{32}$' -or (IsLink $d.FullName)){continue}
  $p=Join-Path $d.FullName 'manifest.json'
  if((Test-Path -LiteralPath $p -PathType Leaf) -and -not (IsLink $p)){try{$r=Get-Content -LiteralPath $p -Raw -Encoding UTF8|ConvertFrom-Json;$r|Add-Member NoteProperty RecordPath $p -Force;$r}catch{}}
 }
 return @($rows|Sort-Object Created -Descending)
}
function Get-Snapshot([string]$p){
 $f=Get-Item -LiteralPath $p -Force
 if($f.PSIsContainer -or (IsLink $f.FullName)){throw '不是普通文件或为链接'}
 return $f
}
function VerifiedCopy([string]$src,[string]$dst,[long]$expected,[string]$ticks){
 $f=Get-Snapshot $src
 if($f.Length -ne $expected -or $f.LastWriteTimeUtc.Ticks.ToString() -ne $ticks){throw '文件已改变；请重新扫描'}
 if(Test-Path -LiteralPath $dst){throw '目标已存在，拒绝覆盖'}
 Check-Directory (Split-Path -Parent $dst)
 $stream=Open-SafeRead $src
 try{
  $hash=StreamHash $stream;$stream.Position=0
  $output=[IO.File]::Open($dst,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
  try{$stream.CopyTo($output);$output.Flush($true)}finally{$output.Dispose()}
  if((HashFile $dst) -ne $hash -or (Get-Item -LiteralPath $dst).Length -ne $expected){throw '目标验证失败；保留源文件'}
 }finally{$stream.Dispose()}
 [IO.File]::SetLastWriteTimeUtc($dst,$f.LastWriteTimeUtc)
 return $hash
}
function Remove-VerifiedSource([string]$src,[string]$hash,[long]$expected,[string]$ticks){
 # Revalidation immediately before a single leaf deletion; source cannot be a junction.
 $f=Get-Snapshot $src
 if($f.Length -ne $expected -or $f.LastWriteTimeUtc.Ticks.ToString() -ne $ticks -or (HashFile $src) -ne $hash){throw '源文件发生改变，保留两份'}
 Remove-Item -LiteralPath $src -Force -ErrorAction Stop
 if(Test-Path -LiteralPath $src){throw '源仍存在，保留副本'}
}
function Move-Safe($Row,$Config,[string]$Type='Quarantine'){
 $src=Full $Row.Path
 if($Type -eq 'Quarantine'){
  if(-not (RuleFor $src $Config)){throw '不再符合清理规则；停止操作'}
 }elseif($Type -eq 'Migrate'){
  if(-not $Config.TestMode -and (-not $Config.HasDataDrive -or -not (Under $src ($Config.SystemDrive+'\')))){throw '需有独立数据盘，且源文件在系统盘下载目录'}
  if(-not (Under $src $Config.MigrateSource) -or (Protect $src $Config) -or (IsLink $src) -or ((Rendering) -and -not $Config.TestMode)){throw '仅迁移系统盘下载目录独立文件；创作程序运行时暂停迁移'}
  if([IO.Path]::GetExtension($src) -match '^\.(lnk|sys|dll|bat|cmd|ps1|vbs|scr|blend\d*|3dm|stl|3mf|step|obj|fbx|sldprt|sldasm)$'){throw '不移动程序组件、工程或快捷方式'}
 }else{throw '未知操作'}
 Check-Directory $Config.Quarantine
 $id=[guid]::NewGuid().ToString('N');$dir=Join-Path $Config.Quarantine $id
 Check-Directory $dir
 $recordPath=Join-Path $dir 'manifest.json'
 if($Type -eq 'Quarantine'){$dst=Join-Path $dir ('payload'+[IO.Path]::GetExtension($src))}
 else{
  $rel=$src.Substring((Full $Config.MigrateSource).Length).TrimStart('\')
  $dst=Join-Path $Config.MigrateRoot $rel
  if(-not(Under $dst $Config.MigrateRoot)){throw '目标超出归档目录'}
 }
 $r=[ordered]@{Id=$id;Created=(Get-Date).ToString('s');Type=$Type;Source=$src;Destination=$dst;Bytes=[long]$Row.Bytes;Ticks=$Row.Ticks;SHA256='';State='开始';Size=(SizeText $Row.Bytes)}
 Json-Write $recordPath $r
 try{
  $hash=VerifiedCopy $src $dst ([long]$Row.Bytes) $Row.Ticks
  $r.SHA256=$hash;$r.State='已复制并验证';Json-Write $recordPath $r
  # Re-check the policy after the copy, then remove only the verified source leaf.
  if($Type -eq 'Quarantine' -and -not (RuleFor $src $Config)){throw '清理条件变更；保留原件'}
  if($Type -eq 'Migrate' -and -not $Config.TestMode -and (Rendering)){throw '渲染已开始；保留原件'}
  Remove-VerifiedSource $src $hash ([long]$Row.Bytes) $Row.Ticks
  $r.State='已移走';Json-Write $recordPath $r
 }catch{$r.State='未完成：'+$_.Exception.Message;Json-Write $recordPath $r;throw}
 return [pscustomobject]$r
}
function Validate-Record($r,$Config){
 $dir=Join-Path $Config.Quarantine $r.Id
 if($r.Id -notmatch '^[a-f0-9]{32}$' -or -not (Under $r.RecordPath $dir) -or (IsLink $r.RecordPath)){throw '记录路径无效'}
 $record=Get-Content -LiteralPath $r.RecordPath -Raw -Encoding UTF8|ConvertFrom-Json
 if($record.Id -ne $r.Id -or $record.Source -ne $r.Source -or $record.Destination -ne $r.Destination -or $record.SHA256 -ne $r.SHA256){throw '记录已改变；请刷新'}
 if($record.Type -eq 'Quarantine'){
  $allowed=@($Config.DownloadRoots)+@($Config.Rules|ForEach-Object Root); if(-not (Under $record.Destination $dir) -or -not @($allowed|Where-Object {Under $record.Source $_}).Count){throw '隔离路径校验失败'}
 }elseif($record.Type -eq 'Migrate'){
  if(-not (Under $record.Source $Config.MigrateSource) -or -not (Under $record.Destination $Config.MigrateRoot)){throw '迁移记录不匹配'}
 }else{throw '未知记录类型'}
 if(Protect $record.Source $Config){throw '受保护原路径'}
 if($record.SHA256 -notmatch '^[A-Fa-f0-9]{64}$'){throw '未完成的记录；不要删除任何副本'}
 return $record
}
function Restore-Safe($r,$Config){
 $record=Validate-Record $r $Config
 if($record.State -ne '已移走'){throw '仅可恢复已完成的项目；未完成记录请人工核对'}
 if(Test-Path -LiteralPath $record.Source){throw '原路径已有文件，拒绝覆盖'}
 if((IsLink $record.Destination) -or (HashFile $record.Destination) -ne $record.SHA256){throw '隔离文件已改变或不可读'}
 $f=Get-Snapshot $record.Destination
 $hash=VerifiedCopy $record.Destination $record.Source $f.Length $f.LastWriteTimeUtc.Ticks.ToString()
 if($hash -ne $record.SHA256){throw '恢复验证不匹配；保留隔离件'}
 Remove-VerifiedSource $record.Destination $hash $f.Length $f.LastWriteTimeUtc.Ticks.ToString()
 $record.State='已恢复';Json-Write $r.RecordPath $record
}
function Purge-Safe($r,$Config){
 $record=Validate-Record $r $Config
 if($record.Type -ne 'Quarantine' -or $record.State -ne '已移走'){throw '仅允许永久删除已隔离且未恢复的文件'}
 if((Test-Path -LiteralPath $record.Source) -or (IsLink $record.Destination) -or (HashFile $record.Destination) -ne $record.SHA256){throw '状态变化，停止操作'}
 Remove-Item -LiteralPath $record.Destination -Force -ErrorAction Stop
 $record.State='已永久删除';Json-Write $r.RecordPath $record
}

