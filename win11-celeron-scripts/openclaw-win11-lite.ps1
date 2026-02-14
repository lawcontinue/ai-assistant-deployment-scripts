#Requires -RunAsAdministrator
<#
.SYNOPSIS
    OpenClaw Windows 11 精简版安装脚本
.DESCRIPTION
    专为 Intel Celeron 6305RE + 低内存优化
    禁用本地模型，仅支持云端API
.NOTES
    需要管理员权限
#>

$ErrorActionPreference = "Stop"

Write-Host @"
╔═══════════════════════════════════════════════════════════════╗
║   OpenClaw Windows 11 精简版安装程序                          ║
║   适配: Intel Celeron 6305RE (禁用本地模型)                  ║
║   注意: 仅支持云端API，不适合本地推理                        ║
╚═══════════════════════════════════════════════════════════════╝
"@ -ForegroundColor Cyan

Write-Host ""
Write-Host "⚠️  性能警告:" -ForegroundColor Red -BackgroundColor Black
Write-Host "  本设备使用Intel Celeron 6305RE处理器" -ForegroundColor Yellow
Write-Host "  性能有限，此版本已禁用所有本地模型支持" -ForegroundColor Yellow
Write-Host "  仅支持云端API (OpenAI/Claude/Groq)" -ForegroundColor Yellow
Write-Host ""

# 检查Node.js
Write-Host "[STEP 1] 检查Node.js环境..." -ForegroundColor Yellow

$nodeInstalled = $false
try {
    $nodeVersion = node --version 2>$null
    if ($?) {
        Write-Host "  Node.js已安装: $nodeVersion" -ForegroundColor Green
        $nodeInstalled = $true
        
        # 检查版本
        $versionNum = [version]($nodeVersion -replace 'v', '')
        if ($versionNum -lt [version]"22.0.0") {
            Write-Host "  ⚠️  Node.js版本过低，建议升级至22.x" -ForegroundColor Yellow
        }
    }
} catch {
    $nodeInstalled = $false
}

