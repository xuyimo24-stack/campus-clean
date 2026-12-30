# All fixture operations remain inside new app-owned directories.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
$root=Join-Path $PSScriptRoot ('test-'+[guid]::NewGuid().ToString('N'))
if(-not (Under $root $PSScriptRoot)){throw 'Test boundary'}
[void][IO.Directory]::CreateDirectory($root)
$download=Join-Path $root 'Downloads';$cache=Join-Path $root 'Cache';$archive=Join-Path $root 'D-Archive';$q=Join-Path $root 'D-Quarantine';$outside=Join-Path $root 'Outside'
foreach($p in @($download,$cache,$archive,$q,$outside)){[void][IO.Directory]::CreateDirectory($p)}
$c=New-Config;$c.TestMode=$true;$c.DownloadRoots=@($download);$c.Roots=@($download,$cache);$c.Quarantine=$q;$c.MigrateRoot=$archive;$c.MigrateSource=$download;$c.Rules=@([pscustomobject]@{Root=$cache;Days=14;App='';Reason='fixture cache'})
function Check([bool]$condition,[string]$label){if(-not $condition){throw "FAIL $label"};Write-Output "PASS $label"}
function OldFile([string]$p,[byte[]]$data){[IO.File]::WriteAllBytes($p,$data);[IO.File]::SetLastWriteTimeUtc($p,[DateTime]::UtcNow.AddDays(-45))}
function State {return [hashtable]::Synchronized(@{Cancel=$false;Message='';Percent=0;Scanned=0;Truncated=$false})}
$bytes=New-Object byte[] 200000;[Random]::new(13).NextBytes($bytes)
$normal=Join-Path $download 'test-setup.exe';OldFile $normal $bytes
$locked=Join-Path $download 'locked-setup.exe';OldFile $locked $bytes
$cacheFile=Join-Path $cache 'thumbnail.png';OldFile $cacheFile $bytes
$protected=Join-Path $download 'protected';[void][IO.Directory]::CreateDirectory($protected);OldFile (Join-Path $protected 'protected-setup.exe') $bytes
$link=Join-Path $download 'junction';OldFile (Join-Path $outside 'outside-setup.exe') $bytes
[void](New-Item -ItemType Junction -Path $link -Target $outside)
$s=State;$rows=@(Scan-Cleanup $c $s)
Check ($rows.Count -eq 3) 'only three old, ordinary, allowlisted candidates'
Check (-not ($rows.Path -match 'protected|junction')) 'protected directory and NTFS junction skipped'
$r=$rows|Where-Object Path -eq $locked
$handle=Open-SafeRead $locked
try{try{Move-Safe $r $c 'Quarantine'|Out-Null;throw 'Locked move unexpectedly succeeded'}catch{if($_.Exception.Message -eq 'Locked move unexpectedly succeeded'){throw};Check (Test-Path -LiteralPath $locked) 'locked file retained'}}finally{$handle.Dispose()}
$r=$rows|Where-Object Path -eq $normal
$sha=HashFile $normal
$a=Move-Safe $r $c 'Quarantine'
Check (-not (Test-Path -LiteralPath $normal)) 'original moved after verified copy'
Check ((HashFile $a.Destination) -eq $sha) 'quarantine data SHA256 correct'
$rec=@(Read-Records $c)|Where-Object Id -eq $a.Id
Check ($rec.State -eq '已移走') 'manifest confirmed'
OldFile $normal ([byte[]](1,2,3))
try{Restore-Safe $rec $c;throw 'Restore unexpectedly overwrote'}catch{if($_.Exception.Message -eq 'Restore unexpectedly overwrote'){throw};Check ((Get-Item -LiteralPath $normal).Length -eq 3) 'restore collision refused'}
# Remove only explicit synthetic fixture leaf.
Remove-Item -LiteralPath $normal -Force
Restore-Safe $rec $c
Check ((HashFile $normal) -eq $sha) 'quarantine restore verified'
$dup1=Join-Path $download 'dup-a.bin';$dup2=Join-Path $download 'dup-b.bin';$near=Join-Path $download 'near.bin'
$dupbytes=New-Object byte[] 220000;[Random]::new(7).NextBytes($dupbytes)
OldFile $dup1 $dupbytes;OldFile $dup2 $dupbytes;$dupbytes[110000]=($dupbytes[110000] -bxor 15);OldFile $near $dupbytes
$matches=@(Scan-Duplicates $c (State) 1)
Check (($matches.Path -contains $dup1) -and ($matches.Path -contains $dup2) -and -not ($matches.Path -contains $near)) 'full SHA256 rejects same first/last sample with changed middle'
$sub=Join-Path $download 'sub';[void][IO.Directory]::CreateDirectory($sub);$p=Join-Path $sub 'archive.zip';OldFile $p $bytes
$mr=Row (Get-Item -LiteralPath $p) 'fixture migration';$ma=Move-Safe $mr $c 'Migrate'
Check ($ma.Destination -eq (Join-Path $archive 'sub\archive.zip')) 'migration preserves relative directory layout'
Check ((HashFile $ma.Destination) -eq $sha -and -not (Test-Path -LiteralPath $p)) 'migration verified and released source'
$rec=@(Read-Records $c)|Where-Object Id -eq $ma.Id;Restore-Safe $rec $c
Check ((HashFile $p) -eq $sha) 'migration restore verified'
$pr=Row (Get-Item -LiteralPath $normal) 'fixture quarantine';$pa=Move-Safe $pr $c 'Quarantine'
$rec=@(Read-Records $c)|Where-Object Id -eq $pa.Id;Purge-Safe $rec $c
Check (-not (Test-Path -LiteralPath $pa.Destination)) 'purge only isolated fixture'
$stale=Row (Get-Item -LiteralPath $cacheFile) 'fixture stale';[IO.File]::AppendAllText($cacheFile,'new content')
try{Move-Safe $stale $c 'Quarantine'|Out-Null;throw 'Stale move succeeded'}catch{if($_.Exception.Message -eq 'Stale move succeeded'){throw};Check (Test-Path -LiteralPath $cacheFile) 'changed after preview retained'}
Check (IsProtected 'C:\Users\Student\Documents\Projects\frames\0001.png') 'generic student project policy'
Check (IsProtected 'D:\RenderOutput\frames\0001.png') 'generic render directory policy'
Check (IsProtected 'C:\Users\Example\OneDrive\sample.exe') 'cloud folders protected'
Check (Test-Path -LiteralPath (Join-Path $outside 'outside-setup.exe')) 'junction target unchanged'
Write-Output "ALL CORE FIXTURE TESTS PASSED ($root)"

