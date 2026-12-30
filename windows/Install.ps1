param([switch]$ValidateOnly)
$ErrorActionPreference='Stop'
$source=$PSScriptRoot
$files=@('Core.ps1','DiskManager.ps1','Test.ps1','Icon.xaml','MakeIcon.ps1','CampusClean.ico','CampusClean-256.png','README.md','Install.ps1','Run.cmd')
foreach($name in $files){$p=Join-Path $source $name;if(-not(Test-Path -LiteralPath $p -PathType Leaf)){throw "Missing package file: $name"}}
if($ValidateOnly){'Package structure verified; no changes made.';exit 0}
$base=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'CampusClean'
if(-not (Test-Path -LiteralPath $base)){[void][IO.Directory]::CreateDirectory($base)}
if((Get-Item -LiteralPath $base -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Install path is a link; choose a normal local user profile.'}
if(-not $source.Equals($base,[StringComparison]::OrdinalIgnoreCase)){
 foreach($name in $files){$target=Join-Path $base $name;if((Test-Path -LiteralPath $target) -and ((Get-Item -LiteralPath $target -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Target is a link'};Copy-Item -LiteralPath (Join-Path $source $name) -Destination $target -Force}
}
$protected=Join-Path $base 'protected-paths.txt'
if(-not (Test-Path -LiteralPath $protected)){[IO.File]::WriteAllLines($protected,@('# Put one absolute protected folder path on each line.','# Add any course, personal, or work folder you do not want scanned.'),[Text.UTF8Encoding]::new($false))}
$programs=Join-Path ([Environment]::GetFolderPath('StartMenu')) 'Programs'
$shortcut=Join-Path $programs 'CampusClean.lnk'
$ws=New-Object -ComObject WScript.Shell;$lnk=$ws.CreateShortcut($shortcut)
$lnk.TargetPath=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
$lnk.Arguments='-NoLogo -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File "'+(Join-Path $base 'DiskManager.ps1')+'"'
$lnk.WorkingDirectory=$base;$lnk.IconLocation=(Join-Path $base 'CampusClean.ico')+',0';$lnk.Description='CampusClean｜校园电脑整理';$lnk.Save()
'Installed. Search CampusClean in Start menu.'

