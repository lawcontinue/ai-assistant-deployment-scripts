#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Windows 11 依赖安装脚本
.DESCRIPTION
    安装运行AI应用所需的依赖：
    - Docker Desktop
    - WSL2
    - Git
    - Node.js (可选)
.NOTES
    需要管理员权限
    需要网络连接
#>

$ErrorActionPreference = "Stop"

Write-Host @"
╔═══════════════════════════════════════════════════════════════╗
║   Windows 11 AI应用依赖安装程序                               ║
║   安装: Docker Desktop + WSL2 + Git                           ║
╚═══════════════════════════════════════════════════════════════╝
"@ -ForegroundColor Cyan

Write-Host ""

# 检查管理员权限
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "❌ 需要管理员权限运行此脚本" -ForegroundColor Red
    exit 1
}

Write-Host "此脚本将安装以下组件:" -ForegroundColor Blue
Write-Host "  • Docker Desktop (容器化平台)"
Write-Host "  • WSL2 (Windows Subsystem for Linux)"
Write-Host "  • Git (版本控制)"
Write-Host "  • Node.js (可选，用于OpenClaw)"
Write-Host ""

$confirm = Read-Host "是否继续? [Y/n]"
if ($confirm -ne "" -and $confirm -ne "Y" -and $confirm -ne "y") {
    Write-Host "已取消" -ForegroundColor Gray
    exit 0
}

# 1. 启用WSL2
Write-Host ""
Write-Host "═══════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""
Write-Host "[STEP 1/5] 启用WSL2..." -ForegroundColor Yellow

$wslEnabled = $false
try {
    $wslFeature = Get-WindowsOptionalFeature -FeatureName Microsoft-Windows-Subsystem-Linux -Online
    $wslEnabled = $wslFeature.State -eq "Enabled"
} catch {
    $wslEnabled = $false
}

if (-not $wslEnabled) {
    Write-Host "  正在启用WSL..." -ForegroundColor Blue
    Enable-WindowsOptionalFeature -FeatureName Microsoft-Windows-Subsystem-Linux -Online -NoRestart
    
    Write-Host "  正在启用虚拟机平台..." -ForegroundColor Blue
    Enable-WindowsOptionalFeature -FeatureName VirtualMachinePlatform -Online -NoRestart
    
    Write-Host "  ✅ WSL2已启用" -ForegroundColor Green
    Write-Host "  ⚠️  需要重启后才能生效" -ForegroundColor Yellow
} else {
    Write-Host "  ✅ WSL2已启用" -ForegroundColor Green
}

# 2. 更新WSL2内核
Write-Host ""
Write-Host "[STEP 2/5] 更新WSL2内核..." -ForegroundColor Yellow

$wslKernelUrl = "https://wslstorestorage.blob.core.windows.net/wslblob/wsl_update_x64.msi"
$wslKernelInstaller = "$env:TEMP\wsl_update_x64.msi"

