param([string]$Swf, [int]$Seconds = 75, [int]$Floors = 2, [string]$Shots, [int[]]$Parts = (0, 1, 2, 3, 4))
# Start a debug build in the projector (not through the launcher, which would send achievements), once for every run of the
# scripted test and all at the same time, wait until they are done, close them and compare the runs. The save (so.sol) is
# put back afterwards. (Start-Process doesn't work here: the projector then opens without the movie.)
$work = if ($env:SEEDS_WORK) { $env:SEEDS_WORK } elseif ($env:EID_FLASH_WORK) { $env:EID_FLASH_WORK } else { "$env:USERPROFILE\flash-isaac-decomp" }
if (-not $Swf) { $Swf = "$work\build\seeds\isaac_seeds_debug.swf" }
if (Get-Process flashplayer_32_sa -ErrorAction SilentlyContinue) { throw "a Flash Player is already running" }
$so = Get-ChildItem "$env:APPDATA\Macromedia\Flash Player\#SharedObjects\*\localhost\so.sol" | Sort-Object LastWriteTime | Select-Object -Last 1
$dir = $so.DirectoryName
$keep = Join-Path $env:TEMP "seeds-test-so.sol"
Copy-Item $so.FullName $keep -Force
$players = @()
foreach ($n in $Parts) {
  $log = "$dir\tfm_sdtest$n.sol"
  if (Test-Path $log) { Remove-Item $log }
  $copy = "$work\build\seeds\test$Floors$n.swf"
  Copy-Item $Swf $copy -Force
  $i = New-Object Diagnostics.ProcessStartInfo "$work\tools\flashplayer_32_sa.exe", "`"$copy`""
  $i.UseShellExecute = $false
  $players += [pscustomobject]@{ Part = $n; Log = $log; Process = [Diagnostics.Process]::Start($i) }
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
  Remove-Item "$work\build\seeds\test$Floors$($x.Part).swf"
}
Copy-Item $keep $so.FullName -Force
python "$PSScriptRoot\compare.py"
