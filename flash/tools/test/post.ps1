param([int]$ProcId, [string[]]$Keys, [int]$GapMs = 150)
# Send keys to the window of $ProcId without giving it the focus (window messages), so nobody at the computer is disturbed:
# names like F4, RETURN, ESCAPE, UP, DOWN, SPACE, or "text:N9AX" for characters.
Add-Type -Name Msg -Namespace Seeds -MemberDefinition @"
[DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
[DllImport("user32.dll")] public static extern uint MapVirtualKey(uint code, uint type);
[DllImport("user32.dll")] public static extern short VkKeyScan(char c);
"@
$vk = @{ RETURN = 0x0D; ESCAPE = 0x1B; SPACE = 0x20; LEFT = 0x25; UP = 0x26; RIGHT = 0x27; DOWN = 0x28; BACK = 0x08; F4 = 0x73; P = 0x50; R = 0x52 }
$h = (Get-Process -Id $ProcId).MainWindowHandle
function Send([int]$code) {
  $scan = [int64][Seeds.Msg]::MapVirtualKey($code, 0) -shl 16
  [Seeds.Msg]::PostMessage($h, 0x100, [IntPtr]$code, [IntPtr]($scan -bor 1)) | Out-Null
  Start-Sleep -Milliseconds 60
  [Seeds.Msg]::PostMessage($h, 0x101, [IntPtr]$code, [IntPtr]($scan -bor 0xC0000001L)) | Out-Null
  Start-Sleep -Milliseconds $GapMs
}
foreach ($k in $Keys) {
  if ($k -like "text:*") { foreach ($c in $k.Substring(5).ToCharArray()) { Send ([Seeds.Msg]::VkKeyScan($c) -band 0xFF) } }
  else { Send $vk[$k] }
}
