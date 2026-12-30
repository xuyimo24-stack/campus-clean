param([switch]$SmokeTest,[string]$FixtureRoot='')
$ErrorActionPreference='Stop'
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Xaml
. (Join-Path $PSScriptRoot 'Core.ps1')
$config=New-Config
if($FixtureRoot){
 if(-not $SmokeTest -or -not (Under $FixtureRoot $PSScriptRoot) -or (Split-Path -Leaf $FixtureRoot) -notmatch '^test-[a-f0-9]{32}$' -or (IsLink $FixtureRoot)){throw 'Invalid fixture scope'}
 $config.TestMode=$true;$config.DownloadRoots=@((Join-Path $FixtureRoot 'Downloads'));$config.Roots=@($config.DownloadRoots)+@((Join-Path $FixtureRoot 'Cache'));$config.Quarantine=Join-Path $FixtureRoot 'D-Quarantine';$config.MigrateRoot=Join-Path $FixtureRoot 'D-Archive';$config.MigrateSource=$config.DownloadRoots[0];$config.Rules=@([pscustomobject]@{Root=(Join-Path $FixtureRoot 'Cache');Days=14;App='';Reason='fixture cache'})
}
$corePath=Join-Path $PSScriptRoot 'Core.ps1'
[xml]$xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="CampusClean｜校园电脑整理 · Windows" Width="1160" Height="770" MinWidth="930" MinHeight="600" WindowStartupLocation="CenterScreen" Background="#F2F5F7" FontFamily="Microsoft YaHei UI" FontSize="13">
 <Window.Resources>
  <Style TargetType="Button">
   <Setter Property="Padding" Value="15,8"/><Setter Property="Margin" Value="0,0,9,0"/><Setter Property="Cursor" Value="Hand"/><Setter Property="BorderThickness" Value="0"/><Setter Property="Background" Value="#E5EDF0"/><Setter Property="Foreground" Value="#15323D"/><Setter Property="FontWeight" Value="SemiBold"/>
   <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border Background="{TemplateBinding Background}" CornerRadius="7" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter Property="Opacity" Value="0.85"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.42"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style x:Key="Accent" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}"><Setter Property="Background" Value="#047D78"/><Setter Property="Foreground" Value="White"/></Style>
  <Style x:Key="Danger" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}"><Setter Property="Background" Value="#FFE8E5"/><Setter Property="Foreground" Value="#9D3529"/></Style>
  <Style TargetType="DataGrid"><Setter Property="AutoGenerateColumns" Value="False"/><Setter Property="CanUserAddRows" Value="False"/><Setter Property="CanUserDeleteRows" Value="False"/><Setter Property="IsReadOnly" Value="True"/><Setter Property="SelectionMode" Value="Extended"/><Setter Property="SelectionUnit" Value="FullRow"/><Setter Property="GridLinesVisibility" Value="Horizontal"/><Setter Property="HorizontalGridLinesBrush" Value="#E8EDF1"/><Setter Property="AlternatingRowBackground" Value="#F5F9FA"/><Setter Property="RowBackground" Value="White"/><Setter Property="BorderBrush" Value="#DCE4E7"/><Setter Property="BorderThickness" Value="1"/><Setter Property="RowHeight" Value="34"/><Setter Property="HeadersVisibility" Value="Column"/><Setter Property="EnableRowVirtualization" Value="True"/><Setter Property="EnableColumnVirtualization" Value="True"/></Style>
  <Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="#E9F0F2"/><Setter Property="Foreground" Value="#344B54"/><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="Padding" Value="10,9"/><Setter Property="BorderThickness" Value="0"/></Style>
  <Style TargetType="TabItem"><Setter Property="Padding" Value="23,10"/><Setter Property="Foreground" Value="#1F404A"/><Setter Property="FontSize" Value="14"/></Style>
  <Style TargetType="TextBlock"><Setter Property="Foreground" Value="#243D47"/></Style>
 </Window.Resources>
 <Grid>
  <Grid.RowDefinitions><RowDefinition Height="100"/><RowDefinition Height="*"/><RowDefinition Height="66"/></Grid.RowDefinitions>
  <Border Grid.Row="0" Background="#102F39" Padding="28,15">
   <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
    <StackPanel VerticalAlignment="Center">
     <TextBlock Text="CampusClean   /   校园电脑整理" Foreground="White" FontSize="25" FontWeight="Bold"/>
     <TextBlock Text="为学习与创作工作流而生 · 本地离线 · 预览后操作" Foreground="#C2DDDF" Margin="0,6,0,0"/>
    </StackPanel>
    <Border Grid.Column="1" Background="#214754" CornerRadius="16" Padding="15,9" VerticalAlignment="Center">
     <TextBlock x:Name="Protection" Foreground="#B9F6DF" FontWeight="SemiBold" Text="项目保护已启用"/>
    </Border>
   </Grid>
  </Border>
  <TabControl Grid.Row="1" Background="White" Margin="22,18,22,12" BorderBrush="#DCE4E7">
   <TabItem Header="01  概览">
    <Grid Margin="19"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
     <Grid Grid.Row="0"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
      <Border Background="#F2F8F7" CornerRadius="11" Padding="20,16" Margin="0,0,8,10"><StackPanel>
       <TextBlock x:Name="CLabel" Text="系统盘" FontSize="15" FontWeight="SemiBold"/><TextBlock x:Name="CFree" FontSize="32" FontWeight="Bold" Margin="0,4"/><TextBlock x:Name="CInfo" Foreground="#5E747A"/><ProgressBar x:Name="CUsage" Height="8" Margin="0,13,0,0" Foreground="#047D78" Background="#DCEAE9" Maximum="100"/>
      </StackPanel></Border>
      <Border Grid.Column="1" Background="#F2F6FB" CornerRadius="11" Padding="20,16" Margin="8,0,0,10"><StackPanel>
       <TextBlock x:Name="DLabel" Text="数据盘" FontSize="15" FontWeight="SemiBold"/><TextBlock x:Name="DFree" FontSize="32" FontWeight="Bold" Margin="0,4"/><TextBlock x:Name="DInfo" Foreground="#5E747A"/><ProgressBar x:Name="DUsage" Height="8" Margin="0,13,0,0" Foreground="#3C7BA5" Background="#DCE8F2" Maximum="100"/>
      </StackPanel></Border>
     </Grid>
     <Grid Grid.Row="1" Margin="0,12,0,12"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <StackPanel><TextBlock Text="大文件定位" FontWeight="Bold" FontSize="18"/><TextBlock Text="扫描个人常用目录，显示 ≥ 50 MB 的文件；重要项目和链接跳过，结果只供查看。" FontSize="12" Foreground="#677B83" Margin="0,4,0,0"/></StackPanel>
      <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center"><Button x:Name="RefreshDrive" Content="刷新空间"/><Button x:Name="ScanLarge" Style="{StaticResource Accent}" Content="定位大文件"/></StackPanel>
     </Grid>
     <DataGrid x:Name="LargeGrid" Grid.Row="2"><DataGrid.Columns><DataGridTextColumn Header="名称" Binding="{Binding Name}" Width="185"/><DataGridTextColumn Header="大小" Binding="{Binding Size}" Width="100"/><DataGridTextColumn Header="修改日期" Binding="{Binding Changed}" Width="100"/><DataGridTextColumn Header="路径（只读）" Binding="{Binding Path}" Width="*"/></DataGrid.Columns></DataGrid>
    </Grid>
   </TabItem>
   <TabItem Header="02  清理">
    <Grid Margin="19"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
     <Grid Margin="0,0,0,14"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <StackPanel><TextBlock Text="清理建议 · 默认只扫描" FontSize="20" FontWeight="Bold"/><TextBlock Text="仅旧安装包、受控缓存。Ctrl / Shift 多选，再移入本地隔离区。" Foreground="#677B83" TextWrapping="Wrap" Margin="0,6,0,0"/><TextBlock Text="同盘隔离不会释放该盘空间；请在记录中确认后永久删除。" Foreground="#A66D35" Margin="0,3,0,0" FontSize="12"/></StackPanel>
      <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center"><Button x:Name="ScanCleanup" Content="扫描建议" Style="{StaticResource Accent}"/><Button x:Name="Quarantine" Content="隔离选中"/></StackPanel>
     </Grid>
     <DataGrid x:Name="CleanupGrid" Grid.Row="1"><DataGrid.Columns><DataGridTextColumn Header="名称" Binding="{Binding Name}" Width="165"/><DataGridTextColumn Header="大小" Binding="{Binding Size}" Width="93"/><DataGridTextColumn Header="理由" Binding="{Binding Reason}" Width="200"/><DataGridTextColumn Header="路径" Binding="{Binding Path}" Width="*"/></DataGrid.Columns></DataGrid>
     <TextBlock Grid.Row="2" x:Name="CleanupSummary" Text="尚未扫描；没有自动选择或删除。" Margin="0,12,0,0" Foreground="#536B75"/>
    </Grid>
   </TabItem>
   <TabItem Header="03  重复">
    <Grid Margin="19"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
     <Grid Margin="0,0,0,14"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <StackPanel><TextBlock Text="重复文件 · SHA256 内容核验" FontSize="20" FontWeight="Bold"/><TextBlock Text="先比大小与首尾摘要，再核对完整 SHA256，只展示完全一致的文件。不会自动删除。创作程序运行期间暂停哈希扫描。" TextWrapping="Wrap" Foreground="#677B83" Margin="0,6,0,0"/></StackPanel>
      <Button Grid.Column="1" x:Name="ScanDuplicates" Style="{StaticResource Accent}" Content="检查重复" VerticalAlignment="Center"/>
     </Grid>
     <DataGrid x:Name="DuplicateGrid" Grid.Row="1"><DataGrid.Columns><DataGridTextColumn Header="重复组" Binding="{Binding Group}" Width="70"/><DataGridTextColumn Header="名称" Binding="{Binding Name}" Width="200"/><DataGridTextColumn Header="大小" Binding="{Binding Size}" Width="100"/><DataGridTextColumn Header="路径" Binding="{Binding Path}" Width="*"/></DataGrid.Columns></DataGrid>
     <TextBlock x:Name="DuplicateSummary" Grid.Row="2" Text="尚未扫描；单次哈希总读取上限 4 GB，≥ 50 MB。" Margin="0,12,0,0" Foreground="#536B75"/>
    </Grid>
   </TabItem>
   <TabItem Header="04  迁移">
    <StackPanel Margin="24">
     <TextBlock Text="系统盘 → 数据盘 下载文件归档" FontSize="22" FontWeight="Bold"/>
     <TextBlock Text="先复制，完整 SHA256 校验，再移除源文件，记录中可以恢复。此版本只移动你明确选择的 系统盘 Downloads 独立文件，不搬运应用、作品工程或系统组件。" Margin="0,10,0,18" Foreground="#5D747D" TextWrapping="Wrap"/>
     <Border Background="#F2F8F7" CornerRadius="10" Padding="18" Margin="0,0,0,16"><StackPanel><TextBlock Text="源文件（原路径会改变）" FontWeight="Bold"/><TextBlock x:Name="MigrationSource" Text="尚未选择" TextWrapping="Wrap" Margin="0,6,0,16"/><TextBlock Text="目标盘 · 保留下载文件夹的相对目录结构" FontWeight="Bold"/><TextBlock x:Name="MigrationTarget" Text="尚未选择数据盘" TextWrapping="Wrap" Margin="0,6,0,0"/></StackPanel></Border>
     <StackPanel Orientation="Horizontal"><Button x:Name="ChooseMigration" Content="选择文件"/><Button x:Name="Migrate" Content="校验并迁移" Style="{StaticResource Accent}"/></StackPanel>
     <Border Background="#FFF5E6" CornerRadius="9" Padding="14" Margin="0,23,0,0"><TextBlock Text="重要：迁移不创建符号链接。创作程序运行时禁用迁移。软件、作品及工程源文件保持原位置。大型目录和被引用文件应先检查，不盲目搬运。" TextWrapping="Wrap" Foreground="#7F571F"/></Border>
    </StackPanel>
   </TabItem>
   <TabItem Header="05  记录">
    <Grid Margin="19"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
     <Grid Margin="0,0,0,14"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <StackPanel><TextBlock Text="操作记录 · 可恢复隔离区" FontSize="20" FontWeight="Bold"/><TextBlock Text="不覆盖同名文件。只有已验证的隔离件可永久删除；迁移件始终保留恢复记录。" TextWrapping="Wrap" Foreground="#677B83" Margin="0,6,0,0"/></StackPanel>
      <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center"><Button x:Name="RefreshRecords" Content="刷新"/><Button x:Name="Restore" Content="恢复选中"/><Button x:Name="Purge" Content="永久删除隔离件" Style="{StaticResource Danger}"/></StackPanel>
     </Grid>
     <DataGrid x:Name="RecordsGrid" Grid.Row="1"><DataGrid.Columns><DataGridTextColumn Header="类型" Binding="{Binding Type}" Width="92"/><DataGridTextColumn Header="状态" Binding="{Binding State}" Width="156"/><DataGridTextColumn Header="时间" Binding="{Binding Created}" Width="140"/><DataGridTextColumn Header="大小" Binding="{Binding Size}" Width="90"/><DataGridTextColumn Header="原路径" Binding="{Binding Source}" Width="260"/><DataGridTextColumn Header="现路径" Binding="{Binding Destination}" Width="*"/></DataGrid.Columns></DataGrid>
     <TextBlock Grid.Row="2" x:Name="QuarantineInfo" Text="本地隔离 · 每条操作独立 JSON 清单和 SHA256 · 恢复时检测原路径是否冲突" TextWrapping="Wrap" Foreground="#677B83" Margin="0,12,0,0"/>
    </Grid>
   </TabItem>
  </TabControl>
  <Border Grid.Row="2" Padding="22,9" Background="#E7EFF1">
   <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
    <StackPanel><TextBlock x:Name="StatusText" Text="准备就绪 · 所有操作默认预览，等待你选择" FontWeight="SemiBold" TextWrapping="Wrap"/><ProgressBar x:Name="Progress" Height="5" Margin="0,7,0,0" Maximum="100" Foreground="#047D78" Background="#C7D8DB"/></StackPanel>
    <Button Grid.Column="1" x:Name="CancelTask" Content="取消扫描" IsEnabled="False" Margin="16,0,0,0" VerticalAlignment="Center"/>
   </Grid>
  </Border>
 </Grid>
