# 将纯文本氚云公式写入 Windows 系统剪贴板，供 Chromium 版表单设计器公式弹窗直接 Ctrl+V。
# 仅适用于 Windows + Chrome/Edge；需在 STA 线程运行（pwsh -STA -File ...）。
# 使用前必须先在目标设计器的公式弹窗里复制一次现有公式或文本，以提供 Chromium 来源格式。
[CmdletBinding(DefaultParameterSetName = 'Text')]
param(
    [Parameter(ParameterSetName = 'Text', Mandatory = $true, Position = 0)]
    [string]$Formula,

    [Parameter(ParameterSetName = 'File', Mandatory = $true)]
    [string]$FormulaFile,

    [Parameter(ParameterSetName = 'Info', Mandatory = $true)]
    [switch]$Info,

    [string]$EditorMark = 'field-wEsbLBvP'
)

Add-Type -AssemblyName System.Windows.Forms

function Get-ClipFormatBytes {
    param(
        [Parameter(Mandatory = $true)] $DataObject,
        [Parameter(Mandatory = $true)] [string] $FormatName
    )
    $data = $DataObject.GetData($FormatName, $false)
    if ($null -eq $data) { return $null }
    if ($data -is [System.IO.MemoryStream]) { return $data.ToArray() }
    if ($data -is [byte[]]) { return $data }
    return $null
}

function Get-ClipState {
    $do = [System.Windows.Forms.Clipboard]::GetDataObject()
    if ($null -eq $do) {
        return @{ Formats = @(); CustomBytes = $null; RfhBytes = $null; UrlBytes = $null }
    }
    return @{
        Formats     = @($do.GetFormats($false))
        CustomBytes = Get-ClipFormatBytes -DataObject $do -FormatName 'Chromium Web Custom MIME Data Format'
        RfhBytes    = Get-ClipFormatBytes -DataObject $do -FormatName 'Chromium internal source RFH token'
        UrlBytes    = Get-ClipFormatBytes -DataObject $do -FormatName 'Chromium internal source URL'
    }
}

if ([System.Threading.Thread]::CurrentThread.GetApartmentState() -ne [System.Threading.ApartmentState]::STA) {
    throw '当前线程不是 STA，无法访问 Windows 剪贴板。请使用：pwsh -STA -File set-fx-formula-clipboard.ps1 ...'
}

$state = Get-ClipState

if ($Info) {
    '当前剪贴板格式: ' + ($state.Formats -join ', ')
    if ($null -ne $state.CustomBytes) {
        $text = [System.Text.Encoding]::Unicode.GetString($state.CustomBytes)
        $start = $text.IndexOf('{')
        $end = $text.LastIndexOf('}')
        if ($start -ge 0 -and $end -gt $start) {
            '公式数据: ' + $text.Substring($start, $end - $start + 1)
        }
    } else {
        '当前剪贴板没有 Chromium Web Custom MIME Data Format（公式格式）。'
    }
    if ($null -eq $state.RfhBytes) { '缺少 Chromium internal source RFH token。' }
    if ($null -eq $state.UrlBytes) { '缺少 Chromium internal source URL。' }
    return
}

if ($FormulaFile) {
    $Formula = (Get-Content -LiteralPath $FormulaFile -Raw -Encoding UTF8).Trim()
}
if ([string]::IsNullOrWhiteSpace($Formula)) {
    throw '公式不能为空。'
}
if ($null -eq $state.RfhBytes -or $null -eq $state.UrlBytes) {
    throw '剪贴板缺少设计器来源格式。请先在目标设计器的公式弹窗里复制一次现有公式或文本，再重试。'
}

# 只替换 {主表字段编码} / {子表schemaCode.字段编码}；字符串常量中的花括号不动。
$evaluator = [System.Text.RegularExpressions.MatchEvaluator]{
    param($match)
    return '<' + $EditorMark + '>' + $match.Groups[1].Value + '</' + $EditorMark + '>'
}
$copyText = [regex]::Replace($Formula, '\{([A-Za-z0-9_.]+)\}', $evaluator)

