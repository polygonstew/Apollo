# Calibrate picture size: drag the sliders until the whole red frame is visible on your screen.
# Launched as an Apollo app, so closing this window ends the stream session.
param([string]$ConfigFile = "$env:ProgramFiles\Apollo\config\sunshine.conf")

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace Native -Name Dpi -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();'
[Native.Dpi]::SetProcessDPIAware() | Out-Null

# Controller input. The app entry asks Apollo for an Xbox 360 pad so that XInput sees it.
Add-Type -Namespace Native -Name Pad -MemberDefinition @"
[StructLayout(LayoutKind.Sequential)]
public struct State { public uint Packet; public ushort Buttons; public byte LeftTrigger, RightTrigger; public short LX, LY, RX, RY; }
[DllImport("xinput1_4.dll")] public static extern uint XInputGetState(uint index, out State state);
"@

function Read-Pad {
    $buttons = 0
    foreach ($index in 0..3) {
        $state = New-Object Native.Pad+State
        if ([Native.Pad]::XInputGetState($index, [ref]$state) -eq 0) { $buttons = $buttons -bor $state.Buttons }
    }
    $buttons
}

$preview = Join-Path $env:ProgramData 'ApolloPictureSize.txt'

function Read-Setting($name) {
    $match = Select-String -Path $ConfigFile -Pattern "^\s*$name\s*=\s*(\d+)" -ErrorAction SilentlyContinue | Select-Object -Last 1
    if ($match) { [Math]::Min(100, [Math]::Max(50, [int]$match.Matches[0].Groups[1].Value)) } else { 100 }
}

$script:saving = 0

$form = New-Object Windows.Forms.Form
$form.FormBorderStyle = 'None'
$form.WindowState = 'Maximized'
$form.TopMost = $true
$form.KeyPreview = $true
$form.BackColor = [Drawing.Color]::FromArgb(32, 32, 32)
$form.ForeColor = [Drawing.Color]::White
$form.Font = New-Object Drawing.Font('Segoe UI', 14)

# Frame and corner blocks right at the edges of the picture
$form.Add_Paint({
    param($s, $e)
    $w = $s.ClientSize.Width; $h = $s.ClientSize.Height
    $pen = New-Object Drawing.Pen([Drawing.Color]::Red, 6)
    $e.Graphics.DrawRectangle($pen, 3, 3, $w - 6, $h - 6)
    foreach ($x in 0, ($w - 40)) {
        foreach ($y in 0, ($h - 40)) { $e.Graphics.FillRectangle([Drawing.Brushes]::Red, $x, $y, 40, 40) }
    }
    $pen.Dispose()
})

$panel = New-Object Windows.Forms.TableLayoutPanel
$panel.AutoSize = $true
$panel.ColumnCount = 1
$form.Controls.Add($panel)

function Add-Label($text) {
    $label = New-Object Windows.Forms.Label
    $label.AutoSize = $true
    $label.Text = $text
    $panel.Controls.Add($label)
    $label
}

function Add-Slider($value) {
    $slider = New-Object Windows.Forms.TrackBar
    $slider.Minimum = 50
    $slider.Maximum = 100
    $slider.Value = $value
    $slider.Width = 600
    $slider.TickFrequency = 5
    $slider.TabStop = $false
    $panel.Controls.Add($slider)
    $slider
}

Add-Label 'Shrink the picture until the whole red frame is visible.' | Out-Null
Add-Label 'Drag the sliders, or use the arrow keys. Enter saves, Esc cancels.' | Out-Null
Add-Label 'Controller: D-pad adjusts, A / Cross saves, B / Circle cancels.' | Out-Null
$widthLabel = Add-Label ''
$widthSlider = Add-Slider (Read-Setting 'picture_width_percent')
$heightLabel = Add-Label ''
$heightSlider = Add-Slider (Read-Setting 'picture_height_percent')

