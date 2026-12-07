# Padbridge 電腦端安裝（Wi-Fi 接收程式＋右下角小圖示）。重跑＝更新。
# 裝好之後在右下角小圖示選「加一支手機（掃 QR）」，用手機 App 掃就配好了。
# 做三件事：
#   1. 防火牆只開 UDP 47801，而且只收同一個區網來的封包
#   2. 建一個「登入時自動啟動」的排程，用你的身分、一般權限、在背景跑接收程式
#   3. 立刻啟動，確認有在聽
# 進度和結果顯示在一個小視窗裡，不開黑色主控台、不用按 Enter（0.16.1 起）。自動更新叫我時（-Update 版本），成功了 5 秒後自己關掉。
# 移除：powershell -ExecutionPolicy Bypass -File install.ps1 -Uninstall
#
# install-rev: 2
#   ↑ 防火牆規則或排程的內容有改才加 1。接收程式自動更新時只比這個數字決定要不要重跑安裝（會跳管理員確認）；
#     只改註解、說明文字、視窗外觀不用動它。
param([switch]$Uninstall, [string]$Dir, [string]$User, [string]$Update, [switch]$Elevated)
$ErrorActionPreference = 'Stop'
$dir = $(if ($Dir) { $Dir } else { Join-Path $env:LOCALAPPDATA 'Padbridge' })
# 提升權限後可能變成另一個管理員帳號：資料夾與排程的使用者一律用「原本那個人」的（由呼叫端傳進來）
if (-not $User) { $User = "$env:USERDOMAIN\$env:USERNAME" }
$rule = 'Padbridge UDP'
$task = 'Padbridge'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
$title = $(if ($Uninstall) { '移除 Padbridge' } elseif ($Update) { "Padbridge 更新到 $Update" } else { '安裝 Padbridge' })

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    # 防火牆和排程要管理員權限：用「以系統管理員身分執行」把自己再叫一次（隱藏主控台，進度改在小視窗裡看），這一個隨即結束
    Write-Host 'Padbridge：需要管理員權限，Windows 跳出確認時請按「是」…'
    $a = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`" -Elevated -Dir `"$dir`" -User `"$User`""
    if ($Uninstall) { $a += ' -Uninstall' }
    if ($Update) { $a += " -Update `"$Update`"" }
    while ($true) {
        try { Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -ArgumentList $a; exit 0 }
        catch {
            $why = $_.Exception.Message
            $inner = $_.Exception.InnerException
            $canceled = ($inner -is [ComponentModel.Win32Exception] -and $inner.NativeErrorCode -eq 1223) -or ($_.Exception -is [ComponentModel.Win32Exception] -and $_.Exception.NativeErrorCode -eq 1223)
            $msg = $(if ($Uninstall) { "沒有取得管理員權限，所以還沒移除。" }
                elseif ($Update) { "沒有取得管理員權限，所以這次更新的防火牆／自動啟動設定還沒套用。`n新版程式已經放好了，Padbridge 照常可以用。" }
                else { "沒有取得管理員權限，所以還沒裝好。`n安裝要設定防火牆和「登入時自動啟動」，Windows 會問一次要不要允許。" })
            if (-not $canceled) { $msg += "`n`n（$why）" }
            $msg += "`n`n要再試一次，請按「重試」，然後在 Windows 的確認視窗按「是」。"
            $owner = New-Object System.Windows.Forms.Form
            $owner.TopMost = $true; $owner.ShowInTaskbar = $false; $owner.StartPosition = 'CenterScreen'; $owner.Size = New-Object System.Drawing.Size(1, 1); $owner.Opacity = 0
            $owner.Show()
            $r = [System.Windows.Forms.MessageBox]::Show($owner, $msg, $title, 'RetryCancel', 'Warning')
            $owner.Dispose()
            if ($r -ne 'Retry') { exit 0 }
        }
    }
}

# ---------------- 以下是管理員身分：小視窗顯示進度與結果 ----------------
# 小視窗的圖示：跟右下角一樣的淡紫色彎月
$bmp = New-Object System.Drawing.Bitmap 32, 32
$gr = [System.Drawing.Graphics]::FromImage($bmp)
$gr.SmoothingMode = 'AntiAlias'
$gr.FillEllipse((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 186, 160, 255))), 3, 3, 26, 26)
$gr.CompositingMode = 'SourceCopy'
$gr.FillEllipse((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::Transparent)), 12, 0, 24, 24)
$gr.Dispose()

