param([ValidateSet(5, 6)][int]$Part = 5, [int]$Wait = 14, [string[]]$Keys = @(), [string]$Shot, [string]$Swf)
# Start a debug build in the menu (5) or in a run (6), send keys to it and take a picture of the window. The save is put back.
$work = if ($env:SEEDS_WORK) { $env:SEEDS_WORK } elseif ($env:EID_FLASH_WORK) { $env:EID_FLASH_WORK } else { "$env:USERPROFILE\flash-isaac-decomp" }
if (-not $Swf) { $Swf = "$work\build\seeds\isaac_seeds_debug.swf" }
if (Get-Process flashplayer_32_sa -ErrorAction SilentlyContinue) { throw "a Flash Player is already running" }
$so = Get-ChildItem "$env:APPDATA\Macromedia\Flash Player\#SharedObjects\*\localhost\so.sol" | Sort-Object LastWriteTime | Select-Object -Last 1
$keep = Join-Path $env:TEMP "seeds-test-so.sol"
Copy-Item $so.FullName $keep -Force
$copy = "$work\build\seeds\demo11$Part.swf"
Copy-Item $Swf $copy -Force
$i = New-Object Diagnostics.ProcessStartInfo "$work\tools\flashplayer_32_sa.exe", "`"$copy`""
$i.UseShellExecute = $false
Add-Type -Name Win -Namespace Seeds -MemberDefinition @"
[DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int ht, uint flags);
[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
"@
$front = [Seeds.Win]::GetForegroundWindow()
$p = [Diagnostics.Process]::Start($i)
# behind the other windows, so it doesn't take the keys of whoever is using the computer
for ($t = 0; $t -lt 50 -and $p.MainWindowHandle -eq 0; $t++) { Start-Sleep -Milliseconds 100; $p.Refresh() }
[Seeds.Win]::SetWindowPos($p.MainWindowHandle, [IntPtr]1, 0, 0, 0, 0, 0x13) | Out-Null
[Seeds.Win]::SetForegroundWindow($front) | Out-Null
Start-Sleep $Wait
$n = 0
foreach ($k in $Keys) {
  if ($k -eq "shot") { Start-Sleep -Milliseconds 700; & "$PSScriptRoot\shot.ps1" -ProcId $p.Id -Out ($Shot -replace "\.png$", "$n.png"); $n++ }
  elseif ($k -like "wait:*") { Start-Sleep -Milliseconds ([int]$k.Substring(5)) }
  else { & "$PSScriptRoot\post.ps1" -ProcId $p.Id -Keys $k }
}
$p.CloseMainWindow() | Out-Null
if (-not $p.WaitForExit(5000)) { $p.Kill(); $p.WaitForExit() }
Remove-Item $copy
Copy-Item $keep $so.FullName -Force
