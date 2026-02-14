#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Windows 11 系统优化脚本
.DESCRIPTION
    为 Intel Celeron 6305RE 设备优化Windows性能
    禁用不必要的服务，释放更多资源给AI应用
.NOTES
    需要管理员权限
#>

$ErrorActionPreference = "Stop"

Write-Host @"
╔═══════════════════════════════════════════════════════════════╗
║   Windows 11 系统优化工具                                     ║
║   适配: Intel Celeron 6305RE (释放资源给AI应用)               ║
╚═══════════════════════════════════════════════════════════════╝
"@ -ForegroundColor Cyan

Write-Host ""

# 检查管理员权限
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "❌ 需要管理员权限运行此脚本" -ForegroundColor Red
    exit 1
}

Write-Host "⚠️  警告:" -ForegroundColor Yellow
Write-Host "  此脚本将修改系统设置以优化性能" -ForegroundColor Yellow
Write-Host "  某些功能(如Windows搜索)将被禁用" -ForegroundColor Yellow
Write-Host ""

$confirm = Read-Host "是否继续? [Y/n]"
if ($confirm -ne "" -and $confirm -ne "Y" -and $confirm -ne "y") {
    Write-Host "已取消" -ForegroundColor Gray
    exit 0
}

Write-Host ""
Write-Host "═══════════════════════════════════════════════════════════════" -ForegroundColor Cyan

# 1. 禁用Windows搜索服务
Write-Host ""
Write-Host "[1/8] 禁用Windows搜索服务..." -ForegroundColor Yellow

try {
    Stop-Service -Name "WSearch" -Force -ErrorAction SilentlyContinue
    Set-Service -Name "WSearch" -StartupType Disabled
    Write-Host "  ✅ Windows搜索已禁用" -ForegroundColor Green
} catch {
    Write-Host "  ⚠️  Windows搜索禁用失败 (可能已禁用)" -ForegroundColor Yellow
}

# 2. 禁用Superfetch/SysMain
Write-Host ""
Write-Host "[2/8] 禁用SysMain服务..." -ForegroundColor Yellow

try {
    Stop-Service -Name "SysMain" -Force -ErrorAction SilentlyContinue
    Set-Service -Name "SysMain" -StartupType Disabled
    Write-Host "  ✅ SysMain已禁用" -ForegroundColor Green
} catch {
    Write-Host "  ⚠️  SysMain禁用失败" -ForegroundColor Yellow
}

# 3. 禁用Windows Update自动下载 (可选)
Write-Host ""
Write-Host "[3/8] 配置Windows Update..." -ForegroundColor Yellow

$disableUpdate = Read-Host "  是否暂停Windows Update? (运行AI时可减少干扰) [y/N]"
if ($disableUpdate -eq "y" -or $disableUpdate -eq "Y") {
    try {
        Stop-Service -Name "wuauserv" -Force -ErrorAction SilentlyContinue
        Set-Service -Name "wuauserv" -StartupType Disabled
        Write-Host "  ✅ Windows Update已暂停" -ForegroundColor Green
        Write-Host "  ⚠️  请记住手动检查更新!" -ForegroundColor Yellow
    } catch {
        Write-Host "  ⚠️  Windows Update配置失败" -ForegroundColor Yellow
    }
} else {
    Write-Host "  ℹ️  保持Windows Update开启" -ForegroundColor Gray
}

# 4. 调整视觉效果
Write-Host ""
Write-Host "[4/8] 调整视觉效果..." -ForegroundColor Yellow

try {
    $performanceKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects"
    if (-not (Test-Path $performanceKey)) {
        New-Item -Path $performanceKey -Force | Out-Null
    }
    Set-ItemProperty -Path $performanceKey -Name "VisualFXSetting" -Value 2
    
    # 使用性能选项
    $systemKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
    Set-ItemProperty -Path $systemKey -Name "ListviewAlphaSelect" -Value 0
    Set-ItemProperty -Path $systemKey -Name "ListviewShadow" -Value 0
    Set-ItemProperty -Path $systemKey -Name "TaskbarAnimations" -Value 0
    
    Write-Host "  ✅ 视觉效果已调整为最佳性能" -ForegroundColor Green
} catch {
    Write-Host "  ⚠️  视觉效果调整失败" -ForegroundColor Yellow
}

# 5. 禁用透明度效果
Write-Host ""
Write-Host "[5/8] 禁用透明度效果..." -ForegroundColor Yellow

try {
    $personalizeKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"
    if (Test-Path $personalizeKey) {
        Set-ItemProperty -Path $personalizeKey -Name "EnableTransparency" -Value 0
    }
    Write-Host "  ✅ 透明度效果已禁用" -ForegroundColor Green
} catch {
    Write-Host "  ⚠️  透明度效果禁用失败" -ForegroundColor Yellow
}

# 6. 配置虚拟内存
Write-Host ""
Write-Host "[6/8] 检查虚拟内存..." -ForegroundColor Yellow