try {
    Write-Host "  正在下载WSL2更新包..." -ForegroundColor Blue
    Invoke-WebRequest -Uri $wslKernelUrl -OutFile $wslKernelInstaller -UseBasicParsing
    
    Write-Host "  正在安装WSL2更新包..." -ForegroundColor Blue
    Start-Process -FilePath "msiexec.exe" -ArgumentList "/i `"$wslKernelInstaller`" /qn" -Wait
    
    # 设置WSL2为默认
    wsl --set-default-version 2 2>$null
    
    Write-Host "  ✅ WSL2内核已更新" -ForegroundColor Green
} catch {
    Write-Host "  ⚠️  WSL2内核更新失败 (可能已是最新版本)" -ForegroundColor Yellow
}

# 3. 安装Docker Desktop
Write-Host ""
Write-Host "[STEP 3/5] 检查Docker Desktop..." -ForegroundColor Yellow

$dockerInstalled = Test-Path "C:\Program Files\Docker\Docker\Docker Desktop.exe"

if (-not $dockerInstalled) {
    Write-Host "  Docker Desktop未安装" -ForegroundColor Blue
    
    $installDocker = Read-Host "  是否安装Docker Desktop? [Y/n]"
    if ($installDocker -eq "" -or $installDocker -eq "Y" -or $installDocker -eq "y") {
        Write-Host "  正在下载Docker Desktop..." -ForegroundColor Blue
        
        $dockerUrl = "https://desktop.docker.com/win/main/amd64/Docker%20Desktop%20Installer.exe"
        $dockerInstaller = "$env:TEMP\DockerDesktopInstaller.exe"
        
        try {
            Invoke-WebRequest -Uri $dockerUrl -OutFile $dockerInstaller -UseBasicParsing
            
            Write-Host "  正在安装Docker Desktop..." -ForegroundColor Blue
            Write-Host "  (安装过程需要几分钟，请耐心等待...)" -ForegroundColor Gray
            
            # 安装Docker Desktop
            Start-Process -FilePath $dockerInstaller -ArgumentList "install", "--quiet", "--accept-license", "--always-start-service", "--wsl-default-data-root=D:\\docker-data" -Wait
            
            Write-Host "  ✅ Docker Desktop已安装" -ForegroundColor Green
            Write-Host "  ⚠️  请手动启动Docker Desktop完成初始化" -ForegroundColor Yellow
        } catch {
            Write-Host "  ❌ Docker Desktop安装失败" -ForegroundColor Red
            Write-Host "  请手动下载安装: https://www.docker.com/products/docker-desktop" -ForegroundColor Yellow
        }
    }
} else {
    Write-Host "  ✅ Docker Desktop已安装" -ForegroundColor Green
}

# 4. 安装Git
Write-Host ""
Write-Host "[STEP 4/5] 检查Git..." -ForegroundColor Yellow

try {
    $gitVersion = git --version 2>$null
    if ($?) {
        Write-Host "  ✅ Git已安装: $gitVersion" -ForegroundColor Green
    } else {
        throw "Git not found"
    }
} catch {
    Write-Host "  Git未安装" -ForegroundColor Blue
    
    $installGit = Read-Host "  是否安装Git? [Y/n]"
    if ($installGit -eq "" -or $installGit -eq "Y" -or $installGit -eq "y") {
        Write-Host "  正在下载Git..." -ForegroundColor Blue
        
        $gitUrl = "https://github.com/git-for-windows/git/releases/download/v2.47.1.windows.1/Git-2.47.1-64-bit.exe"
        $gitInstaller = "$env:TEMP\GitInstaller.exe"
        
        try {
            Invoke-WebRequest -Uri $gitUrl -OutFile $gitInstaller -UseBasicParsing
            
            Write-Host "  正在安装Git..." -ForegroundColor Blue
            Start-Process -FilePath $gitInstaller -ArgumentList "/VERYSILENT", "/NORESTART" -Wait
            
            # 刷新环境变量
            $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")
            
            Write-Host "  ✅ Git已安装" -ForegroundColor Green
        } catch {
            Write-Host "  ❌ Git安装失败" -ForegroundColor Red
            Write-Host "  请手动下载安装: https://git-scm.com/download/win" -ForegroundColor Yellow
        }
    }
}

# 5. 安装Node.js (可选)
Write-Host ""
Write-Host "[STEP 5/5] 检查Node.js..." -ForegroundColor Yellow

try {
    $nodeVersion = node --version 2>$null
    if ($?) {
        Write-Host "  ✅ Node.js已安装: $nodeVersion" -ForegroundColor Green
    } else {
        throw "Node not found"
    }
} catch {
    Write-Host "  Node.js未安装" -ForegroundColor Blue
    
    $installNode = Read-Host "  是否安装Node.js? (OpenClaw需要) [Y/n]"
    if ($installNode -eq "" -or $installNode -eq "Y" -or $installNode -eq "y") {
        Write-Host "  正在下载Node.js 22 LTS..." -ForegroundColor Blue
        
        $nodeUrl = "https://nodejs.org/dist/v22.11.0/node-v22.11.0-x64.msi"
        $nodeInstaller = "$env:TEMP\node-setup.msi"
        
        try {
            Invoke-WebRequest -Uri $nodeUrl -OutFile $nodeInstaller -UseBasicParsing
            
            Write-Host "  正在安装Node.js..." -ForegroundColor Blue
            Start-Process -FilePath "msiexec.exe" -ArgumentList "/i `"$nodeInstaller`" /qn" -Wait
            
            # 刷新环境变量
            $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")
            
            Write-Host "  ✅ Node.js已安装" -ForegroundColor Green
        } catch {
            Write-Host "  ❌ Node.js安装失败" -ForegroundColor Red
            Write-Host "  请手动下载安装: https://nodejs.org/" -ForegroundColor Yellow
        }
    }
}

# 完成
Write-Host ""
Write-Host "═══════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""
Write-Host "✅ 依赖安装完成!" -ForegroundColor Green
Write-Host ""
Write-Host "📋 安装摘要:" -ForegroundColor Green
Write-Host "  • WSL2: $(if($wslEnabled){'已启用'}else{'已启用，需要重启'})"
Write-Host "  • Docker Desktop: $(if($dockerInstalled){'已安装'}else{'请手动启动完成配置'})"
Write-Host "  • Git: $(if($?){'已安装'}else{'请检查安装状态'})"
Write-Host "  • Node.js: $(if($?){'已安装或跳过'}else{'请检查安装状态'})"
Write-Host ""

if (-not $wslEnabled -or -not $dockerInstalled) {
    Write-Host "⚠️  重要:" -ForegroundColor Red
    Write-Host "  部分组件需要重启后才能使用" -ForegroundColor Yellow
    Write-Host ""
    
    $restart = Read-Host "是否立即重启? [y/N]"
    if ($restart -eq "y" -or $restart -eq "Y") {
        Write-Host ""
        Write-Host "系统将在5秒后重启..." -ForegroundColor Cyan
        Start-Sleep -Seconds 5
        Restart-Computer -Force
    } else {
        Write-Host ""
        Write-Host "请稍后手动重启系统，然后运行安装脚本" -ForegroundColor Gray
    }
} else {
    Write-Host "🚀 环境已就绪，可以开始部署AI应用!" -ForegroundColor Green
    Write-Host ""
    Write-Host "推荐部署命令:" -ForegroundColor Cyan
    Write-Host "  • n8n:          .\n8n-win11-install.ps1"
    Write-Host "  • AnythingLLM:  .\anythingllm-win11-install.ps1"
    Write-Host "  • OpenClaw:     .\openclaw-win11-lite.ps1"
}

Write-Host ""
Write-Host "按任意键退出..."
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
