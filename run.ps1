<#
.SYNOPSIS
    《署名》序章 Demo 启动与自检脚本。

.DESCRIPTION
    自动查找 Godot（优先项目内 .tools/godot），按需先导入工程，再启动游戏或执行自检。
    可用 -Mode 选择：play（默认）/ editor / test / data / shots。

.EXAMPLE
    .\run.ps1
    启动游戏。

.EXAMPLE
    .\run.ps1 -Mode test
    校验剧情数据并运行 Godot 集成测试。

.EXAMPLE
    .\run.ps1 -Mode shots
    重新生成 art/screenshots/ 下的关键界面截图。
#>
param(
    [ValidateSet('play', 'editor', 'test', 'data', 'shots')]
    [string]$Mode = 'play',

    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$ExtraArgs
)

$ErrorActionPreference = 'Stop'
try {
    [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new()
    $OutputEncoding = [System.Text.UTF8Encoding]::new()
}
catch {
    # Console encoding is best-effort; the launcher still runs without it.
}
$Root = $PSScriptRoot
if (-not $Root) { $Root = Split-Path -Parent $MyInvocation.MyCommand.Path }
Set-Location -LiteralPath $Root
if ($null -eq $ExtraArgs) { $ExtraArgs = @() }

function Write-Step([string]$Message) {
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Write-Ok([string]$Message) {
    Write-Host "    $Message" -ForegroundColor Green
}

function Write-Warn([string]$Message) {
    Write-Host "    $Message" -ForegroundColor Yellow
}

function Find-Godot([bool]$PreferConsole) {
    $candidates = @()
    if ($env:GODOT_BIN) { $candidates += $env:GODOT_BIN }

    $console = Join-Path $Root '.tools\godot\Godot_v4.8-stable_win64_console.exe'
    $windowed = Join-Path $Root '.tools\godot\Godot_v4.8-stable_win64.exe'
    if ($PreferConsole) {
        $candidates += $console
        $candidates += $windowed
    }
    else {
        $candidates += $windowed
        $candidates += $console
    }

    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }

    $command = Get-Command godot -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    return $null
}

function Find-Python {
    $command = Get-Command python -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    $command = Get-Command py -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    return $null
}

function Invoke-Checked([string]$Label, [scriptblock]$Action) {
    Write-Step $Label
    & $Action
    if ($LASTEXITCODE -ne 0) {
        Write-Host "失败：$Label（退出码 $LASTEXITCODE）" -ForegroundColor Red
        exit $LASTEXITCODE
    }
}

if (-not (Test-Path -LiteralPath (Join-Path $Root 'project.godot'))) {
    Write-Host "找不到 project.godot，请把脚本放在项目根目录。" -ForegroundColor Red
    exit 1
}

$needsConsole = $Mode -in @('test', 'data', 'shots')
$godot = Find-Godot $needsConsole

if ($Mode -ne 'data' -and -not $godot) {
    Write-Host "找不到 Godot。" -ForegroundColor Red
    Write-Host "请把 Godot 4.8 放到 .tools\godot\，或安装到 PATH，或设置 GODOT_BIN 环境变量。" -ForegroundColor Yellow
    exit 1
}

$projectImported = Test-Path -LiteralPath (Join-Path $Root '.godot')
if ($Mode -in @('play', 'editor', 'test', 'shots') -and -not $projectImported) {
    Invoke-Checked '首次运行，正在导入 Godot 工程' {
        & $godot --headless --editor --path $Root --quit
    }
}

switch ($Mode) {
    'play' {
        Write-Step '启动《署名》序章'
        Write-Host "    Godot: $godot" -ForegroundColor DarkGray
        & $godot --path $Root @ExtraArgs
        exit $LASTEXITCODE
    }
    'editor' {
        Write-Step '打开 Godot 编辑器'
        & $godot --editor --path $Root @ExtraArgs
        exit $LASTEXITCODE
    }
    'data' {
        $python = Find-Python
        if (-not $python) {
            Write-Host "找不到 Python，无法校验剧情数据。" -ForegroundColor Red
            exit 1
        }
        Invoke-Checked '校验剧情数据' {
            & $python 'tools/validate_chapter.py'
        }
        Write-Ok '剧情数据校验通过'
        exit 0
    }
    'test' {
        $python = Find-Python
        if ($python) {
            Invoke-Checked '校验剧情数据' {
                & $python 'tools/validate_chapter.py'
            }
        }
        else {
            Write-Warn '未找到 Python，跳过剧情数据校验'
        }
        Invoke-Checked '运行 Godot 集成测试' {
            & $godot --headless --path $Root --script res://tests/test_runner.gd
        }
        Write-Ok '全部检查通过'
        exit 0
    }
    'shots' {
        Write-Step '生成关键界面截图'
        & $godot --path $Root --script res://tests/capture_screens.gd --resolution 1280x720 --position 40,40 @ExtraArgs
        if ($LASTEXITCODE -ne 0) {
            Write-Host "截图失败（退出码 $LASTEXITCODE）" -ForegroundColor Red
            exit $LASTEXITCODE
        }
        Write-Ok "截图已保存到 art\screenshots\"
        exit 0
    }
}