$font = New-Object System.Drawing.Font('Microsoft JhengHei UI', 10)
$f = New-Object System.Windows.Forms.Form
$f.Text = $title; $f.TopMost = $true; $f.StartPosition = 'CenterScreen'
$f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false
$f.Icon = [System.Drawing.Icon]::FromHandle($bmp.GetHicon()); $f.BackColor = [System.Drawing.Color]::White
$f.ClientSize = New-Object System.Drawing.Size(500, 236)
$steps = New-Object System.Windows.Forms.Label
$steps.Left = 20; $steps.Top = 18; $steps.Width = 460; $steps.Height = 100; $steps.Font = $font
$res = New-Object System.Windows.Forms.Label
$res.Left = 20; $res.Top = 122; $res.Width = 460; $res.Height = 62; $res.Font = New-Object System.Drawing.Font('Microsoft JhengHei UI', 10, [System.Drawing.FontStyle]::Bold)
$btn = New-Object System.Windows.Forms.Button
$btn.Text = '完成'; $btn.Width = 120; $btn.Height = 32; $btn.Left = 360; $btn.Top = 192; $btn.Font = $font; $btn.Enabled = $false
$btn.add_Click({ $f.Close() })
$btnCopy = New-Object System.Windows.Forms.Button
$btnCopy.Text = '複製錯誤訊息'; $btnCopy.Width = 140; $btnCopy.Height = 32; $btnCopy.Left = 210; $btnCopy.Top = 192; $btnCopy.Font = $font; $btnCopy.Visible = $false
$f.Controls.AddRange(@($steps, $res, $btn, $btnCopy))
$f.AcceptButton = $btn
$f.Show(); $f.Activate()
function Pump { [System.Windows.Forms.Application]::DoEvents() }
function Step([string]$text) { $steps.Text += "$text`r`n"; Pump }
$installLog = Join-Path $dir 'install.log'
function Write-InstallLog([string]$text) { try { "$(Get-Date -Format s) $text" | Out-File -Append -Encoding utf8 $installLog } catch {} }

