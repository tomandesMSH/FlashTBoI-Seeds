param([string]$Swf, [int]$Seconds = 75, [string[]]$Ranges = "12", [string]$Shots, [int[]]$Parts = (0, 1, 2, 3, 4))
# Start a debug build in the projector (not through the launcher, which would send achievements), once for every run of the
# scripted test and all at the same time, wait until they are done, close them and compare the runs. The save (so.sol) is
# put back afterwards. -Ranges 12,34 plays
# floors 1 - 2 and 3 - 4 (in separate players; the floors before are only generated), -Parts the runs of seeds_debug.as.
# Lists need: powershell -Command "& .\run.ps1 -Parts 0,1" (Start-Process doesn't work here: the projector then opens without the movie.)
$work = if ($env:SEEDS_WORK) { $env:SEEDS_WORK } elseif ($env:EID_FLASH_WORK) { $env:EID_FLASH_WORK } else { "$env:USERPROFILE\flash-isaac-decomp" }
if (-not $Swf) { $Swf = "$work\build\seeds\isaac_seeds_debug.swf" }
if (Get-Process flashplayer_32_sa -ErrorAction SilentlyContinue) { throw "a Flash Player is already running" }
$so = Get-ChildItem "$env:APPDATA\Macromedia\Flash Player\#SharedObjects\*\localhost\so.sol" | Sort-Object LastWriteTime | Select-Object -Last 1
$dir = $so.DirectoryName
$keep = Join-Path $env:TEMP "seeds-test-so.sol"
Copy-Item $so.FullName $keep -Force
Remove-Item "$dir\tfm_sdtest*.sol"
$players = @()
Add-Type -Name Win -Namespace Seeds -MemberDefinition '[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);'
foreach ($n in ($Ranges | ForEach-Object { $r = $_; $Parts | ForEach-Object { "$r$_" } })) {
  $log = "$dir\tfm_sdtest$n.sol"
  $copy = "$work\build\seeds\test$n.swf"
  Copy-Item $Swf $copy -Force
  $i = New-Object Diagnostics.ProcessStartInfo "$work\tools\flashplayer_32_sa.exe", "`"$copy`""
  $i.UseShellExecute = $false
  $players += [pscustomobject]@{ Part = $n; Log = $log; Process = [Diagnostics.Process]::Start($i) }
  $players[-1].Process.PriorityClass = "BelowNormal"
}
# out of the way of whoever is using the computer (7: minimized, without taking the focus)
if (-not $Shots) {
  foreach ($x in $players) {
    for ($t = 0; $t -lt 50 -and $x.Process.MainWindowHandle -eq 0; $t++) { Start-Sleep -Milliseconds 100; $x.Process.Refresh() }
    [Seeds.Win]::ShowWindow($x.Process.MainWindowHandle, 7) | Out-Null
  }
}
$end = (Get-Date).AddSeconds($Seconds)
while ((Get-Date) -lt $end) {
  Start-Sleep 1
  $left = $players | Where-Object { -not $_.Process.HasExited -and -not ((Test-Path $_.Log) -and ((Get-Content $_.Log -Raw -ErrorAction SilentlyContinue) -match "DONE|STUCK")) }
  if (-not $left) { break }
}
foreach ($x in $players) {
  if ($Shots) { & "$PSScriptRoot\shot.ps1" -ProcId $x.Process.Id -Out "$Shots$($x.Part).png" }
  $x.Process.CloseMainWindow() | Out-Null
}
foreach ($x in $players) {
  if (-not $x.Process.WaitForExit(5000)) { $x.Process.Kill(); $x.Process.WaitForExit() }
  Remove-Item "$work\build\seeds\test$($x.Part).swf"
}
Copy-Item $keep $so.FullName -Force
python "$PSScriptRoot\compare.py"
