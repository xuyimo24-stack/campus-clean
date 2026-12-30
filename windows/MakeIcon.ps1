# Native WPF vector to multi-resolution Windows ICO, no third-party runtime.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Xaml
$base=$PSScriptRoot
[xml]$xml=Get-Content -LiteralPath (Join-Path $base 'Icon.xaml') -Raw -Encoding UTF8
$drawing=[Windows.Markup.XamlReader]::Load([Xml.XmlNodeReader]::new($xml))
$sizes=@(16,24,32,48,64,96,128,256)
function Render-Icon([int]$n){
 $vis=[Windows.Media.DrawingVisual]::new();$dc=$vis.RenderOpen()
 try{$dc.PushTransform([Windows.Media.ScaleTransform]::new(($n/256.0),($n/256.0)));$dc.DrawDrawing($drawing);$dc.Pop()}finally{$dc.Close()}
 $bmp=[Windows.Media.Imaging.RenderTargetBitmap]::new($n,$n,96,96,[Windows.Media.PixelFormats]::Pbgra32)
 $bmp.Render($vis);$bmp.Freeze();return $bmp
}
function PngBytes($bmp){
 $enc=[Windows.Media.Imaging.PngBitmapEncoder]::new();$enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
 $s=[IO.MemoryStream]::new();try{$enc.Save($s);return ,$s.ToArray()}finally{$s.Dispose()}
}
$images=@();foreach($n in $sizes){$bmp=Render-Icon $n;$png=PngBytes $bmp;$images+=,[pscustomobject]@{Size=$n;Bitmap=$bmp;Bytes=$png}}
$path=Join-Path $base 'CampusClean.ico';$temp=$path+'.new';$f=[IO.File]::Create($temp);$writer=[IO.BinaryWriter]::new($f)
try{
 $writer.Write([uint16]0);$writer.Write([uint16]1);$writer.Write([uint16]$images.Count);$off=6+16*$images.Count
 foreach($im in $images){$w=if($im.Size -eq 256){[byte]0}else{[byte]$im.Size};$writer.Write($w);$writer.Write($w);$writer.Write([byte]0);$writer.Write([byte]0);$writer.Write([uint16]1);$writer.Write([uint16]32);$writer.Write([uint32]$im.Bytes.Length);$writer.Write([uint32]$off);$off+=$im.Bytes.Length}
 foreach($im in $images){$writer.Write([byte[]]$im.Bytes)}
}finally{$writer.Dispose();$f.Dispose()}
# Verify every ICO directory entry and PNG dimension before replacing the installed icon.
$raw=[IO.File]::ReadAllBytes($temp);$count=[BitConverter]::ToUInt16($raw,4)
if($count -ne $sizes.Count){throw 'ICO count mismatch'}
for($i=0;$i -lt $count;$i++){$o=6+$i*16;$w=if($raw[$o] -eq 0){256}else{[int]$raw[$o]};$h=if($raw[$o+1] -eq 0){256}else{[int]$raw[$o+1]};$len=[BitConverter]::ToUInt32($raw,$o+8);$offset=[BitConverter]::ToUInt32($raw,$o+12);if($w -ne $sizes[$i] -or $h -ne $w -or ($offset+$len) -gt $raw.Length){throw 'ICO invalid directory'};$s=[IO.MemoryStream]::new($raw,[int]$offset,[int]$len);try{$frame=[Windows.Media.Imaging.BitmapFrame]::Create($s,[Windows.Media.Imaging.BitmapCreateOptions]::PreservePixelFormat,[Windows.Media.Imaging.BitmapCacheOption]::OnLoad);if($frame.PixelWidth -ne $w -or $frame.PixelHeight -ne $h){throw 'PNG size mismatch'}}finally{$s.Dispose()};"Verified $($w)x$h ($len bytes)"}
if(Test-Path -LiteralPath $path){$backup=$path+'.previous';if(Test-Path -LiteralPath $backup){[IO.File]::Delete($backup)};[IO.File]::Replace($temp,$path,$backup);[IO.File]::Delete($backup)}else{[IO.File]::Move($temp,$path)}
# Contact sheet: practical Windows sizes on light and dark shell surfaces.
$visual=[Windows.Media.DrawingVisual]::new();$d=$visual.RenderOpen()
try{
 $white=[Windows.Media.SolidColorBrush]::new([Windows.Media.ColorConverter]::ConvertFromString('#F5F7FA'));$dark=[Windows.Media.SolidColorBrush]::new([Windows.Media.ColorConverter]::ConvertFromString('#27313C'))
 $d.DrawRectangle($white,$null,[Windows.Rect]::new(0,0,560,300));$d.DrawRectangle($dark,$null,[Windows.Rect]::new(0,300,560,300))
 foreach($top in @(0,300)){
  foreach($item in @(@{N=256;X=15;Y=20},@{N=48;X=345;Y=76},@{N=32;X=447;Y=84},@{N=16;X=518;Y=92})){
   $im=$images|Where-Object Size -eq $item.N;$d.DrawImage($im.Bitmap,[Windows.Rect]::new($item.X,($item.Y+$top),$item.N,$item.N))
  }
 }
}finally{$d.Close()}
$preview=[Windows.Media.Imaging.RenderTargetBitmap]::new(560,600,96,96,[Windows.Media.PixelFormats]::Pbgra32);$preview.Render($visual);[IO.File]::WriteAllBytes((Join-Path $base 'Icon-Preview.png'),[byte[]](PngBytes $preview))
[IO.File]::WriteAllBytes((Join-Path $base 'CampusClean-256.png'),[byte[]]($images|Where-Object Size -eq 256).Bytes)
"Generated $path"