$buttons = New-Object Windows.Forms.FlowLayoutPanel
$buttons.AutoSize = $true
$panel.Controls.Add($buttons)
$save = New-Object Windows.Forms.Button
$save.Text = 'Save'
$cancel = New-Object Windows.Forms.Button
$cancel.Text = 'Cancel'
foreach ($button in $save, $cancel) {
    $button.Size = New-Object Drawing.Size(180, 60)
    $button.TabStop = $false
    $buttons.Controls.Add($button)
}
$status = Add-Label ' '

function Write-Preview {
    $command = if ($script:saving) { 'save' } else { '' }
    try { Set-Content -Path $preview -Value "$($widthSlider.Value) $($heightSlider.Value) $command" -ErrorAction Stop }
    catch { } # Apollo may be reading it; the timer writes again shortly
    $widthLabel.Text = "Width: $($widthSlider.Value)%"
    $heightLabel.Text = "Height: $($heightSlider.Value)%"
}

function Start-Save {
    if (-not $script:saving) { $script:saving = 1; Write-Preview }
}

$widthSlider.Add_ValueChanged({ Write-Preview })
$heightSlider.Add_ValueChanged({ Write-Preview })
$save.Add_Click({ Start-Save })
$cancel.Add_Click({ $form.Close() })

$form.Add_KeyDown({
    param($s, $e)
    switch ($e.KeyCode) {
        'Left'   { $widthSlider.Value = [Math]::Max(50, $widthSlider.Value - 1) }
        'Right'  { $widthSlider.Value = [Math]::Min(100, $widthSlider.Value + 1) }
        'Down'   { $heightSlider.Value = [Math]::Max(50, $heightSlider.Value - 1) }
        'Up'     { $heightSlider.Value = [Math]::Min(100, $heightSlider.Value + 1) }
        'Return' { Start-Save }
        'Escape' { $form.Close() }
        default  { return }
    }
    $e.Handled = $true
    $e.SuppressKeyPress = $true
})

# Keeps the preview fresh. The changing status text also makes sure new frames get streamed.
$timer = New-Object Windows.Forms.Timer
$timer.Interval = 250
$timer.Add_Tick({
    if (-not $script:saving) {
        $status.Text = if ($status.Text -eq ' ') { '  ' } else { ' ' }
        Write-Preview
        return
    }
    # Apollo deletes the file once it has saved the values
    if (-not (Test-Path $preview)) { $form.Close(); return }
    $script:saving++
    $status.Text = 'Saving' + ('.' * ($script:saving % 4))
    if ($script:saving -gt 20) {
        $script:saving = 0
        $status.Text = 'Apollo did not save the values. Is this the modified build, and are you streaming?'
    } else {
        Write-Preview
    }
})

$script:padButtons = Read-Pad
$padTimer = New-Object Windows.Forms.Timer
$padTimer.Interval = 80
$padTimer.Add_Tick({
    $buttons = Read-Pad
    $pressed = $buttons -band (-bnot $script:padButtons)
    $script:padButtons = $buttons
    if ($buttons -band 0x0004) { $widthSlider.Value = [Math]::Max(50, $widthSlider.Value - 1) }   # D-pad left
    if ($buttons -band 0x0008) { $widthSlider.Value = [Math]::Min(100, $widthSlider.Value + 1) }  # D-pad right
    if ($buttons -band 0x0002) { $heightSlider.Value = [Math]::Max(50, $heightSlider.Value - 1) } # D-pad down
    if ($buttons -band 0x0001) { $heightSlider.Value = [Math]::Min(100, $heightSlider.Value + 1) } # D-pad up
    if ($pressed -band 0x1000) { Start-Save }
    if ($pressed -band 0x2000) { $form.Close() }
})

$form.Add_Shown({
    $panel.Location = New-Object Drawing.Point(
        [int](($form.ClientSize.Width - $panel.Width) / 2),
        [int](($form.ClientSize.Height - $panel.Height) / 2))
    $form.Activate()
    Write-Preview
    $timer.Start()
    $padTimer.Start()
})

try { [Windows.Forms.Application]::Run($form) }
finally { Remove-Item $preview -ErrorAction SilentlyContinue }
