<#
.SYNOPSIS
    Antigravity 中文界面 + 增强功能一键安装/还原脚本。

.DESCRIPTION
    只做三件事：读取本机 Antigravity 版本 → 从上游 Release 下载匹配的汉化包 →
    校验 SHA-256 后替换 app.asar。可选在本机安装 GravMate 以启用宠物与配额显示。

    本仓库不包含、也不分发任何 Google 文件。所有应用包均来自上游项目发布页。

.PARAMETER Mode
    install  安装/修复汉化（默认）
    restore  还原到安装前的文件
    status   查看当前版本、补丁与备份状态
    check    只检查上游是否有适配当前版本的包，不改动任何文件

.PARAMETER WithGravMate
    安装汉化后，用 npm 全局安装 GravMate 并应用补丁（宠物、配额环、用量统计）。

.PARAMETER DryRun
    只打印将要执行的动作，不写入磁盘、不结束进程。

.EXAMPLE
    .\antigravity-zh.ps1 status
    .\antigravity-zh.ps1 install -DryRun
    .\antigravity-zh.ps1 install -WithGravMate
    .\antigravity-zh.ps1 restore
#>
[CmdletBinding()]
param(
    [ValidateSet('install', 'restore', 'status', 'check')]
    [string]$Mode = 'install',

    [switch]$WithGravMate,
    [switch]$DryRun,

    [string]$AppPath,
    [string]$BackupPath,
    [string]$UpstreamRepo = 'antigravity-cn-community/Antigravity-Chinese-Localization'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$script:HomeRoot = Join-Path $env:USERPROFILE '.antigravity-zh'
$script:CacheDir = Join-Path $script:HomeRoot 'cache'
$script:BackupDir = Join-Path $script:HomeRoot 'backups'
$script:LogFile = Join-Path $script:HomeRoot 'install.log'

function Write-Step { param([string]$Message) Write-Host "==> $Message" -ForegroundColor Cyan }
function Write-Ok { param([string]$Message) Write-Host "    $Message" -ForegroundColor Green }
function Write-Warn { param([string]$Message) Write-Host "    $Message" -ForegroundColor Yellow }
function Fail { param([string]$Message) Write-Host "`n[失败] $Message" -ForegroundColor Red; exit 1 }

function Initialize-Dirs {
    foreach ($d in @($script:HomeRoot, $script:CacheDir, $script:BackupDir)) {
        if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
    }
}

function Log {
    param([string]$Message)
    if ($DryRun) { return }
    $line = "{0}  {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8
}

function Resolve-AppPath {
    param([string]$Candidate)
    if ($Candidate) {
        if (-not (Test-Path -LiteralPath $Candidate)) { Fail "指定的路径不存在：$Candidate" }
        return $Candidate
    }
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'Programs\antigravity'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Antigravity'),
        'C:\Program Files\Antigravity'
    )
    foreach ($c in $candidates) {
        if (Test-Path -LiteralPath (Join-Path $c 'resources\app.asar')) { return $c }
    }
    Fail '没找到 Antigravity 安装目录。请用 -AppPath 指定，例如 -AppPath "D:\Apps\antigravity"。'
}

function Get-ClientVersion {
    param([string]$Root)
    $exe = Join-Path $Root 'Antigravity.exe'
    if (-not (Test-Path -LiteralPath $exe)) { Fail "安装目录里没有 Antigravity.exe：$Root" }
    $raw = (Get-Item -LiteralPath $exe).VersionInfo.ProductVersion
    if (-not $raw) { Fail '读不到客户端版本号，无法匹配上游包。' }
    $parts = $raw -split '\.'
    while ($parts.Count -gt 3) { $parts = $parts[0..($parts.Count - 2)] }
    if ($parts.Count -eq 4 -and $parts[3] -eq '0') { $parts = $parts[0..2] }
    return ($parts -join '.')
}

function Test-AppRunning {
    return @(Get-Process -Name 'Antigravity' -ErrorAction SilentlyContinue).Count -gt 0
}

function Stop-App {
    if (-not (Test-AppRunning)) { return }
    if ($DryRun) { Write-Warn '[DryRun] 会尝试关闭 Antigravity'; return }
    Write-Step '正在关闭 Antigravity，请先确认没有未保存的内容'
    Get-Process -Name 'Antigravity' -ErrorAction SilentlyContinue |
        Where-Object { $_.MainWindowHandle -ne 0 } |
        ForEach-Object { $_.CloseMainWindow() | Out-Null }
    for ($i = 0; $i -lt 20; $i++) {
        Start-Sleep -Milliseconds 500
        if (-not (Test-AppRunning)) { Write-Ok '已完全退出'; return }
    }
    Fail 'Antigravity 仍在运行，请手动退出后重试。'
}