$ok = $true; $err = ''
try {
    if ($Uninstall) {
        Step '正在移除…'
        Stop-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue
        Unregister-ScheduledTask -TaskName $task -Confirm:$false -ErrorAction SilentlyContinue
        Get-NetFirewallRule -DisplayName $rule -ErrorAction SilentlyContinue | Remove-NetFirewallRule
        Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*PadbridgeReceiver.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
        Step '✓ 已停止接收程式、移除「登入時自動啟動」和防火牆規則'
    } else {
        foreach ($need in 'PadbridgeReceiver.ps1', 'PadbridgeQr.cs', 'PadbridgeFrames.cs', 'PadbridgeKeys.cs', 'PadbridgeUpdate.cs') {
            if (-not (Test-Path (Join-Path $dir $need))) { throw "找不到 $dir 裡的程式檔（$need），請重新下載安裝包。" }
        }
        # 0.10.0 起沒有藍牙模式：清掉舊版留下的藍牙相關檔案（不動電腦的藍牙設定）
        foreach ($old in 'PadbridgeBleKick.ps1', 'PadbridgeBlePair.ps1', 'blepair.exe', 'blepair.cs', 'ble-phone.txt', 'phone-bt.txt', 'pair-result.txt') {
            Remove-Item -LiteralPath (Join-Path $dir $old) -Force -ErrorAction SilentlyContinue
        }
        Get-ChildItem $dir -Filter 'phone-*.bt' -ErrorAction SilentlyContinue | Remove-Item -Force

        Get-NetFirewallRule -DisplayName $rule -ErrorAction SilentlyContinue | Remove-NetFirewallRule
        New-NetFirewallRule -DisplayName $rule -Direction Inbound -Protocol UDP -LocalPort 47801 `
            -RemoteAddress LocalSubnet -Action Allow -Profile Any | Out-Null
        Step '✓ 防火牆：UDP 47801，只收家裡網路（區網）'

        $recv = Join-Path $dir 'PadbridgeReceiver.ps1'
        # Windows 11 預設終端機是 Windows Terminal：排程叫起來的 powershell 會被交給它開成一般視窗，-WindowStyle Hidden 藏不掉，
        # 變成一直開著的黑視窗，使用者一關就等於關掉接收程式（11-23 一台筆電實際發生）。conhost --headless 在背景代管主控台、不開任何視窗；
        # Windows 10 1809（組建 17763）起才有，更舊的照原本的做法。
        if ([Environment]::OSVersion.Version.Build -ge 17763) {
            $a = New-ScheduledTaskAction -Execute (Join-Path $env:WINDIR 'System32\conhost.exe') -Argument ("--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$recv`"")
        } else {
            $a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ("-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$recv`"")
        }
        $t = New-ScheduledTaskTrigger -AtLogOn -User $User
        $p = New-ScheduledTaskPrincipal -UserId $User -LogonType Interactive -RunLevel Limited
        $s = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
        # 重裝時先停掉舊的接收程式
        Stop-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue
        Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*PadbridgeReceiver.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
        Register-ScheduledTask -TaskName $task -Action $a -Trigger $t -Principal $p -Settings $s -Force | Out-Null
        Step '✓ 登入時自動啟動（在背景跑，不開視窗）'
        Start-ScheduledTask -TaskName $task
        Step '　正在啟動接收程式…'
        $ep = $null; $sw = [Diagnostics.Stopwatch]::StartNew()
        while (-not $ep -and $sw.ElapsedMilliseconds -lt 10000) {
            for ($i = 0; $i -lt 10; $i++) { Pump; Start-Sleep -Milliseconds 50 }
            $ep = Get-NetUDPEndpoint -LocalPort 47801 -ErrorAction SilentlyContinue
        }
        if (-not $ep) { throw '接收程式沒有起來（UDP 47801 沒有在聽）。' }
        $steps.Text = $steps.Text.Replace("　正在啟動接收程式…`r`n", '')
        Step '✓ 接收程式已啟動，正在聽 UDP 47801'
    }
} catch { $ok = $false; $err = $_.Exception.Message }

if ($ok) {
    $res.ForeColor = [System.Drawing.Color]::FromArgb(255, 30, 120, 60)
    $res.Text = $(if ($Uninstall) { '已移除 Padbridge 接收端。' }
        elseif ($Update) { "已更新到 $Update。右下角的月亮小圖示是新版。" }
        else { "裝好了。右下角有月亮小圖示：按右鍵 →「加一支手機（掃 QR）」，`n用手機 Padbridge App 掃就配好了（之後每次登入會自己啟動）。" })
    Write-InstallLog "$(if ($Uninstall) { 'uninstall' } else { 'install' }) ok$(if ($Update) { " (update $Update)" })"
} else {
    $res.ForeColor = [System.Drawing.Color]::FromArgb(255, 190, 30, 30)
    $res.Text = "✗ $err`n可以按「複製錯誤訊息」，貼給開發者回報問題。"
    $btnCopy.Visible = $true
    $btnCopy.add_Click({ [System.Windows.Forms.Clipboard]::SetText("$title`r`n$($steps.Text)✗ $err"); $btnCopy.Text = '已複製' })
    Write-InstallLog "$(if ($Uninstall) { 'uninstall' } else { 'install' }) FAILED: $err"
}
$btn.Enabled = $true; $btn.Focus() | Out-Null
# 自動更新成功：倒數 5 秒自己關（使用者可以直接按「完成」或關掉）；其他情況等使用者按
$left = $(if ($ok -and $Update) { 5 } else { -1 })
$tick = [Diagnostics.Stopwatch]::StartNew()
while ($f.Visible) {
    Pump; Start-Sleep -Milliseconds 50
    if ($left -ge 0) {
        $btn.Text = "完成（$left）"
        if ($tick.ElapsedMilliseconds -ge 1000) { $tick.Restart(); $left--; if ($left -lt 0) { $f.Close() } }
    }
}
$f.Dispose()
exit $(if ($ok) { 0 } else { 1 })