$escaped = $copyText.Replace('\', '\\').Replace('"', '\"').Replace("`r", '\r').Replace("`n", '\n').Replace("`t", '\t')
$json = '{"copyText":"' + $escaped + '","editorMark":"' + $EditorMark + '"}'

# Chromium Web Custom MIME Data Format 的 Pickle：
# uint32 payload 长度 + uint32 条目数(1) + [uint32 MIME 字符数 + UTF-16LE MIME+\0 + uint32 JSON 字符数 + UTF-16LE JSON]
$mime = 'text/fx-formula'
$mimeBytes = [System.Text.Encoding]::Unicode.GetBytes($mime + [char]0)
$jsonBytes = [System.Text.Encoding]::Unicode.GetBytes($json)
$payloadSize = 4 + 4 + $mimeBytes.Length + 4 + $jsonBytes.Length

$ms = New-Object System.IO.MemoryStream
$bw = New-Object System.IO.BinaryWriter($ms)
$bw.Write([uint32]$payloadSize)
$bw.Write([uint32]1)
$bw.Write([uint32]$mime.Length)
$bw.Write($mimeBytes)
$bw.Write([uint32]$json.Length)
$bw.Write($jsonBytes)
$bw.Flush()
$payload = $ms.ToArray()

if (-not ('H3AssistantClipboard' -as [type])) {
    Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class H3AssistantClipboard {
    [DllImport("user32.dll", SetLastError=true)] public static extern bool OpenClipboard(IntPtr hWndNewOwner);
    [DllImport("user32.dll", SetLastError=true)] public static extern bool EmptyClipboard();
    [DllImport("user32.dll", SetLastError=true)] public static extern IntPtr SetClipboardData(uint uFormat, IntPtr hMem);
    [DllImport("user32.dll", SetLastError=true)] public static extern bool CloseClipboard();
    [DllImport("kernel32.dll", SetLastError=true)] public static extern IntPtr GlobalAlloc(uint uFlags, UIntPtr dwBytes);
    [DllImport("kernel32.dll", SetLastError=true)] public static extern IntPtr GlobalLock(IntPtr hMem);
    [DllImport("kernel32.dll", SetLastError=true)] public static extern bool GlobalUnlock(IntPtr hMem);
    [DllImport("user32.dll", CharSet=CharSet.Unicode, SetLastError=true)] public static extern uint RegisterClipboardFormat(string lpszFormat);
    public static bool SetBytes(string formatName, byte[] data) {
        uint fmt = RegisterClipboardFormat(formatName);
        IntPtr h = GlobalAlloc(0x0002, (UIntPtr)data.Length);
        if (h == IntPtr.Zero) return false;
        IntPtr p = GlobalLock(h);
        if (p == IntPtr.Zero) return false;
        Marshal.Copy(data, 0, p, data.Length);
        GlobalUnlock(h);
        return SetClipboardData(fmt, h) != IntPtr.Zero;
    }
}
"@
}

$opened = $false
for ($i = 0; $i -lt 30; $i++) {
    if ([H3AssistantClipboard]::OpenClipboard([IntPtr]::Zero)) { $opened = $true; break }
    Start-Sleep -Milliseconds 100
}
if (-not $opened) { throw '打开剪贴板失败，可能被其他程序占用。' }

try {
    [void][H3AssistantClipboard]::EmptyClipboard()
    if (-not [H3AssistantClipboard]::SetBytes('Chromium Web Custom MIME Data Format', $payload)) { throw '写入公式数据失败。' }
    if (-not [H3AssistantClipboard]::SetBytes('Chromium internal source RFH token', $state.RfhBytes)) { throw '写入 RFH token 失败。' }
    if (-not [H3AssistantClipboard]::SetBytes('Chromium internal source URL', $state.UrlBytes)) { throw '写入来源 URL 失败。' }
} finally {
    [void][H3AssistantClipboard]::CloseClipboard()
}

$verify = Get-ClipState
$vtext = $null
if ($null -ne $verify.CustomBytes) {
    $vtext = [System.Text.Encoding]::Unicode.GetString($verify.CustomBytes)
}
$jStart = if ($vtext) { $vtext.IndexOf('{') } else { -1 }
$jEnd = if ($vtext) { $vtext.LastIndexOf('}') } else { -1 }
if ($jStart -lt 0 -or $jEnd -le $jStart) {
    throw '写入后回读剪贴板失败。'
}

'已写入氚云公式格式（text/fx-formula），请到目标公式弹窗 Ctrl+V；粘贴前不要复制其他内容。'
'editorMark: ' + $EditorMark
'公式文本: ' + $Formula
