<#
.SYNOPSIS
    为当前 PowerShell 会话启用本项目开发工具，可选加载本机 Android 签名。

.DESCRIPTION
    项目要求 Node.js >=26.14.0 <27 与 pnpm 12.26.0（见 package.json 的 engines /
    packageManager）。本机已安装符合条件的运行时，但 PATH 解析可能被其他目录遮蔽，
    例如 DSH Desktop 的沙箱包装器（%APPDATA%\dsh-desktop\harness\.desktop-bin）。
    该目录会提供版本过旧的 node 与无法正常工作的 pnpm 包装器。

    本脚本把真实的 Node 与 pnpm 目录前置到 PATH，只影响当前会话，不写注册表、
    不需要管理员权限。用法（注意前面的点，表示 dot-source）：

        . .\scripts\activate.ps1

    之后 node / pnpm 即指向正确版本。也可用来单次执行命令：

        . .\scripts\activate.ps1 -Quiet; pnpm check:content

.PARAMETER Quiet
    不打印结果摘要，仅设置 PATH。

.PARAMETER Report
    只检查并报告解析到的版本，不修改 PATH。

.PARAMETER AndroidSigning
    从当前用户的仓库外私有目录加载 DPAPI 加密的正式签名，仅设置当前进程环境。

.EXAMPLE
    . .\scripts\activate.ps1
#>
[CmdletBinding()]
param(
    [switch]$Quiet,
    [switch]$Report,
    [switch]$AndroidSigning
)

$ErrorActionPreference = 'Stop'

# 项目 engines 约束：>=26.14.0 <27
$MinNode = [version]'26.14.0'
$MaxNode = [version]'27.0.0'

function Get-NodeVersion {
    param([string]$Exe)
    try {
        $raw = & $Exe '--version' 2>$null
        if ($LASTEXITCODE -ne 0 -or -not $raw) { return $null }
        return [version]($raw -replace '^v', '')
    } catch { return $null }
}

function Test-NodeDir {
    param([string]$Dir)
    if (-not $Dir) { return $null }
    $exe = Join-Path $Dir 'node.exe'
    if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { return $null }
    $v = Get-NodeVersion $exe
    if (-not $v) { return $null }
    if ($v -lt $MinNode -or $v -ge $MaxNode) { return $null }
    return [pscustomobject]@{ Dir = $Dir; Exe = $exe; Version = $v }
}

# --- 1. 找符合条件的 Node ---------------------------------------------------
$candidates = [System.Collections.Generic.List[string]]::new()

function Add-Candidate {
    param([string]$Dir)
    if ([string]::IsNullOrWhiteSpace($Dir)) { return }
    $d = $Dir.Trim().TrimEnd('\')
    if (-not $candidates.Contains($d)) { $candidates.Add($d) }
}

# 显式覆盖优先
Add-Candidate $env:WIKI_NODE_DIR

# 常规安装位置（含 %ProgramFiles% 被重定向的情况）
Add-Candidate (Join-Path $env:ProgramFiles 'nodejs')
if (${env:ProgramFiles(x86)}) { Add-Candidate (Join-Path ${env:ProgramFiles(x86)} 'nodejs') }
Add-Candidate (Join-Path $env:LOCALAPPDATA 'Programs\nodejs')

# PATH 上所有名为 node 的条目（把 .cmd/.ps1 包装器换成同目录的 node.exe）
foreach ($cmd in @(Get-Command node -All -ErrorAction SilentlyContinue)) {
    if ($cmd.Source) { Add-Candidate (Split-Path -Parent $cmd.Source) }
}

# nvm-windows / fnm / volta 等版本管理器
foreach ($root in @("$env:APPDATA\nvm", "$env:NVM_HOME", "$env:LOCALAPPDATA\fnm", "$env:VOLTA_HOME", "$env:LOCALAPPDATA\Volta")) {
    if ($root -and (Test-Path -LiteralPath $root)) {
        Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match '^v?\d+\.' } |
            Sort-Object Name -Descending |
            ForEach-Object { Add-Candidate $_.FullName }
    }
}

$node = $null
$rejected = [System.Collections.Generic.List[string]]::new()
foreach ($dir in $candidates) {
    $hit = Test-NodeDir $dir
    if ($hit) {
        # 取版本最高的一个
        if (-not $node -or $hit.Version -gt $node.Version) { $node = $hit }
    } elseif (Test-Path -LiteralPath (Join-Path $dir 'node.exe') -PathType Leaf) {
        $v = Get-NodeVersion (Join-Path $dir 'node.exe')
        if ($v) { $rejected.Add("$dir (v$v)") }
    }
}

if (-not $node) {
    $msg = "未找到符合 Node.js >=$MinNode <$MaxNode 的安装。"
    if ($rejected.Count) { $msg += "`n已发现但版本不符：`n  " + ($rejected -join "`n  ") }
    $msg += "`n请安装 Node.js 26：https://nodejs.org/dist/latest-v26.x/"
    if (-not $Quiet) { Write-Warning $msg }
    return
}

