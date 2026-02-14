#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Windows 11 + Intel Celeron 6305RE 系统检查脚本
.DESCRIPTION
    检查硬件配置和系统环境，评估是否适合运行AI应用
.NOTES
    需要管理员权限运行
#>

$ErrorActionPreference = "Stop"

Write-Host @"
╔═══════════════════════════════════════════════════════════════╗
║   Windows 11 AI Assistant 系统检查工具                        ║
║   适配: Intel Celeron 6305RE + 16GB RAM                      ║
╚═══════════════════════════════════════════════════════════════╝
"@ -ForegroundColor Cyan

Write-Host ""
Write-Host "[STEP 1] 正在检查系统信息..." -ForegroundColor Yellow

# 获取系统信息
$computerSystem = Get-CimInstance CIM_ComputerSystem
$processor = Get-CimInstance CIM_Processor
$operatingSystem = Get-CimInstance CIM_OperatingSystem
$physicalMemory = Get-CimInstance CIM_PhysicalMemory | Measure-Object -Property Capacity -Sum

Write-Host ""
Write-Host "📊 硬件信息:" -ForegroundColor Green
Write-Host "  设备名称: $($computerSystem.Name)"
Write-Host "  制造商: $($computerSystem.Manufacturer)"
Write-Host "  型号: $($computerSystem.Model)"
Write-Host ""
Write-Host "📊 处理器信息:" -ForegroundColor Green
Write-Host "  型号: $($processor.Name)"
Write-Host "  核心数: $($processor.NumberOfCores) 核"
Write-Host "  线程数: $($processor.NumberOfLogicalProcessors) 线程"
Write-Host "  基础频率: $($processor.MaxClockSpeed) MHz"
Write-Host ""

# 检查是否为Celeron
$isCeleron = $processor.Name -match "Celeron"
if ($isCeleron) {
    Write-Host "⚠️  检测到 Intel Celeron 处理器" -ForegroundColor Red
    Write-Host "    性能有限，建议使用云端API，避免本地大模型" -ForegroundColor Yellow
}

Write-Host "📊 内存信息:" -ForegroundColor Green
$totalRAM = [math]::Round($physicalMemory.Sum / 1GB, 2)
$availableRAM = [math]::Round($operatingSystem.FreePhysicalMemory / 1MB, 2)
$usedRAM = $totalRAM - $availableRAM

Write-Host "  总内存: $totalRAM GB"
Write-Host "  可用内存: $availableRAM GB"
Write-Host "  已用内存: $([math]::Round($usedRAM, 2)) GB"
Write-Host ""

# 内存警告
if ($availableRAM -lt 8) {
    Write-Host "⚠️  可用内存不足8GB" -ForegroundColor Red
    Write-Host "    当前可用: $availableRAM GB" -ForegroundColor Yellow
    Write-Host "    建议关闭其他程序后再运行AI应用" -ForegroundColor Yellow
}

Write-Host "📊 操作系统:" -ForegroundColor Green
Write-Host "  系统: $($operatingSystem.Caption)"
Write-Host "  版本: $($operatingSystem.Version)"
Write-Host "  架构: $($operatingSystem.OSArchitecture)"
Write-Host ""

# 检查Windows 11
$isWin11 = $operatingSystem.Caption -match "Windows 11"
if (-not $isWin11) {
    Write-Host "⚠️  未检测到Windows 11，部分功能可能不兼容" -ForegroundColor Red
}

Write-Host "[STEP 2] 正在检查虚拟化支持..." -ForegroundColor Yellow

# 检查虚拟化
$hyperV = $false
$wsl2 = $false

try {
    $hyperV = (Get-WindowsOptionalFeature -FeatureName Microsoft-Hyper-V-All -Online).State -eq "Enabled"
} catch {
    $hyperV = $false
}

try {
    $wsl2 = (Get-WindowsOptionalFeature -FeatureName Microsoft-Windows-Subsystem-Linux -Online).State -eq "Enabled"
} catch {
    $wsl2 = $false
}

Write-Host ""
Write-Host "📊 虚拟化状态:" -ForegroundColor Green
Write-Host "  Hyper-V: $(if($hyperV){'✅ 已启用'}else{'❌ 未启用'})"
Write-Host "  WSL2: $(if($wsl2){'✅ 已启用'}else{'❌ 未启用'})"
Write-Host ""

if (-not $hyperV -and -not $wsl2) {
    Write-Host "⚠️  警告: 虚拟化功能未启用" -ForegroundColor Red
    Write-Host "    Docker Desktop将无法运行" -ForegroundColor Yellow
    Write-Host "    请先运行: .\install-prerequisites.ps1" -ForegroundColor Cyan
}

Write-Host "[STEP 3] 正在检查Docker..." -ForegroundColor Yellow

$dockerInstalled = Test-Path "C:\Program Files\Docker\Docker\Docker Desktop.exe"
$dockerRunning = $false