function Get-UpstreamRelease {
    param([string]$Version)
    if ($DryRun) {
        Write-Warn "[DryRun] 会查询 https://api.github.com/repos/$UpstreamRepo/releases/tags/v$Version"
        return $null
    }
    $uri = "https://api.github.com/repos/$UpstreamRepo/releases/tags/v$Version"
    try {
        return Invoke-RestMethod -Uri $uri -Headers @{ 'User-Agent' = 'antigravity-zh-combo' } -TimeoutSec 30
    }
    catch {
        $status = $null
        if ($_.Exception.Response) { $status = [int]$_.Exception.Response.StatusCode }
        if ($status -eq 404) {
            Fail "上游还没有适配 v$Version 的发布包。请等上游更新，或先不要升级客户端。`n    上游地址：https://github.com/$UpstreamRepo/releases"
        }
        Fail "查询上游发布失败：$($_.Exception.Message)"
    }
}

function Save-Asset {
    param($Release, [string]$Name)
    $asset = $Release.assets | Where-Object { $_.name -eq $Name } | Select-Object -First 1
    if (-not $asset) { Fail "上游发布里没有 $Name，可能包结构有变，请先别安装并到上游反馈。" }
    $dest = Join-Path $script:CacheDir ("{0}-{1}" -f $Release.tag_name, $Name)
    if ($DryRun) { Write-Warn "[DryRun] 会下载 $Name 到 $dest"; return $dest }
    Write-Host "    下载 $Name ..." -NoNewline
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $dest -UseBasicParsing -TimeoutSec 300
    Write-Host ' 完成'
    return $dest
}

function Get-ExpectedHash {
    param([string]$SumsFile, [string]$AssetName)
    $match = Get-Content -LiteralPath $SumsFile -Encoding UTF8 |
        Where-Object { $_ -match '\S' -and ($_ -split '\s+')[-1] -eq $AssetName } |
        Select-Object -First 1
    if (-not $match) { Fail "SHA256SUMS.txt 里没有 $AssetName 的校验值，请勿安装。" }
    return ($match -split '\s+')[0].ToLower()
}

function Backup-CurrentAsar {
    param([string]$AsarPath)
    $hash = (Get-FileHash -LiteralPath $AsarPath -Algorithm SHA256).Hash.ToLower()
    $short = $hash.Substring(0, 8)
    $dir = Join-Path $script:BackupDir ("{0}-{1}" -f (Get-Date -Format 'yyyyMMdd-HHmmss'), $short)
    if ($DryRun) { Write-Warn "[DryRun] 会备份到 $dir"; return $null }
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    Copy-Item -LiteralPath $AsarPath -Destination (Join-Path $dir 'app.asar') -Force
    @{ hash = $hash; created = (Get-Date).ToString('o'); appPath = $AppPath } |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $dir 'meta.json') -Encoding UTF8
    Write-Ok "已备份到 $dir"
    return $dir
}

function Invoke-GravMate {
    param([string]$Root)
    if ($DryRun) { Write-Warn '[DryRun] 会在汉化完成后安装并应用 GravMate'; return }
    Write-Step '安装/应用 GravMate（宠物与配额显示）'
    $cmd = Get-Command gravmate -ErrorAction SilentlyContinue
    if (-not $cmd) {
        $npm = Get-Command npm -ErrorAction SilentlyContinue
        if (-not $npm) {
            Write-Warn '没检测到 Node.js/npm，跳过 GravMate。可自行安装后运行：npm i -g gravmate && gravmate apply'
            return
        }
        & npm install -g gravmate --silent
    }
    & gravmate apply
    if ($LASTEXITCODE -ne 0) { Write-Warn 'GravMate 应用失败，中文界面不受影响。' }
    else { Write-Ok 'GravMate 已应用' }
}

function Show-Status {
    param([string]$Root, [string]$AsarPath, [string]$Version)
    $hash = (Get-FileHash -LiteralPath $AsarPath -Algorithm SHA256).Hash.ToLower()
    Write-Step '当前状态'
    Write-Host "    安装目录 : $Root"
    Write-Host "    客户端版本: $Version"
    Write-Host "    app.asar  : $AsarPath"
    Write-Host "    文件大小  : $([math]::Round((Get-Item -LiteralPath $AsarPath).Length / 1MB, 2)) MB"
    Write-Host "    SHA-256   : $hash"
    Write-Host "    安装时间  : $((Get-Item -LiteralPath $AsarPath).LastWriteTime)"
    $backups = @()
    if (Test-Path -LiteralPath $script:BackupDir) {
        $backups = @(Get-ChildItem -LiteralPath $script:BackupDir -Directory | Sort-Object Name -Descending)
    }
    if ($backups.Count -gt 0) {
        Write-Host "`n    可用备份（最新在上）:"
        $backups | Select-Object -First 5 | ForEach-Object { Write-Host "      $($_.Name)" }
    }
    else {
        Write-Host "`n    暂无备份记录"
    }
}