# --- 2. 找 pnpm -------------------------------------------------------------
# 兼容 pnpm 独立安装器的 bin 目录、npm 全局安装及 corepack shim。
$pnpmDirs = [System.Collections.Generic.List[string]]::new()
function Add-PnpmDir {
    param([string]$Dir)
    if ([string]::IsNullOrWhiteSpace($Dir)) { return }
    $d = $Dir.Trim().TrimEnd('\')
    if (-not (Test-Path -LiteralPath (Join-Path $d 'pnpm.cmd') -PathType Leaf)) { return }
    if (-not $pnpmDirs.Contains($d)) { $pnpmDirs.Add($d) }
}

if ($env:PNPM_HOME) { Add-PnpmDir (Join-Path $env:PNPM_HOME 'bin') }
Add-PnpmDir $env:PNPM_HOME
Add-PnpmDir (Join-Path $env:LOCALAPPDATA 'pnpm\bin')
Add-PnpmDir (Join-Path $env:APPDATA 'npm')
Add-PnpmDir (Join-Path $env:LOCALAPPDATA 'pnpm')
if ($node) { Add-PnpmDir $node.Dir }   # corepack enable 生成的 shim 落在 Node 目录

# --- 3. 前置到 PATH --------------------------------------------------------
if (-not $Report) {
    foreach ($devName in @('JAVA_HOME', 'ANDROID_HOME', 'FLUTTER_ROOT')) {
        if (-not [Environment]::GetEnvironmentVariable($devName)) {
            $devValue = [Environment]::GetEnvironmentVariable($devName, 'User')
            if ($devValue) { [Environment]::SetEnvironmentVariable($devName, $devValue, 'Process') }
        }
    }
    $androidBins = @(
        if ($env:JAVA_HOME) { Join-Path $env:JAVA_HOME 'bin' }
        if ($env:FLUTTER_ROOT) { Join-Path $env:FLUTTER_ROOT 'bin' }
        if ($env:ANDROID_HOME) {
            Join-Path $env:ANDROID_HOME 'platform-tools'
            Join-Path $env:ANDROID_HOME 'cmdline-tools\latest\bin'
        }
        Get-ChildItem -LiteralPath (Join-Path $env:LOCALAPPDATA 'Programs\Python') -Directory -ErrorAction SilentlyContinue |
            Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'python.exe') } |
            Sort-Object Name -Descending | ForEach-Object FullName
    ) | Where-Object { Test-Path -LiteralPath $_ -PathType Container }
    $prepend = @($node.Dir) + $pnpmDirs + @($androidBins)
    $keep = $env:Path -split ';' | Where-Object { $_ } |
        Where-Object { $p = $_.Trim().TrimEnd('\'); $prepend -notcontains $p }
    $env:Path = (@($prepend) + $keep) -join ';'
    if ($AndroidSigning) {
        $signingConfigPath = Join-Path $env:LOCALAPPDATA 'WustWiki\android-signing\signing.json'
        if (-not (Test-Path -LiteralPath $signingConfigPath)) {
            throw "缺少本机签名配置：$signingConfigPath"
        }
        $signingConfig = Get-Content -LiteralPath $signingConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if (-not (Test-Path -LiteralPath $signingConfig.storeFile) -or
            -not (Test-Path -LiteralPath $signingConfig.passwordFile) -or
            [string]::IsNullOrWhiteSpace($signingConfig.alias)) {
            throw '本机 Android 签名配置不完整。'
        }
        $signingSecret = (Get-Content -LiteralPath $signingConfig.passwordFile -Raw).Trim() | ConvertTo-SecureString
        $env:ANDROID_KEYSTORE_PATH = $signingConfig.storeFile
        $env:ANDROID_KEY_ALIAS = $signingConfig.alias
        $env:ANDROID_STORE_PASSWORD = [pscredential]::new('signing', $signingSecret).GetNetworkCredential().Password
        $env:ANDROID_KEY_PASSWORD = $env:ANDROID_STORE_PASSWORD
    }
}

# --- 4. 报告 ---------------------------------------------------------------
if (-not $Quiet) {
    $nodeNow = Get-Command node -ErrorAction SilentlyContinue
    $pnpmNow = Get-Command pnpm -ErrorAction SilentlyContinue
    Write-Host ''
    Write-Host 'WUST Wiki 开发环境' -ForegroundColor Cyan
    Write-Host ("  node  {0}  {1}" -f (Get-NodeVersion $node.Exe), $node.Exe)
    if ($pnpmNow) {
        $pv = (& pnpm --version 2>$null)
        Write-Host ("  pnpm  {0}  {1}" -f $pv, $pnpmNow.Source)
    } else {
        Write-Host '  pnpm  未找到' -ForegroundColor Yellow
        Write-Host '        可执行 npm i -g pnpm@12.26.0' -ForegroundColor Yellow
    }
    if ($nodeNow -and $nodeNow.Source -ne $node.Exe) {
        Write-Host ("  注意：node 仍解析到 {0}" -f $nodeNow.Source) -ForegroundColor Yellow
    }
    Write-Host ''
}
