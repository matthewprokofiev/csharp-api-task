param([string]$Exe, [string]$Out)

Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public struct RECT { public int Left, Top, Right, Bottom; }
public static class Win {
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hgt, uint flags);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
    [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int attr, out RECT r, int size);
}
"@

$AE = [System.Windows.Automation.AutomationElement]
$Scope = [System.Windows.Automation.TreeScope]
$True_ = [System.Windows.Automation.Condition]::TrueCondition
$script:shots = 0
$script:fails = 0
$script:app = $null

function Get-Windows {
    $cond = [System.Windows.Automation.PropertyCondition]::new($AE::ProcessIdProperty, $script:app.Id)
    @($AE::RootElement.FindAll($Scope::Children, $cond))
}

function Get-Dialog {
    $cond = [System.Windows.Automation.PropertyCondition]::new($AE::ClassNameProperty, "#32770")
    foreach ($w in Get-Windows) {
        if ($w.Current.ClassName -eq "#32770") { return $w }
        $d = $w.FindFirst($Scope::Children, $cond)
        if ($d) { return $d }
    }
}

function Get-Window([string]$Title) {
    for ($i = 0; $i -lt 60; $i++) {
        $list = Get-Windows | Where-Object { $_.Current.ClassName -ne "#32770" }
        if ($Title) {
            $sub = foreach ($w in $list) { $w.FindAll($Scope::Children, [System.Windows.Automation.PropertyCondition]::new($AE::NameProperty, $Title)) }
            $list = @($list | Where-Object { $_.Current.Name -eq $Title }) + @($sub)
        }
        $found = $list | Where-Object { $_ } | Select-Object -First 1
        if ($found) { return $found }
        Start-Sleep -Milliseconds 500
    }
    throw "окно не найдено: $Title"
}

function Start-App {
    $path = (Resolve-Path $Exe).Path
    $script:app = Start-Process $path -WorkingDirectory (Split-Path $path) -PassThru
    $w = Get-Window
    Start-Sleep -Seconds 2
    [void][Win]::SetWindowPos([IntPtr]$w.Current.NativeWindowHandle, [IntPtr]::Zero, 0, 0, 1000, 650, 0x0040)
    Start-Sleep -Milliseconds 500
}

function Stop-App {
    if ($script:app -and -not $script:app.HasExited) { $script:app.Kill() }
}

function Find([string]$Id) {
    $cond = [System.Windows.Automation.PropertyCondition]::new($AE::AutomationIdProperty, $Id)
    for ($i = 0; $i -lt 16; $i++) {
        foreach ($w in Get-Windows) {
            $e = $w.FindFirst($Scope::Descendants, $cond)
            if ($e) { return $e }
        }
        Start-Sleep -Milliseconds 500
    }
    throw "элемент не найден: $Id"
}

function Click([string]$Id, [int]$Wait = 700) {
    (Find $Id).GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
    Start-Sleep -Milliseconds $Wait
}

function Type-Text([string]$Id, [string]$Text) {
    (Find $Id).GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).SetValue($Text)
    Start-Sleep -Milliseconds 300
}

function Toggle([string]$Id) {
    (Find $Id).GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern).Toggle()
    Start-Sleep -Milliseconds 500
}

function Select-Item([string]$Id, [int]$Wait = 700) {
    (Find $Id).GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern).Select()
    Start-Sleep -Milliseconds $Wait
}

function Get-Rows([string]$Id) {
    $types = [System.Windows.Automation.ControlType]
    $a = [System.Windows.Automation.PropertyCondition]::new($AE::ControlTypeProperty, $types::ListItem)
    $b = [System.Windows.Automation.PropertyCondition]::new($AE::ControlTypeProperty, $types::DataItem)
    @((Find $Id).FindAll($Scope::Descendants, [System.Windows.Automation.OrCondition]::new($a, $b)))
}

function Select-Row([string]$Id, [int]$Index = 0) {
    $rows = Get-Rows $Id
    if ($rows.Count -le $Index) { throw "в $Id строк: $($rows.Count), нужна строка $Index" }
    $rows[$Index].GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern).Select()
    Start-Sleep -Milliseconds 500
}

function Select-Combo([string]$Id, [int]$Index) {
    $p = (Find $Id).GetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern)
    $p.Expand()
    Start-Sleep -Milliseconds 500
    Select-Row $Id $Index
    $p.Collapse()
    Start-Sleep -Milliseconds 500
}

function Shot([string]$Name, [string]$Title) {
    $dialog = Get-Dialog
    $h = [IntPtr](Get-Window $Title).Current.NativeWindowHandle
    [void][Win]::SetCursorPos(1020, 760)
    if (-not $dialog) { [void][Win]::SetForegroundWindow($h) }
    Start-Sleep -Milliseconds 400
    $r = [RECT]::new()
    [void][Win]::DwmGetWindowAttribute($h, 9, [ref]$r, 16)
    $bmp = [System.Drawing.Bitmap]::new($r.Right - $r.Left, $r.Bottom - $r.Top)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($r.Left, $r.Top, 0, 0, $bmp.Size)
    $script:shots++
    $bmp.Save((Join-Path (Resolve-Path $Out).Path ("{0:00}_{1}.png" -f $script:shots, $Name)))
    $g.Dispose()
    $bmp.Dispose()
}

function Close-Message([int]$Button = 2) {
    for ($i = 0; $i -lt 10; $i++) {
        $d = Get-Dialog
        if ($d) { break }
        Start-Sleep -Milliseconds 500
    }
    if (-not $d) { throw "сообщение не появилось" }
    $text = @($d.FindAll($Scope::Children, $True_) | Where-Object { $_.Current.ClassName -eq "Static" } | ForEach-Object { $_.Current.Name }) -join " "
    Write-Host "MESSAGE $text"
    [void][Win]::PostMessage([IntPtr]$d.Current.NativeWindowHandle, 0x0111, [IntPtr]$Button, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 700
}

function Step([string]$Name, [scriptblock]$Body) {
    try {
        & $Body
        Write-Host "OK $Name"
    }
    catch {
        $script:fails++
        Write-Host "FAIL $Name : $($_.Exception.Message)"
        if (Get-Dialog) { Close-Message }
    }
}

function Finish {
    Stop-App
    Write-Host "Снимков: $script:shots, упало шагов: $script:fails"
    exit [int]($script:fails -gt 0)
}