if ($dockerInstalled) {
    try {
        $dockerVersion = docker --version 2>$null
        $dockerRunning = $?
        Write-Host ""
        Write-Host "📊 Docker状态:" -ForegroundColor Green
        Write-Host "  安装状态: ✅ 已安装"
        Write-Host "  版本: $dockerVersion"
        Write-Host "  运行状态: $(if($dockerRunning){'✅ 运行中'}else{'❌ 未运行'})"
    } catch {
        Write-Host ""
        Write-Host "📊 Docker状态:" -ForegroundColor Green
        Write-Host "  安装状态: ✅ 已安装"
        Write-Host "  运行状态: ❌ 未运行"
    }
} else {
    Write-Host ""
    Write-Host "📊 Docker状态:" -ForegroundColor Green
    Write-Host "  安装状态: ❌ 未安装"
    Write-Host "  请先运行: .\install-prerequisites.ps1" -ForegroundColor Cyan
}

Write-Host ""
Write-Host "[STEP 4] 性能评估..." -ForegroundColor Yellow

# 性能评分
$score = 0
$recommendations = @()

# CPU评分
if ($processor.NumberOfCores -ge 4) {
    $score += 2
} elseif ($processor.NumberOfCores -ge 2) {
    $score += 1
    $recommendations += "CPU核心数较少，建议限制并发任务"
}

if ($processor.MaxClockSpeed -ge 2500) {
    $score += 2
} elseif ($processor.MaxClockSpeed -ge 1800) {
    $score += 1
    $recommendations += "CPU频率较低，避免本地模型推理"
}

# 内存评分
if ($availableRAM -ge 12) {
    $score += 3
} elseif ($availableRAM -ge 8) {
    $score += 2
} elseif ($availableRAM -ge 4) {
    $score += 1
    $recommendations += "可用内存有限，必须使用云端API"
} else {
    $recommendations += "内存严重不足，无法运行AI应用"
}

Write-Host ""
Write-Host "📊 性能评分:" -ForegroundColor Green
Write-Host "  总分: $score / 7"

if ($score -ge 6) {
    Write-Host "  评级: 🟢 优秀 - 可以运行所有方案" -ForegroundColor Green
} elseif ($score -ge 4) {
    Write-Host "  评级: 🟡 良好 - 建议运行轻量级方案" -ForegroundColor Yellow
} elseif ($score -ge 2) {
    Write-Host "  评级: 🟠 一般 - 仅推荐n8n云端方案" -ForegroundColor Yellow
} else {
    Write-Host "  评级: 🔴 不足 - 建议升级硬件" -ForegroundColor Red
}

if ($recommendations.Count -gt 0) {
    Write-Host ""
    Write-Host "💡 优化建议:" -ForegroundColor Cyan
    foreach ($rec in $recommendations) {
        Write-Host "  • $rec"
    }
}

Write-Host ""
Write-Host "═══════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

# 最终推荐
Write-Host "🎯 针对本设备的推荐方案:" -ForegroundColor Green
Write-Host ""

if ($score -ge 5) {
    Write-Host "  1️⃣  n8n + 云端AI (最推荐)" -ForegroundColor Cyan
    Write-Host "      命令: .\n8n-win11-install.ps1"
    Write-Host ""
    Write-Host "  2️⃣  AnythingLLM + 云端AI" -ForegroundColor Cyan
    Write-Host "      命令: .\anythingllm-win11-install.ps1"
    Write-Host ""
    Write-Host "  3️⃣  OpenClaw 精简版" -ForegroundColor Cyan
    Write-Host "      命令: .\openclaw-win11-lite.ps1"
} elseif ($score -ge 3) {
    Write-Host "  1️⃣  n8n + 云端AI (唯一推荐)" -ForegroundColor Cyan
    Write-Host "      命令: .\n8n-win11-install.ps1"
    Write-Host "      原因: 资源占用最低，功能强大" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "  ⚠️  本设备性能有限，强烈建议使用云端API" -ForegroundColor Red
    Write-Host "      不要尝试运行本地模型！" -ForegroundColor Red
} else {
    Write-Host "  ❌ 本设备性能不足，建议:" -ForegroundColor Red
    Write-Host "      • 升级内存至16GB+")
    Write-Host "      • 或升级至i5/i7处理器"
    Write-Host "      • 或使用云端AI服务(无需本地部署)"
}

Write-Host ""
Write-Host "═══════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

# 下一步
Write-Host "📋 下一步操作:" -ForegroundColor Green
Write-Host ""

if (-not $dockerInstalled) {
    Write-Host "  1. 安装依赖: .\install-prerequisites.ps1"
    Write-Host "  2. 重启电脑"
    Write-Host "  3. 选择方案部署"
} elseif (-not $dockerRunning) {
    Write-Host "  1. 启动Docker Desktop"
    Write-Host "  2. 等待Docker就绪"
    Write-Host "  3. 选择方案部署"
} else {
    Write-Host "  ✅ 环境就绪，可以直接部署"
    Write-Host "  运行: .\n8n-win11-install.ps1"
}

Write-Host ""
Write-Host "按任意键退出..."
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