$os = Get-CimInstance Win32_OperatingSystem
$totalRAM = [math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
$recommendedSwap = [math]::Max(4096, [math]::Min(8192, $totalRAM * 1024))

Write-Host "  物理内存: $totalRAM GB" -ForegroundColor Gray
Write-Host "  推荐虚拟内存: $([math]::Round($recommendedSwap/1024, 2)) GB" -ForegroundColor Gray

$adjustSwap = Read-Host "  是否自动配置虚拟内存? [Y/n]"
if ($adjustSwap -eq "" -or $adjustSwap -eq "Y" -or $adjustSwap -eq "y") {
    try {
        # 使用wmic配置虚拟内存
        $null = wmic computersystem where "name='$env:COMPUTERNAME'" set AutomaticManagedPagefile=False
        $null = wmic pagefileset where "name='C:\\\\pagefile.sys'" set InitialSize=$recommendedSwap,MaximumSize=$recommendedSwap
        Write-Host "  ✅ 虚拟内存已配置" -ForegroundColor Green
        Write-Host "  ⚠️  需要重启生效" -ForegroundColor Yellow
    } catch {
        Write-Host "  ⚠️  虚拟内存配置失败" -ForegroundColor Yellow
    }
}

# 7. 禁用启动项
Write-Host ""
Write-Host "[7/8] 检查启动项..." -ForegroundColor Yellow

$startupItems = Get-CimInstance Win32_StartupCommand | Where-Object { 
    $_.Name -match "OneDrive|Skype|Teams|Spotify|Adobe|GoogleUpdate" 
}

if ($startupItems.Count -gt 0) {
    Write-Host "  发现以下启动项可能影响性能:" -ForegroundColor Yellow
    foreach ($item in $startupItems) {
        Write-Host "    - $($item.Name)" -ForegroundColor Gray
    }
    
    $disableStartup = Read-Host "  是否禁用这些启动项? [y/N]"
    if ($disableStartup -eq "y" -or $disableStartup -eq "Y") {
        foreach ($item in $startupItems) {
            try {
                Remove-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -Name $item.Name -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path "HKLM:\Software\Microsoft\Windows\CurrentVersion\Run" -Name $item.Name -ErrorAction SilentlyContinue
                Write-Host "  ✅ 已禁用: $($item.Name)" -ForegroundColor Green
            } catch {
                Write-Host "  ⚠️  无法禁用: $($item.Name)" -ForegroundColor Yellow
            }
        }
    }
} else {
    Write-Host "  ℹ️  未发现明显影响性能的启动项" -ForegroundColor Gray
}

# 8. 清理临时文件
Write-Host ""
Write-Host "[8/8] 清理临时文件..." -ForegroundColor Yellow

try {
    $tempDirs = @(
        $env:TEMP,
        "$env:SystemRoot\Temp",
        "$env:LOCALAPPDATA\Temp"
    )
    
    $totalCleaned = 0
    foreach ($dir in $tempDirs) {
        if (Test-Path $dir) {
            $items = Get-ChildItem $dir -Recurse -ErrorAction SilentlyContinue
            $size = ($items | Measure-Object -Property Length -Sum).Sum
            Remove-Item "$dir\*" -Recurse -Force -ErrorAction SilentlyContinue
            $totalCleaned += $size
        }
    }
    
    $cleanedMB = [math]::Round($totalCleaned / 1MB, 2)
    Write-Host "  ✅ 已清理临时文件: $cleanedMB MB" -ForegroundColor Green
} catch {
    Write-Host "  ⚠️  临时文件清理失败" -ForegroundColor Yellow
}

# 清理Windows更新缓存
try {
    $updateCache = "$env:SystemRoot\SoftwareDistribution\Download"
    if (Test-Path $updateCache) {
        Stop-Service -Name "wuauserv" -Force -ErrorAction SilentlyContinue
        Remove-Item "$updateCache\*" -Recurse -Force -ErrorAction SilentlyContinue
        Start-Service -Name "wuauserv" -ErrorAction SilentlyContinue
        Write-Host "  ✅ Windows更新缓存已清理" -ForegroundColor Green
    }
} catch {
    Write-Host "  ⚠️  Windows更新缓存清理失败" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "═══════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""
Write-Host "✅ 系统优化完成!" -ForegroundColor Green
Write-Host ""

# 显示优化结果
Write-Host "📊 优化摘要:" -ForegroundColor Green
Write-Host "  • Windows搜索: 已禁用"
Write-Host "  • SysMain服务: 已禁用"
Write-Host "  • 视觉效果: 已调整为最佳性能"
Write-Host "  • 透明度效果: 已禁用"
Write-Host "  • 临时文件: 已清理"
Write-Host ""

# 重启提示
Write-Host "⚠️  建议重启电脑以应用所有更改" -ForegroundColor Yellow
$restart = Read-Host "是否立即重启? [y/N]"
if ($restart -eq "y" -or $restart -eq "Y") {
    Write-Host ""
    Write-Host "系统将在5秒后重启..." -ForegroundColor Cyan
    Start-Sleep -Seconds 5
    Restart-Computer -Force
} else {
    Write-Host ""
    Write-Host "请稍后手动重启系统" -ForegroundColor Gray
}

Write-Host ""
Write-Host "按任意键退出..."
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