function Invoke-Install {
    param([string]$Root, [string]$AsarPath, [string]$Version)

    if ($DryRun) {
        Write-Step "演练：为 v$Version 装配中文界面"
        Write-Warn "[DryRun] 查询 GitHub Release：https://github.com/$UpstreamRepo/releases/tags/v$Version"
        Write-Warn '[DryRun] 下载 app.asar 与 SHA256SUMS.txt，本地比对 SHA-256'
        Write-Warn '[DryRun] 关闭 Antigravity，备份当前 app.asar 到 ~/.antigravity-zh/backups/'
        Write-Warn "[DryRun] 替换 $AsarPath"
        if ($WithGravMate) { Write-Warn '[DryRun] 执行 npm i -g gravmate && gravmate apply' }
        Write-Warn '[DryRun] 重新启动客户端'
        Write-Host '     演练结束，未改动任何文件。' -ForegroundColor Green
        return
    }

    Write-Step "为 v$Version 查找上游汉化包"
    $release = Get-UpstreamRelease -Version $Version
    if ($release) { Write-Ok "找到：$($release.name)" }

    $asarFile = Save-Asset -Release $release -Name 'app.asar'
    $sumsFile = Save-Asset -Release $release -Name 'SHA256SUMS.txt'

    if (-not $DryRun) {
        Write-Step '校验 SHA-256'
        $expected = Get-ExpectedHash -SumsFile $sumsFile -AssetName 'app.asar'
        $actual = (Get-FileHash -LiteralPath $asarFile -Algorithm SHA256).Hash.ToLower()
        if ($expected -ne $actual) { Fail "哈希不匹配，已中止。`n    期望：$expected`n    实际：$actual" }
        Write-Ok '校验通过'
    }

    Stop-App
    Backup-CurrentAsar -AsarPath $AsarPath | Out-Null

    Write-Step '替换 app.asar'
    if ($DryRun) { Write-Warn "[DryRun] 会写入 $AsarPath" }
    else {
        Copy-Item -LiteralPath $asarFile -Destination $AsarPath -Force
        Write-Ok '替换完成'
        Log "install version=$Version hash=$((Get-FileHash -LiteralPath $AsarPath -Algorithm SHA256).Hash.ToLower())"
    }

    if ($WithGravMate) { Invoke-GravMate -Root $Root }

    if (-not $DryRun) {
        Write-Step '启动 Antigravity'
        Start-Process -FilePath (Join-Path $Root 'Antigravity.exe') | Out-Null
    }
    Write-Host "`n完成。界面语言可在「设置 → 外观」里调整。" -ForegroundColor Green
}

function Invoke-Restore {
    param([string]$Root, [string]$AsarPath)
    $target = $BackupPath
    if (-not $target) {
        if (-not (Test-Path -LiteralPath $script:BackupDir)) { Fail '没有任何备份，无法还原。' }
        $latest = Get-ChildItem -LiteralPath $script:BackupDir -Directory | Sort-Object Name -Descending | Select-Object -First 1
        if (-not $latest) { Fail '没有任何备份，无法还原。' }
        $target = Join-Path $latest.FullName 'app.asar'
    }
    if (-not (Test-Path -LiteralPath $target)) { Fail "备份文件不存在：$target" }

    Stop-App
    Write-Step "正在还原 $target"
    if ($DryRun) { Write-Warn "[DryRun] 会写回 $AsarPath"; return }
    Copy-Item -LiteralPath $target -Destination $AsarPath -Force
    Log "restore from=$target"
    Write-Ok '已还原'
    Start-Process -FilePath (Join-Path $Root 'Antigravity.exe') | Out-Null
    Write-Host "`n还原完成。" -ForegroundColor Green
}

# ---------------- main ----------------

if (-not $DryRun) { Initialize-Dirs }
$AppPath = Resolve-AppPath -Candidate $AppPath
$asar = Join-Path $AppPath 'resources\app.asar'
$version = Get-ClientVersion -Root $AppPath

switch ($Mode) {
    'status' { Show-Status -Root $AppPath -AsarPath $asar -Version $version }
    'check' {
        Write-Step "检查上游是否有 v$version 的包"
        $release = Get-UpstreamRelease -Version $version
        if ($release) { Write-Ok "有：$($release.name)（发布于 $($release.published_at)）" }
    }
    'install' { Invoke-Install -Root $AppPath -AsarPath $asar -Version $version }
    'restore' { Invoke-Restore -Root $AppPath -AsarPath $asar }
}