if (-not $nodeInstalled) {
    Write-Host "  Node.js未安装，正在下载安装程序..." -ForegroundColor Blue
    
    # 下载Node.js 22 LTS
    $nodeInstaller = "$env:TEMP\node-setup.msi"
    $nodeUrl = "https://nodejs.org/dist/v22.11.0/node-v22.11.0-x64.msi"
    
    Invoke-WebRequest -Uri $nodeUrl -OutFile $nodeInstaller
    
    Write-Host "  正在安装Node.js..." -ForegroundColor Blue
    Start-Process -FilePath "msiexec.exe" -ArgumentList "/i `"$nodeInstaller`" /qn" -Wait
    
    # 刷新环境变量
    $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")
    
    Write-Host "  ✅ Node.js安装完成" -ForegroundColor Green
}

# 安装OpenClaw
Write-Host ""
Write-Host "[STEP 2] 安装OpenClaw (精简版)..." -ForegroundColor Yellow

# 安装openclaw CLI
Write-Host "  正在安装OpenClaw CLI..." -ForegroundColor Blue
npm install -g openclaw

if (-not $?) {
    Write-Host "  ❌ OpenClaw安装失败" -ForegroundColor Red
    exit 1
}

Write-Host "  ✅ OpenClaw安装完成" -ForegroundColor Green

# 选择存储位置
Write-Host ""
Write-Host "[STEP 3] 配置存储位置..." -ForegroundColor Yellow

Write-Host "  请选择数据存储位置:" -ForegroundColor Blue
Write-Host "    [1] C:\openclaw-data (默认)"
Write-Host "    [2] D:\openclaw-data (如果有D盘)"
Write-Host "    [3] 自定义路径"
Write-Host ""

$choice = Read-Host "  请选择 [1]"
if ([string]::IsNullOrEmpty($choice)) { $choice = "1" }

switch ($choice) {
    "1" { $StoragePath = "C:\openclaw-data" }
    "2" { $StoragePath = "D:\openclaw-data" }
    "3" { 
        $customPath = Read-Host "  请输入自定义路径"
        $StoragePath = $customPath
    }
    default { $StoragePath = "C:\openclaw-data" }
}

# 创建目录
$Directories = @(
    "$StoragePath\config",
    "$StoragePath\memory",
    "$StoragePath\logs"
)

foreach ($dir in $Directories) {
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
}

# 创建配置
Write-Host ""
Write-Host "[STEP 4] 创建精简版配置..." -ForegroundColor Yellow

# 创建openclaw目录链接
$OpenClawDir = "$env:USERPROFILE\.openclaw"
if (Test-Path $OpenClawDir) {
    if (-not (Test-Path "$OpenClawDir.backup")) {
        Rename-Item $OpenClawDir "$OpenClawDir.backup"
    }
}

# 使用junction链接
if (Test-Path $OpenClawDir) {
    Remove-Item $OpenClawDir -Force -Recurse -ErrorAction SilentlyContinue
}

# 在Windows上使用目录链接
$null = cmd /c "mklink /J `"$OpenClawDir`" `"$StoragePath`" 2>nul"

# 创建精简版配置
$ConfigContent = @"
{
  "agent": {
    "name": "Moltbot",
    "defaultModel": "claude-3-haiku-20240307",
    "fallbackModel": "gpt-4o-mini",
    "memoryEnabled": true,
    "maxContextTokens": 64000,
    "maxMemorySize": "2GB"
  },
  "system": {
    "autoStart": false,
    "logLevel": "warn",
    "dataDirectory": "$($StoragePath -replace '\\', '\\')",
    "maxLogSize": "50MB",
    "maxLogFiles": 3
  },
  "models": {
    "localEnabled": false,
    "ollamaEnabled": false,
    "remoteOnly": true
  },
  "performance": {
    "maxConcurrentRequests": 2,
    "requestTimeout": 30000,
    "cacheEnabled": true,
    "cacheSize": "256MB"
  },
  "security": {
    "sandboxEnabled": true,
    "approvalRequired": true,
    "autoApproveSafeCommands": false,
    "maxExecutionTime": 60
  },
  "_comment": "Celeron 6305RE优化配置 - 禁用所有本地模型，仅使用云端API"
}
"@

$ConfigContent | Out-File -FilePath "$StoragePath\config\settings.json" -Encoding UTF8
Write-Host "  ✅ 精简版配置已创建" -ForegroundColor Green

# 创建管理脚本
Write-Host ""
Write-Host "[STEP 5] 创建管理脚本..." -ForegroundColor Yellow

# PowerShell管理脚本
$ManagerScript = @"
# OpenClaw Windows 管理脚本 (Celeron优化版)
param(
    [Parameter(Mandatory=`$true)]
    [ValidateSet("start", "stop", "status", "logs", "backup", "configure")]
    [string]`$Action
)

`$StoragePath = "$StoragePath"

switch (`$Action) {
    "start" {
        Write-Host "🚀 启动 OpenClaw..." -ForegroundColor Cyan
        openclaw start
        Write-Host ""
        Write-Host "✅ OpenClaw已启动" -ForegroundColor Green
        Write-Host ""
        Write-Host "⚠️  提醒: 本设备仅支持云端API" -ForegroundColor Yellow
    }
    
    "stop" {
        Write-Host "🛑 停止 OpenClaw..." -ForegroundColor Cyan
        openclaw stop
        Write-Host "✅ OpenClaw已停止" -ForegroundColor Green
    }
    
    "status" {
        openclaw status
    }
    
    "logs" {
        Get-Content "$StoragePath\logs\*.log" -Tail 50 -Wait
    }
    
    "backup" {
        `$BackupDir = "`$StoragePath\backups"
        if (-not (Test-Path `$BackupDir)) {
            New-Item -ItemType Directory -Path `$BackupDir -Force | Out-Null
        }
        `$Date = Get-Date -Format "yyyyMMdd-HHmmss"
        `$BackupFile = "`$BackupDir\openclaw-backup-`$Date.zip"
        
        Write-Host "💾 创建备份..." -ForegroundColor Cyan
        Compress-Archive -Path "`$StoragePath\config", "`$StoragePath\memory" -DestinationPath `$BackupFile -Force
        Write-Host "✅ 备份完成: `$BackupFile" -ForegroundColor Green
    }
    
    "configure" {
        Write-Host "🔧 配置OpenClaw..." -ForegroundColor Cyan
        openclaw configure
    }
}
"@

$ManagerScript | Out-File -FilePath "$StoragePath\openclaw-manager.ps1" -Encoding UTF8

# 批处理快捷方式
$BatchScript = @"
@echo off
chcp 65001 > nul
powershell -ExecutionPolicy Bypass -File "$StoragePath\openclaw-manager.ps1" %*
"@

$BatchScript | Out-File -FilePath "$StoragePath\openclaw-manager.bat" -Encoding ASCII

# 创建启动任务
$TaskAction = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-ExecutionPolicy Bypass -WindowStyle Hidden -Command `"openclaw start`""
$TaskTrigger = New-ScheduledTaskTrigger -AtLogOn
$TaskSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
$TaskPrincipal = New-ScheduledTaskPrincipal -UserId "$env:USERNAME" -RunLevel Highest

$ExistingTask = Get-ScheduledTask -TaskName "openclaw-autostart" -ErrorAction SilentlyContinue
if ($ExistingTask) {
    Unregister-ScheduledTask -TaskName "openclaw-autostart" -Confirm:$false
}

Register-ScheduledTask -TaskName "openclaw-autostart" -Action $TaskAction -Trigger $TaskTrigger -Settings $TaskSettings -Principal $TaskPrincipal -Force | Out-Null

Write-Host "  ✅ 管理脚本和开机启动已配置" -ForegroundColor Green

# 创建使用说明
$GuideContent = @"
# OpenClaw Windows 精简版使用说明

## ⚠️ 重要提示

本版本专为 **Intel Celeron 6305RE** 优化：
- ✅ 禁用所有本地模型支持
- ✅ 仅支持云端API (OpenAI/Claude/Groq)
- ✅ 内存限制优化至2GB
- ✅ 并发请求限制为2个

## 🚀 快速开始

### 配置API密钥
```powershell
# 交互式配置
openclaw configure

# 或使用管理脚本
.\openclaw-manager.bat configure
```

支持的API提供商:
- **OpenAI**: GPT-4o-mini (推荐，便宜)
- **Anthropic**: Claude 3 Haiku (推荐，性价比高)
- **Groq**: Llama 3.1 (极速推理)

### 启动服务
```powershell
.\openclaw-manager.bat start
```

## 📚 管理命令

```powershell
# 启动
.\openclaw-manager.bat start

# 停止
.\openclaw-manager.bat stop

# 查看状态
.\openclaw-manager.bat status

# 查看日志
.\openclaw-manager.bat logs

# 备份数据
.\openclaw-manager.bat backup

# 配置
.\openclaw-manager.bat configure
```

## 🔧 推荐配置

### 模型选择
由于性能限制，推荐使用轻量级模型：

1. **OpenAI GPT-4o-mini**
   - 便宜且快速
   - 适合日常任务

2. **Claude 3 Haiku**
   - Anthropic最快模型
   - 性价比高

3. **Groq Llama 3.1 8B**
   - 极速推理
   - 本地延迟体验

### 不推荐 ❌
- GPT-4o (太贵，本设备不需要)
- Claude 3 Opus (太慢)
- 任何本地模型 (无法运行)

## 📊 资源占用

本配置资源限制：
- **内存**: 最大2GB
- **并发**: 最多2个请求
- **缓存**: 256MB
- **日志**: 50MB，最多3个文件

## 🆘 故障排查

### 问题1: 响应缓慢
**原因**: 可能使用了较重的模型
**解决**: 切换到GPT-4o-mini或Haiku

### 问题2: 内存不足
**原因**: 其他程序占用内存
**解决**: 
```powershell
# 关闭Windows搜索
Stop-Service -Name "WSearch"

# 检查内存
Get-Process | Sort-Object WorkingSet -Descending | Select-Object -First 10
```

### 问题3: API调用失败
**原因**: API密钥未配置或网络问题
**解决**: 
```powershell
openclaw configure
# 检查网络连接
Test-NetConnection -ComputerName api.openai.com -Port 443
```

## 📖 更多信息

- OpenClaw文档: https://openclawcn.com/docs/
- GitHub: https://github.com/openclaw/openclaw
- 配置文件: $StoragePath\config\settings.json

## ⚠️ 免责声明

**本设备性能有限** (Intel Celeron 6305RE):
- 仅适合轻量级AI应用
- 不适合大模型推理
- 不适合高并发场景
- 必须使用云端API
"@

$GuideContent | Out-File -FilePath "$StoragePath\使用说明.md" -Encoding UTF8

# 完成
Write-Host ""
Write-Host "═══════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "║         OpenClaw Windows 精简版安装完成! 🎉                  ║" -ForegroundColor Cyan
Write-Host "═══════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""
Write-Host "✅ OpenClaw精简版已成功部署" -ForegroundColor Green
Write-Host ""
Write-Host "📊 配置摘要:" -ForegroundColor Green
Write-Host "  • 设备: Windows 11 + Intel Celeron 6305RE"
Write-Host "  • 数据存储: $StoragePath"
Write-Host "  • 内存限制: 2GB"
Write-Host "  • 本地模型: ❌ 已禁用"
Write-Host "  • 云端API: ✅ 支持"
Write-Host ""
Write-Host "🚀 下一步:" -ForegroundColor Green
Write-Host "  1. 配置API密钥: .\openclaw-manager.bat configure"
Write-Host "  2. 启动服务:     .\openclaw-manager.bat start"
Write-Host "  3. 开始使用:     openclaw"
Write-Host ""
Write-Host "⚠️  重要提示:" -ForegroundColor Red
Write-Host "  • 本设备仅支持云端API，不支持本地模型!" -ForegroundColor Yellow
Write-Host "  • 推荐使用: GPT-4o-mini / Claude 3 Haiku" -ForegroundColor Yellow
Write-Host ""
Write-Host "📖 详细说明: $StoragePath\使用说明.md" -ForegroundColor Cyan
Write-Host ""

# 询问是否配置
$configureNow = Read-Host "是否立即配置API密钥? [Y/n]"
if ($configureNow -eq "" -or $configureNow -eq "Y" -or $configureNow -eq "y") {
    Write-Host ""
    Write-Host "正在打开配置向导..." -ForegroundColor Cyan
    openclaw configure
}

Write-Host ""
Write-Host "按任意键退出..."
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
