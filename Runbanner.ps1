param(
    [string]$ScriptSource = $PSCommandPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName Microsoft.VisualBasic

$MaxChars  = 16
$StackSize = 64

$BlockGlyph = ([string][char]0x2588) * 2
$SpaceGlyph = [string][char]0x30FB

# フォントプリセット定義（大きい → 普通 → 小さい の順）
$FontProfiles = @{
    '1' = @{ Label = 'app932 (10x22)'; File = 'app932.fon'; Width = 10; Height = 22; Stride = 11 }
    '2' = @{ Label = 'vga932 (8x18)';  File = 'vga932.fon'; Width = 8;  Height = 18; Stride = 9  }
    '3' = @{ Label = 'app932 (6x13)';  File = 'app932.fon'; Width = 6;  Height = 13; Stride = 7  }
}

# 8x18 欠損/ダミーグリフ用のフォールバック（上→下）
$FallbackGlyphs8x18 = @{
    0xA7 = @(0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x7E,0x02,0x0C,0x18,0x20,0x40,0x00,0x00,0x00,0x00,0x00) # ｧ
    0xA8 = @(0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x04,0x08,0x10,0x20,0x20,0x20,0x00,0x00,0x00,0x00,0x00) # ｨ
    0xA9 = @(0x00,0x00,0x00,0x00,0x00,0x00,0x08,0x7E,0x42,0x04,0x08,0x10,0x00,0x00,0x00,0x00,0x00,0x00) # ｩ
    0xAA = @(0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x7E,0x18,0x18,0x18,0x7E,0x00,0x00,0x00,0x00,0x00,0x00) # ｪ
    0xAB = @(0x00,0x00,0x00,0x00,0x00,0x00,0x08,0x7E,0x08,0x28,0x48,0x0E,0x00,0x00,0x00,0x00,0x00,0x00) # ｫ
    0xAC = @(0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x7C,0x10,0x1C,0x24,0x42,0x00,0x00,0x00,0x00,0x00,0x00) # ｬ
    0xAD = @(0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x7E,0x42,0x42,0x7E,0x02,0x00,0x00,0x00,0x00,0x00,0x00) # ｭ
    0xAE = @(0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x7E,0x4A,0x4A,0x7E,0x00,0x00,0x00,0x00,0x00,0x00,0x00) # ｮ
    0xAF = @(0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x76,0x49,0x08,0x10,0x20,0x00,0x00,0x00,0x00,0x00,0x00) # ｯ
}

function Resolve-FonPath([string]$sourcePath, [string]$fileName) {
    $baseDir = if (-not [string]::IsNullOrWhiteSpace($sourcePath)) {
        Split-Path -Parent $sourcePath
    } elseif (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
        $PSScriptRoot
    } else {
        (Get-Location).Path
    }

    $paths = @(
        (Join-Path $baseDir $fileName),
        (Join-Path $env:windir "Fonts\$fileName")
    )
    foreach ($p in $paths) {
        if (-not [string]::IsNullOrWhiteSpace($p) -and (Test-Path -LiteralPath $p)) {
            return $p
        }
    }
    return $null
}

function Get-FntInfo([byte[]]$bytes, [int]$targetWidth, [int]$targetHeight) {
    $limit = $bytes.Length - 130
    for ($i = 0; $i -lt $limit; $i++) {
        $ver       = [BitConverter]::ToUInt16($bytes, $i)
        $height    = [int]$bytes[$i + 88]
        $pixW      = [int][BitConverter]::ToUInt16($bytes, $i + 86)
        $firstChar = [int]$bytes[$i + 95]
        $lastChar  = [int]$bytes[$i + 96]

        if ($ver -eq 0x200 -and $height -eq $targetHeight -and $pixW -eq $targetWidth) {
            if (-not ($targetWidth -eq 8 -and $targetHeight -eq 18)) {
                $e0Width = [int][BitConverter]::ToUInt16($bytes, $i + 118)
                if ($e0Width -ne $targetWidth) {
                    continue
                }
            }

            $size   = [int][BitConverter]::ToUInt32($bytes, $i + 2)
            $fntEnd = if ($size -gt 0) { [Math]::Min($bytes.Length, $i + $size) } else { $bytes.Length }
            return @{
                Offset    = $i
                Size      = $size
                End       = $fntEnd
                Width     = $targetWidth
                Height    = $targetHeight
                FirstChar = $firstChar
                LastChar  = $lastChar
            }
        }
    }
    return $null
}

function Normalize-BannerText([string]$raw, [System.Text.Encoding]$enc) {
    $kata   = [Microsoft.VisualBasic.Strings]::StrConv($raw, [Microsoft.VisualBasic.VbStrConv]::Katakana, 1041)
    $narrow = [Microsoft.VisualBasic.Strings]::StrConv($kata, [Microsoft.VisualBasic.VbStrConv]::Narrow, 1041)

    $chars = New-Object System.Collections.Generic.List[char]
    foreach ($ch in $narrow.ToCharArray()) {
        $b = $enc.GetBytes([string]$ch)
        if ($b.Length -eq 1 -and (($b[0] -ge 0x20 -and $b[0] -le 0x7E) -or ($b[0] -ge 0xA1 -and $b[0] -le 0xDF))) {
            $chars.Add($ch)
            if ($chars.Count -ge $MaxChars) { break }
        }
    }
    return (-join $chars)
}

function Get-GlyphRowBits([byte[]]$bytes, [hashtable]$fnt, [byte]$code, [int]$y) {
    $key      = [int]$code
    $width    = $fnt.Width
    $height   = $fnt.Height
    $byteCols = [Math]::Ceiling($width / 8.0)

    if ($width -eq 8 -and $height -eq 18) {
        # vga932.fon (8x18) 用の確定ロジック
        $entry = $fnt.Offset + 118 + (($key + 58) * 4)
        if ($entry + 3 -lt $fnt.End) {
            $raw = [BitConverter]::ToUInt16($bytes, $entry + 2)
            if ($raw -ge 9) {
                $start = $fnt.Offset + $raw - 9
                if ($start -ge 0 -and ($start + $height) -le $fnt.End) {
                    $pos = $start + $y
                    if ($pos -ge 0 -and $pos -lt $fnt.End) {
                        return [uint32]$bytes[$pos]
                    }
                }
            }
        }
        if ($FallbackGlyphs8x18.ContainsKey($key)) {
            $fb = $FallbackGlyphs8x18[$key]
            if ($y -ge 0 -and $y -lt $fb.Count) {
                return [uint32]$fb[$y]
            }
        }
        return [uint32]0
    }

    # app932.fon (10x22 / 6x13) 用確定ロジック
    $idx   = ($key - $fnt.FirstChar)
    $entry = $fnt.Offset + 118 + ($idx * 4)
    if ($entry + 3 -lt $fnt.End) {
        $raw   = [int][BitConverter]::ToUInt16($bytes, $entry + 2)
        $start = $fnt.Offset + $raw
        if ($raw -ge 1146 -and ($start + $height * $byteCols) -le $fnt.End) {
            if ($byteCols -eq 1) {
                $pos = $start + $y
                if ($pos -ge 0 -and $pos -lt $fnt.End) {
                    if ($width -eq 6) {
                        return ([uint32]$bytes[$pos]) -shr 2
                    }
                    return [uint32]$bytes[$pos]
                }
            } else {
                $pos0 = $start + $y
                $pos1 = $start + $height + $y
                if ($pos1 -ge 0 -and $pos1 -lt $fnt.End) {
                    $shift = $width - 8
                    $leftBits  = ([uint32]$bytes[$pos0]) -shl $shift
                    $rightBits = ([uint32]$bytes[$pos1]) -shr (8 - $shift)
                    return ($leftBits -bor $rightBits)
                }
            }
        }
    }

    return [uint32]0
}

function Render-Banner([string]$text, [byte[]]$bytes, [hashtable]$fnt, [hashtable]$profile, [System.Text.Encoding]$enc) {
    $width      = $profile.Width
    $height     = $profile.Height
    $stride     = $profile.Stride
    $codes      = $enc.GetBytes($text)
    $totalCols  = $codes.Count * $stride - 1
    $blockCount = 0

    Write-Host "Output [$($profile.Label)] ($($text.Length) chars / ${totalCols}x${height} blocks): [$text]" -ForegroundColor Cyan

    for ($y = 0; $y -lt $height; $y++) {
        $rowIdx = $height - $y
        $rowColor = if ($rowIdx % 16 -eq 0) { 'Yellow' } elseif ($rowIdx % 8 -eq 0) { 'Cyan' } else { 'DarkGray' }
        Write-Host ("{0:00}│" -f $rowIdx) -NoNewline -ForegroundColor $rowColor

        for ($c = 0; $c -lt $codes.Count; $c++) {
            $rowBits = Get-GlyphRowBits -bytes $bytes -fnt $fnt -code $codes[$c] -y $y
            for ($x = $width - 1; $x -ge 0; $x--) {
                if (($rowBits -band (1 -shl $x)) -ne 0) {
                    Write-Host $BlockGlyph -NoNewline
                    $blockCount++
                } else {
                    Write-Host $SpaceGlyph -NoNewline -ForegroundColor DarkGray
                }
            }
            if ($c -lt $codes.Count - 1) {
                Write-Host $SpaceGlyph -NoNewline -ForegroundColor DarkGray
            }
        }
        Write-Host ''
    }

    Write-Host ('──┼' + ('──' * $totalCols)) -ForegroundColor DarkGray
    Write-Host '  │' -NoNewline -ForegroundColor DarkGray
    for ($col = 1; $col -le $totalCols; $col++) {
        $colColor = if ($col % $stride -eq 0) { 'White' } elseif ($col % 16 -eq 0) { 'Yellow' } elseif ($col % 8 -eq 0) { 'Cyan' } else { 'DarkGray' }
        Write-Host ('{0:00}' -f ($col % 100)) -NoNewline -ForegroundColor $colColor
    }
    Write-Host ''

    $stacks    = [math]::Floor($blockCount / $StackSize)
    $rem       = $blockCount % $StackSize
    $stackInfo = if ($stacks -gt 0) { " ($stacks stacks + $rem)" } else { '' }
    Write-Host "Required blocks: $blockCount$stackInfo" -ForegroundColor Green
}

$enc = [Text.Encoding]::GetEncoding(932)
$currentProfile = $null
$currentBytes   = $null
$currentFnt     = $null

function Select-Font {
    while ($true) {
        Write-Host ''
        Write-Host 'Select Font:' -ForegroundColor Yellow
        Write-Host '  [1] app932.fon (10x22) - Large'
        Write-Host '  [2] vga932.fon (8x18)  - Medium'
        Write-Host '  [3] app932.fon (6x13)  - Small'
        $choice = Read-Host 'Enter number (1-3, default=2)'
        if ([string]::IsNullOrWhiteSpace($choice)) { $choice = '2' }

        if ($FontProfiles.ContainsKey($choice)) {
            $prof = $FontProfiles[$choice]
            $path = Resolve-FonPath -sourcePath $ScriptSource -fileName $prof.File
            if (-not $path) {
                Write-Host "File not found: $($prof.File)" -ForegroundColor Red
                continue
            }
            $b = [IO.File]::ReadAllBytes($path)
            $f = Get-FntInfo -bytes $b -targetWidth $prof.Width -targetHeight $prof.Height
            if (-not $f) {
                Write-Host "Font resource ($($prof.Width)x$($prof.Height)) not found in $($prof.File)." -ForegroundColor Red
                continue
            }
            $script:currentProfile = $prof
            $script:currentBytes   = $b
            $script:currentFnt     = $f
            Write-Host "Loaded: $($prof.Label) from $path" -ForegroundColor Green
            return
        }
        Write-Host 'Invalid selection.' -ForegroundColor Red
    }
}

Write-Host '=== Bitmap Banner Generator ===' -ForegroundColor Green
Select-Font

while ($true) {
    Write-Host ''
    $raw = Read-Host "[$($currentProfile.Label)] Input text (max $MaxChars chars / ':font' to switch / ':exit' to quit)"
    if ($raw -in @(':exit', ':q')) {
        Write-Host 'Bye!' -ForegroundColor Cyan
        [void](Read-Host 'Enter to Exit')
        break
    }
    if ($raw -eq ':font') {
        Select-Font
        continue
    }
    if ([string]::IsNullOrEmpty($raw)) { continue }

    $valid = Normalize-BannerText -raw $raw -enc $enc
    if ([string]::IsNullOrEmpty($valid)) {
        Write-Host 'No valid characters found.' -ForegroundColor Yellow
        continue
    }
    Render-Banner -text $valid -bytes $currentBytes -fnt $currentFnt -profile $currentProfile -enc $enc
}
