@echo off
chcp 65001 > nul
set "SELF=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-Content -LiteralPath $env:SELF -Encoding UTF8 | Select-Object -Skip 6 | Out-String | Invoke-Expression"
exit /b

Add-Type -AssemblyName Microsoft.VisualBasic

$blk = ([string][char]0x2588) * 2
$spc = [string][char]0x30FB

# スクリプトと同じフォルダに vga932.fon があれば優先し、なければ Windows標準フォルダを参照
$scriptDir = Split-Path -Parent $env:SELF
$localFon  = Join-Path $scriptDir "vga932.fon"
$sysFon    = Join-Path $env:windir "Fonts\vga932.fon"
$fonPath   = if (Test-Path $localFon) { $localFon } else { $sysFon }

if (-not (Test-Path $fonPath)) {
    Write-Host "File not found: $fonPath" -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit
}

$b = [IO.File]::ReadAllBytes($fonPath)
$enc = [Text.Encoding]::GetEncoding(932)

$fntOffset = -1
for ($i = 0; $i -lt $b.Length - 118; $i++) {
    if (([BitConverter]::ToUInt16($b, $i) -eq 0x200) -and ($b[$i + 88] -eq 18)) {
        $fntOffset = $i
        break
    }
}

if ($fntOffset -lt 0) {
    Write-Host "Valid FNT header not found." -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit
}

$h = $b[$fntOffset + 88]
$firstChar = $b[$fntOffset + 95]
Write-Host "=== Bitmap Banner Generator (Type ':exit' or ':q' to quit) ===" -ForegroundColor Green

while ($true) {
    Write-Host ""
    $raw = Read-Host "Input text (max 16 chars / ':exit' to quit)"

    if ($raw -eq ":exit" -or $raw -eq ":q") {
        Write-Host "Bye!" -ForegroundColor Cyan
        Read-Host "Enter to Exit"
        break
    }

    if ([string]::IsNullOrEmpty($raw)) {
        continue
    }

    $kata = [Microsoft.VisualBasic.Strings]::StrConv($raw, [Microsoft.VisualBasic.VbStrConv]::Katakana, 1041)
    $half = [Microsoft.VisualBasic.Strings]::StrConv($kata, [Microsoft.VisualBasic.VbStrConv]::Narrow, 1041)

    $valid = -join ($half.ToCharArray() | Where-Object {
        $bytes = $enc.GetBytes([string]$_)
        $bytes.Length -eq 1 -and (($bytes[0] -ge 0x20 -and $bytes[0] -le 0x7E) -or ($bytes[0] -ge 0xA1 -and $bytes[0] -le 0xDF))
    } | Select-Object -First 16)

    if (-not $valid) {
        Write-Host "No valid characters found." -ForegroundColor Yellow
        continue
    }

    $chs = $enc.GetBytes($valid)
    $totalCols = $chs.Count * 9 - 1
    $blockCount = 0
    Write-Host "Output ($($valid.Length) chars / ${totalCols}x${h} blocks): [$valid]" -ForegroundColor Cyan

    # 各段（上から 18 -> 01）を描画
    for ($y = 0; $y -lt $h; $y++) {
        $rowIdx = $h - $y
        $rowNum = $rowIdx.ToString("00")
        $rowColor = if ($rowIdx % 16 -eq 0) { "Yellow" } elseif ($rowIdx % 8 -eq 0) { "Cyan" } else { "DarkGray" }
        Write-Host "$rowNum|" -NoNewline -ForegroundColor $rowColor

        for ($c = 0; $c -lt $chs.Count; $c++) {
            $ch = $chs[$c]
            $charIdx = $ch - $firstChar
            $off = [BitConverter]::ToUInt16($b, $fntOffset + 118 + ($charIdx * 4) + 2)
            $row = $b[$fntOffset + $off + $y]

            for ($x = 7; $x -ge 0; $x--) {
                if (($row -band (1 -shl $x)) -ne 0) {
                    Write-Host $blk -NoNewline
                    $blockCount++
                } else {
                    Write-Host $spc -NoNewline -ForegroundColor DarkGray
                }
            }
            if ($c -lt $chs.Count - 1) {
                Write-Host $spc -NoNewline -ForegroundColor DarkGray
            }
        }
        Write-Host ""
    }

    # 下端の区切り線と列番号（01 〜 totalCols）
    Write-Host ("--+" + ("--" * $totalCols)) -ForegroundColor DarkGray
    Write-Host "  |" -NoNewline -ForegroundColor DarkGray
    for ($col = 1; $col -le $totalCols; $col++) {
        $colStr = ($col % 100).ToString("00")
        $colColor = if ($col % 9 -eq 0) {
            "White"
        } elseif ($col % 16 -eq 0) {
            "Yellow"
        } elseif ($col % 8 -eq 0) {
            "Cyan"
        } else {
            "DarkGray"
        }
        Write-Host $colStr -NoNewline -ForegroundColor $colColor
    }
    Write-Host ""

    # 必要ブロック数の表示（スタック換算付き）
    $stacks = [math]::Floor($blockCount / 64)
    $rem    = $blockCount % 64
    $stackInfo = if ($stacks -gt 0) { " (${stacks} stacks + ${rem})" } else { "" }
    Write-Host "Required blocks: $blockCount$stackInfo" -ForegroundColor Green
}