</Window>
'@
$reader=[System.Xml.XmlNodeReader]::new($xaml)
$window=[Windows.Markup.XamlReader]::Load($reader)
try{$icon=Join-Path $PSScriptRoot 'CampusClean-256.png';if(Test-Path -LiteralPath $icon){$window.Icon=[Windows.Media.Imaging.BitmapFrame]::Create([Uri]$icon)}}catch{}
foreach($name in @('CLabel','DLabel','QuarantineInfo','Protection','CFree','CInfo','CUsage','DFree','DInfo','DUsage','RefreshDrive','ScanLarge','ScanCleanup','Quarantine','LargeGrid','CleanupGrid','CleanupSummary','ScanDuplicates','DuplicateGrid','DuplicateSummary','ChooseMigration','Migrate','MigrationSource','MigrationTarget','RefreshRecords','Restore','Purge','RecordsGrid','StatusText','Progress','CancelTask')){
 Set-Variable -Name $name -Value ($window.FindName($name)) -Scope Script
}
$script:worker=$null;$script:migrationRow=$null;$script:state=$null
$CLabel.Text="$($config.SystemDrive) 系统盘"
$DLabel.Text=if($config.HasDataDrive){"$($config.DataDrive) 数据盘"}else{'无独立数据盘'}
$MigrationTarget.Text=if($config.HasDataDrive){$config.MigrateRoot}else{'无独立数据盘，不支持迁移'}
$QuarantineInfo.Text=$config.Quarantine+' · SHA256 清单 · 恢复时检查冲突'
$script:buttons=@($RefreshDrive,$ScanLarge,$ScanCleanup,$Quarantine,$ScanDuplicates,$ChooseMigration,$Migrate,$RefreshRecords,$Restore,$Purge)
function Refresh-Dashboard {
 foreach($d in @('C','D')){
  $free=Get-Variable ($d+'Free') -ValueOnly -Scope Script;$info=Get-Variable ($d+'Info') -ValueOnly -Scope Script;$bar=Get-Variable ($d+'Usage') -ValueOnly -Scope Script
  try{$letter=if($d -eq 'C'){$config.SystemDrive}else{if(-not $config.HasDataDrive){throw 'No data drive'};$config.DataDrive};$drive=[IO.DriveInfo]::new($letter);$total=$drive.TotalSize;$left=$drive.AvailableFreeSpace;$used=$total-$left;$free.Text=(SizeText $left)+' 可用';$info.Text="总计 $(SizeText $total)  ·  已用 $(SizeText $used)";$bar.Value=100*$used/$total}catch{$free.Text='不可用';$info.Text='无独立数据盘或驱动器未就绪';$bar.Value=0}
 }
 if(Rendering){$Protection.Text='创作保护 · 检测到创作程序'}else{$Protection.Text='项目保护已启用 · 未检测到创作程序'}
}
function Refresh-History{try{$RecordsGrid.ItemsSource=@(Read-Records $config)}catch{$StatusText.Text=$_.Exception.Message}}
function Confirm([string]$s,[string]$t='确认操作'){
 return ('Yes' -eq [Windows.MessageBox]::Show($window,$s,$t,[Windows.MessageBoxButton]::YesNo,[Windows.MessageBoxImage]::Warning))
}
function Notice([string]$s){if($SmokeTest){$script:smokeNotice=$s;return};$null=[Windows.MessageBox]::Show($window,$s,'CampusClean｜校园电脑整理',[Windows.MessageBoxButton]::OK,[Windows.MessageBoxImage]::Information)}
function Start-JobUI([string]$mode,$rows=@()){
 if($script:worker){return}
 $scan=$mode -in 'large','clean','duplicate'
 if(-not $scan -and @($rows).Count -gt 30){Notice '单次最多 30 个文件，请分批进行。';return}
 $script:state=[hashtable]::Synchronized(@{Message='正在准备…';Cancel=$false;Percent=0;Scanned=0;Truncated=$false})
 $script:worker=[PowerShell]::Create()
 $job={
  param($core,$cfg,$state,$mode,$rows)
  $ErrorActionPreference='Stop';. $core
  try{
   if($mode -in 'large','clean','duplicate'){
    $data=switch($mode){'large'{Scan-Large $cfg $state};'clean'{Scan-Cleanup $cfg $state};'duplicate'{Scan-Duplicates $cfg $state}}
    [pscustomobject]@{Ok=$true;Mode=$mode;Items=@($data);Count=$state.Scanned;Truncated=$state.Truncated;Canceled=$state.Cancel;Message='扫描完成'}
   }else{
    $good=0;$bad=[Collections.Generic.List[string]]::new();$i=0
    foreach($r in $rows){$i++;$state.Message="处理 $i / $(@($rows).Count) ：$($r.Name)";try{switch($mode){'quarantine'{$null=Move-Safe $r $cfg 'Quarantine'};'migrate'{$null=Move-Safe $r $cfg 'Migrate'};'restore'{Restore-Safe $r $cfg};'purge'{Purge-Safe $r $cfg}};$good++}catch{$bad.Add($_.Exception.Message)}}
    [pscustomobject]@{Ok=$true;Mode=$mode;Items=@();Good=$good;Bad=@($bad);Message="完成 $good 项；失败 $($bad.Count) 项"}
   }
  }catch{[pscustomobject]@{Ok=$false;Mode=$mode;Message=$_.Exception.Message}}
 }
 [void]$script:worker.AddScript($job).AddArgument($corePath).AddArgument($config).AddArgument($script:state).AddArgument($mode).AddArgument(@($rows))
 $script:resultHandle=$script:worker.BeginInvoke()
 foreach($b in $script:buttons){$b.IsEnabled=$false}
 $CancelTask.IsEnabled=$scan;$Progress.IsIndeterminate=$true;$StatusText.Text='正在准备…'
 $script:timer.Start()
}
$script:timer=[Windows.Threading.DispatcherTimer]::new();$script:timer.Interval=[TimeSpan]::FromMilliseconds(200)
$script:timer.Add_Tick({
 if(-not $script:worker){$script:timer.Stop();return}
 $StatusText.Text=$script:state.Message
 if(-not $script:resultHandle.IsCompleted){return}
 $script:timer.Stop()
 try{
  $out=@($script:worker.EndInvoke($script:resultHandle));$result=$out|Select-Object -Last 1
  if(-not $result -or -not $result.Ok){$StatusText.Text=if($result){$result.Message}else{'执行失败'};Notice $StatusText.Text}
  else{
   $suffix=if($result.Canceled){' · 已取消，保留部分结果'}elseif($result.Truncated){' · 达到本次安全扫描上限，可能仍有候选'}else{''}
   switch($result.Mode){
    'large'{$LargeGrid.ItemsSource=@($result.Items);$StatusText.Text="大文件 $(@($result.Items).Count) 项 · 读取 $($result.Count) 项$suffix"}
    'clean'{$CleanupGrid.ItemsSource=@($result.Items);$sum=(@($result.Items)|Measure-Object Bytes -Sum).Sum;$CleanupSummary.Text="候选 $(@($result.Items).Count) 个 · 合计 $(SizeText $sum) · 未执行删除$suffix";$StatusText.Text="清理扫描完成 · 读取 $($result.Count) 项"}
    'duplicate'{$DuplicateGrid.ItemsSource=@($result.Items);$DuplicateSummary.Text="核验匹配 $(@($result.Items).Count) 个文件$suffix · 仅供查看";$StatusText.Text='重复扫描完成'}
    default{
     $StatusText.Text=$result.Message
     if($result.Bad.Count -gt 0){Notice ($result.Message+[Environment]::NewLine+(($result.Bad|Select-Object -First 5)-join [Environment]::NewLine))}
     if($result.Mode -eq 'quarantine'){$CleanupGrid.ItemsSource=@();$CleanupSummary.Text='本次操作完成，请重新扫描查看剩余候选。'}
     if($result.Mode -eq 'migrate'){$script:migrationRow=$null;$MigrationSource.Text='尚未选择';$MigrationTarget.Text=$config.MigrateRoot}
     Refresh-History
    }
   }
  }
 }catch{$StatusText.Text=$_.Exception.Message;Notice $StatusText.Text}
 finally{
  $script:worker.Dispose();$script:worker=$null;$Progress.IsIndeterminate=$false;$Progress.Value=0
  foreach($b in $script:buttons){$b.IsEnabled=$true}
  $CancelTask.IsEnabled=$false
  Refresh-Dashboard
 }
})
$RefreshDrive.Add_Click({Refresh-Dashboard})
$ScanLarge.Add_Click({Start-JobUI 'large'})
$ScanCleanup.Add_Click({Start-JobUI 'clean'})
$ScanDuplicates.Add_Click({if(Rendering){Notice '检测到创作程序正在运行，先保护当前任务。关闭程序后再进行完整哈希校验。'}else{Start-JobUI 'duplicate'}})
$CancelTask.Add_Click({if($script:state){$script:state.Cancel=$true;$CancelTask.IsEnabled=$false;$StatusText.Text='等待当前读取结束…'}})
$Quarantine.Add_Click({
 $rows=@($CleanupGrid.SelectedItems)
 if($rows.Count -eq 0){Notice '先选择要隔离的文件。';return}
 $sum=($rows|Measure-Object Bytes -Sum).Sum
 if(Confirm "将 $($rows.Count) 个选中文件（$(SizeText $sum)）移至本地隔离区？先复制并核对 SHA256，再移除源；可恢复。同盘隔离不会增加空间。"){
  Start-JobUI 'quarantine' $rows
 }
})
$ChooseMigration.Add_Click({
 if(-not $config.HasDataDrive){Notice '未检测到独立数据盘，迁移不可用。';return}
 $dlg=[Microsoft.Win32.OpenFileDialog]::new();$dlg.InitialDirectory=$config.MigrateSource;$dlg.Title='选择系统盘 Downloads 中的独立文件';$dlg.Multiselect=$false
 if($dlg.ShowDialog($window)){
  try{$p=$dlg.FileName
   if(-not (Under $p $config.MigrateSource) -or -not (Under $p ($config.SystemDrive+'\')) -or (Protect $p $config) -or (IsLink $p)){throw '只能选择系统盘下载目录下不受保护的普通文件'}
   $f=Get-Snapshot $p;$script:migrationRow=Row $f '用户选择的独立文件'
   $MigrationSource.Text="$p  ·  $($script:migrationRow.Size)";$MigrationTarget.Text=Join-Path $config.MigrateRoot ($p.Substring((Full $config.MigrateSource).Length).TrimStart('\'))
  }catch{Notice $_.Exception.Message}
 }
})
$Migrate.Add_Click({
 if(-not $config.HasDataDrive){Notice '未检测到独立数据盘，迁移不可用。';return}
 if(-not $script:migrationRow){Notice '请先选择文件';return}
 if(Rendering){Notice '创作程序运行期间不搬运文件，请完成后再迁移';return}
 if(Confirm "核验并迁移到：$($MigrationTarget.Text) 。原路径将移除（不创建链接）。如果其他应用引用该路径，请不要迁移。"){Start-JobUI 'migrate' @($script:migrationRow)}
})
$RefreshRecords.Add_Click({Refresh-History})
$Restore.Add_Click({
 $rows=@($RecordsGrid.SelectedItems);if($rows.Count -eq 0){Notice '请选择操作记录';return}
 if(Confirm "恢复 $($rows.Count) 项到原路径？如果原路径已有文件，不覆盖。"){Start-JobUI 'restore' $rows}
})
$Purge.Add_Click({
 $rows=@($RecordsGrid.SelectedItems);if($rows.Count -eq 0){Notice '请选择已移走的隔离记录';return}
 if(Confirm "仅永久删除所选的已验证隔离文件。此操作不可恢复；不会删除迁移到数据盘的归档文件。确定继续？" '永久删除确认'){Start-JobUI 'purge' $rows}
})
$window.Add_Closing({param($s,$e);if($script:worker){$e.Cancel=$true;Notice '任务还在执行。请先取消扫描或等待当前文件操作完成，再关闭窗口。'}})
Refresh-Dashboard;Refresh-History
if($SmokeTest){
 if(-not $CFree -or -not $DInfo -or -not $CleanupGrid -or -not $RecordsGrid){throw 'Missing UI control'}
 $window.Measure([Windows.Size]::new(1160,770));$window.Arrange([Windows.Rect]::new(0,0,1160,770))
 "UI SMOKE PASSED; C: $($CFree.Text); D: $($DFree.Text); $($Protection.Text)"
 if($FixtureRoot){
  Start-JobUI 'clean'
  $smokeFrame=[Windows.Threading.DispatcherFrame]::new();$smokeTimer=[Windows.Threading.DispatcherTimer]::new();$smokeTimer.Interval=[TimeSpan]::FromMilliseconds(100);$smokeDeadline=[DateTime]::UtcNow.AddSeconds(15)
  $smokeTimer.Add_Tick({if(-not $script:worker -or [DateTime]::UtcNow -gt $smokeDeadline){$smokeFrame.Continue=$false;$smokeTimer.Stop()}})
  $smokeTimer.Start();[Windows.Threading.Dispatcher]::PushFrame($smokeFrame)
  if($script:worker -or $script:smokeNotice -or @($CleanupGrid.ItemsSource).Count -lt 1){throw "UI background fixture failed: $script:smokeNotice / $($StatusText.Text)"}
  "UI BACKGROUND SCAN PASSED: $($CleanupSummary.Text)"
 }
 $window.Close();exit 0
}
$null=$window.ShowDialog()

