#Requires -Version 5.1
<#
.SYNOPSIS
    自动计算版本号并推送 Git 标签，触发 aioj-judge Docker 构建。

.DESCRIPTION
    版本号格式: v{年份差}.{月日}.{序号}
    - 年份差 = 当前年份 - 2025
    - 月日   = MMDD
    - 序号   = 当天同前缀标签的递增序号（01 开始）
    例如今天第一次推送: v1.0422.01
#>

$ErrorActionPreference = 'Stop'

$now       = Get-Date
$yearDiff  = $now.Year - 2025
$datePart  = $now.ToString('MMdd')
$tagPrefix = "v$yearDiff.$datePart."

Write-Host "正在获取标签列表..." -ForegroundColor Cyan

# 临时忽略错误，避免网络问题导致脚本中断
$oldEAP = $ErrorActionPreference
$ErrorActionPreference = 'SilentlyContinue'
git fetch --tags origin 2>$null | Out-Null
$fetchOk = $LASTEXITCODE -eq 0
$ErrorActionPreference = $oldEAP

if (-not $fetchOk) {
    Write-Host ""
    Write-Host "警告：无法连接远程仓库获取最新标签，将使用本地标签继续计算..." -ForegroundColor Yellow
    Write-Host "（若需拉取远程最新标签，请检查网络或尝试：git fetch --tags origin）" -ForegroundColor DarkGray
    Write-Host ""
}

$allTags = git tag -l "$($tagPrefix)*" 2>$null
$allTags = @($allTags) | Where-Object { $_ -match "^$([regex]::Escape($tagPrefix))\d+$" }

$nextSeq = 1
if ($allTags) {
    $maxSeq = $allTags | ForEach-Object {
        $_.Substring($tagPrefix.Length) -as [int]
    } | Measure-Object -Maximum | Select-Object -ExpandProperty Maximum

    $nextSeq = $maxSeq + 1
}

$newTag = $tagPrefix + ([int]$nextSeq).ToString('00')

Write-Host ""
Write-Host "即将创建并推送标签: " -NoNewline
Write-Host $newTag -ForegroundColor Green
Write-Host ""

git tag $newTag
git push origin $newTag

$remoteUrl = git remote get-url origin 2>$null
$repoPath  = if ($remoteUrl -match '[:/]([^/]+/[^/]+?)(?:\.git)?$') { $Matches[1] } else { '<owner>/<repo>' }

$aliyunRegistry = "crpi-24eqfvp93x6tspe9.cn-shenzhen.personal.cr.aliyuncs.com"
$aliyunNs       = $env:ALIYUN_NAMESPACE
if (-not $aliyunNs) { $aliyunNs = "aiojnet" }

$imageName = "aioj-judge"

Write-Host "标签已推送，GitHub Actions 将自动触发构建。" -ForegroundColor Green
Write-Host ""
Write-Host "镜像地址:"
Write-Host "  GHCR:" -ForegroundColor Gray
Write-Host "    ghcr.io/$repoPath/$imageName`:$newTag" -ForegroundColor Yellow
Write-Host "  Aliyun ACR:" -ForegroundColor Gray
Write-Host "    $aliyunRegistry/$aliyunNs/$imageName`:$newTag" -ForegroundColor Yellow
