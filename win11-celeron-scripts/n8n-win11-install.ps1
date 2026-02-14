#Requires -RunAsAdministrator
<#
.SYNOPSIS
    n8n AI Starter Kit - Windows 11 安装脚本
.DESCRIPTION
    专为 Intel Celeron 6305RE + 16GB RAM 优化
    使用云端API，最小化本地资源占用
.NOTES
    需要管理员权限
    需要Docker Desktop
#>

$ErrorActionPreference = "Stop"

# 配置
$N8N_VERSION = "latest"
$POSTGRES_VERSION = "16-alpine"
$QDRANT_VERSION = "latest"

# 颜色函数
function Write-Info { param($Message) Write-Host "[INFO] $Message" -ForegroundColor Blue }
function Write-Success { param($Message) Write-Host "[SUCCESS] $Message" -ForegroundColor Green }
function Write-Warning { param($Message) Write-Host "[WARNING] $Message" -ForegroundColor Yellow }
function Write-Error { param($Message) Write-Host "[ERROR] $Message" -ForegroundColor Red }
function Write-Step { param($Step, $Message) Write-Host "[STEP $Step] $Message" -ForegroundColor Cyan }

Clear-Host
Write-Host @"
╔═══════════════════════════════════════════════════════════════╗
║   n8n AI Starter Kit - Windows 11 安装程序                    ║
║   适配: Intel Celeron 6305RE (低功耗优化版)                   ║
║   特点: 云端AI + 轻量级部署                                   ║
╚═══════════════════════════════════════════════════════════════╝
"@ -ForegroundColor Cyan

Write-Host ""

# Step 1: 检查前置条件
Write-Step "1" "检查系统环境..."

# 检查Docker
$dockerInstalled = Test-Path "C:\Program Files\Docker\Docker\Docker Desktop.exe"
if (-not $dockerInstalled) {
    Write-Error "Docker Desktop未安装"
    Write-Info "请先运行: .\install-prerequisites.ps1"
    exit 1
}

# 检查Docker是否运行
try {
    $dockerInfo = docker info 2>$null
    if (-not $?) {
        Write-Error "Docker Desktop未运行"
        Write-Info "请先启动Docker Desktop"
        exit 1
    }
} catch {
    Write-Error "Docker Desktop未运行"
    Write-Info "请先启动Docker Desktop"
    exit 1
}

Write-Success "Docker已就绪"

# Step 2: 选择存储位置
Write-Step "2" "配置数据存储位置..."

Write-Info "请选择数据存储位置:"
Write-Host ""
Write-Host "  [1] C:\n8n-data (默认，系统盘)"
Write-Host "  [2] D:\n8n-data (如果有D盘)"
Write-Host "  [3] 自定义路径"
Write-Host ""

$choice = Read-Host "请选择 [1]"
if ([string]::IsNullOrEmpty($choice)) { $choice = "1" }

switch ($choice) {
    "1" { $StoragePath = "C:\n8n-data" }
    "2" { $StoragePath = "D:\n8n-data" }
    "3" { 
        $customPath = Read-Host "请输入自定义路径"
        $StoragePath = $customPath
    }
    default { $StoragePath = "C:\n8n-data" }
}

# 创建目录
$Directories = @(
    "$StoragePath\n8n",
    "$StoragePath\postgres",
    "$StoragePath\qdrant",
    "$StoragePath\backups"
)

foreach ($dir in $Directories) {
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
}

Write-Success "存储路径配置完成: $StoragePath"

# Step 3: 创建Docker Compose配置
Write-Step "3" "创建Docker Compose配置..."

$DockerDir = "$StoragePath\docker"
if (-not (Test-Path $DockerDir)) {
    New-Item -ItemType Directory -Path $DockerDir -Force | Out-Null
}

# Docker Compose内容 (针对Celeron优化)
$DockerCompose = @"
version: '3.8'

services:
  n8n:
    image: n8nio/n8n:$N8N_VERSION
    container_name: n8n
    restart: unless-stopped
    ports:
      - "5678:5678"
    environment:
      - N8N_BASIC_AUTH_ACTIVE=true
      - N8N_BASIC_AUTH_USER=admin
      - N8N_BASIC_AUTH_PASSWORD=n8npassword
      - N8N_HOST=localhost
      - N8N_PORT=5678
      - N8N_PROTOCOL=http
      - NODE_ENV=production
      - WEBHOOK_URL=http://localhost:5678/
      - GENERIC_TIMEZONE=Asia/Shanghai
      # 性能优化 - Celeron适配
      - N8N_AI_ENABLED=true
      - EXECUTIONS_MODE=regular
      - EXECUTIONS_DATA_SAVE_ON_ERROR=all
      - EXECUTIONS_DATA_SAVE_ON_SUCCESS=all
      - DB_TYPE=postgresdb
      - DB_POSTGRESDB_HOST=postgres
      - DB_POSTGRESDB_PORT=5432
      - DB_POSTGRESDB_DATABASE=n8n
      - DB_POSTGRESDB_USER=n8n
      - DB_POSTGRESDB_PASSWORD=n8npassword
      # 内存限制
      - NODE_OPTIONS=--max-old-space-size=1024
    volumes:
      - ${StoragePath}\n8n:/home/node/.n8n
    depends_on:
      - postgres
    networks:
      - n8n-network
    deploy:
      resources:
        limits:
          memory: 1.5G
          cpus: '1.5'
        reservations:
          memory: 512M
          cpus: '0.5'

  postgres:
    image: postgres:$POSTGRES_VERSION
    container_name: n8n-postgres
    restart: unless-stopped
    environment:
      - POSTGRES_USER=n8n
      - POSTGRES_PASSWORD=n8npassword
      - POSTGRES_DB=n8n
    volumes:
      - ${StoragePath}\postgres:/var/lib/postgresql/data
    networks:
      - n8n-network
    deploy:
      resources:
        limits:
          memory: 512M
          cpus: '0.5'

  qdrant:
    image: qdrant/qdrant:$QDRANT_VERSION
    container_name: n8n-qdrant
    restart: unless-stopped
    ports:
      - "6333:6333"
    volumes:
      - ${StoragePath}\qdrant:/qdrant/storage
    networks:
      - n8n-network
    deploy:
      resources:
        limits:
          memory: 512M
          cpus: '0.5'

networks:
  n8n-network:
    driver: bridge
"@

$DockerCompose | Out-File -FilePath "$DockerDir\docker-compose.yml" -Encoding UTF8
Write-Success "Docker Compose配置已创建"

# Step 4: 创建环境文件
Write-Step "4" "创建环境配置文件..."

$EnvContent = @"
# n8n AI Starter Kit - Windows 11 配置
# 适配: Intel Celeron 6305RE (低功耗版)

# 存储路径
N8N_STORAGE=$StoragePath

# 认证信息 (请务必修改密码!)
N8N_BASIC_AUTH_USER=admin
N8N_BASIC_AUTH_PASSWORD=ChangeThisPassword123!

# 时区
TZ=Asia/Shanghai
GENERIC_TIMEZONE=Asia/Shanghai

# AI 配置 - 使用云端API (推荐)
# OpenAI API Key
# OPENAI_API_KEY=sk-...

# Anthropic API Key (推荐Claude 3 Haiku)
# ANTHROPIC_API_KEY=sk-ant-...

# Groq API Key (极速推理)
# GROQ_API_KEY=gsk_...

# 数据库配置
POSTGRES_USER=n8n
POSTGRES_PASSWORD=ChangeThisPassword123!
POSTGRES_DB=n8n

# 性能调优 (Celeron 6305RE适配)
NODE_OPTIONS=--max-old-space-size=1024

# 警告: 本设备性能有限，请勿尝试本地模型!
# 所有AI功能请使用云端API
"@

$EnvContent | Out-File -FilePath "$DockerDir\.env" -Encoding UTF8
Write-Success "环境配置文件已创建"
Write-Warning "请务必修改默认密码: $DockerDir\.env"

# Step 5: 创建管理脚本
Write-Step "5" "创建管理脚本..."

# PowerShell管理脚本
$ManagerScript = @"
# n8n AI Starter Kit - Windows 管理脚本
param(
    [Parameter(Mandatory=`$true)]
    [ValidateSet("start", "stop", "restart", "status", "logs", "update", "backup")]
    [string]`$Action
)

`$DockerDir = "$DockerDir"
`$StoragePath = "$StoragePath"

switch (`$Action) {
    "start" {
        Write-Host "🚀 启动 n8n AI Starter Kit..." -ForegroundColor Cyan
        Set-Location `$DockerDir
        docker-compose up -d
        Write-Host ""
        Write-Host "✅ 服务已启动!" -ForegroundColor Green
        Write-Host ""
        Write-Host "📱 访问地址:" -ForegroundColor Yellow
        Write-Host "  • n8n Web UI:       http://localhost:5678"
        Write-Host "  • Qdrant Dashboard: http://localhost:6333/dashboard"
        Write-Host ""
        Write-Host "🔑 默认登录:" -ForegroundColor Yellow
        Write-Host "  用户名: admin"
        Write-Host "  密码:   (见 .env 文件)"
        Write-Host ""
        Write-Host "⚠️  提示: 本设备使用Celeron处理器，请使用云端API" -ForegroundColor Red
    }
    
    "stop" {
        Write-Host "🛑 停止 n8n AI Starter Kit..." -ForegroundColor Cyan
        Set-Location `$DockerDir
        docker-compose down
        Write-Host "✅ 服务已停止" -ForegroundColor Green
    }
    
    "restart" {
        Write-Host "🔄 重启 n8n AI Starter Kit..." -ForegroundColor Cyan
        Set-Location `$DockerDir
        docker-compose restart
        Write-Host "✅ 服务已重启" -ForegroundColor Green
    }
    
    "status" {
        Write-Host "📊 服务状态:" -ForegroundColor Cyan
        Set-Location `$DockerDir
        docker-compose ps
    }
    
    "logs" {
        Write-Host "📜 查看日志 (按 Ctrl+C 退出)..." -ForegroundColor Cyan
        Set-Location `$DockerDir
        docker-compose logs -f
    }
    
    "update" {
        Write-Host "⬆️  更新 n8n..." -ForegroundColor Cyan
        Set-Location `$DockerDir
        docker-compose pull
        docker-compose up -d
        Write-Host "✅ 更新完成" -ForegroundColor Green
    }
    
    "backup" {
        `$BackupDir = "`$StoragePath\backups"
        if (-not (Test-Path `$BackupDir)) {
            New-Item -ItemType Directory -Path `$BackupDir -Force | Out-Null
        }
        `$Date = Get-Date -Format "yyyyMMdd-HHmmss"
        `$BackupFile = "`$BackupDir\n8n-backup-`$Date.zip"
        
        Write-Host "💾 创建备份..." -ForegroundColor Cyan
        Set-Location `$DockerDir
        docker-compose stop
        
        # 使用PowerShell压缩
        Compress-Archive -Path "`$StoragePath\n8n", "`$StoragePath\postgres" -DestinationPath `$BackupFile -Force
        
        docker-compose start
        Write-Host "✅ 备份完成: `$BackupFile" -ForegroundColor Green
    }
}
"@

$ManagerScript | Out-File -FilePath "$DockerDir\n8n-manager.ps1" -Encoding UTF8
Write-Success "管理脚本已创建"

# 创建快捷方式批处理文件
$BatchScript = @"
@echo off
chcp 65001 > nul
powershell -ExecutionPolicy Bypass -File "$DockerDir\n8n-manager.ps1" %*
"@

$BatchScript | Out-File -FilePath "$DockerDir\n8n-manager.bat" -Encoding ASCII
Write-Success "批处理快捷方式已创建"

# Step 6: 创建启动任务计划
Write-Step "6" "配置开机自启动..."

$TaskAction = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-ExecutionPolicy Bypass -File `"$DockerDir\n8n-manager.ps1`" start"
$TaskTrigger = New-ScheduledTaskTrigger -AtStartup
$TaskSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable
$TaskPrincipal = New-ScheduledTaskPrincipal -UserId "$env:USERNAME" -RunLevel Highest

# 检查任务是否已存在
$ExistingTask = Get-ScheduledTask -TaskName "n8n-autostart" -ErrorAction SilentlyContinue
if ($ExistingTask) {
    Unregister-ScheduledTask -TaskName "n8n-autostart" -Confirm:$false
}

Register-ScheduledTask -TaskName "n8n-autostart" -Action $TaskAction -Trigger $TaskTrigger -Settings $TaskSettings -Principal $TaskPrincipal -Force | Out-Null
Write-Success "开机自启动已配置"

# Step 7: 创建使用说明
Write-Step "7" "创建使用说明..."

$GuideContent = @"
# n8n AI Starter Kit - 使用指南

## 🚀 快速开始

### 启动服务
```powershell
# 方式1: PowerShell
.\n8n-manager.ps1 start

# 方式2: 批处理
.\n8n-manager.bat start
```

### 访问界面
打开浏览器访问: http://localhost:5678

默认登录:
- 用户名: admin
- 密码: (见 .env 文件，首次使用请修改)

## 📚 常用命令

```powershell
# 查看状态
.\n8n-manager.ps1 status

# 查看日志
.\n8n-manager.ps1 logs

# 停止服务
.\n8n-manager.ps1 stop

# 重启服务
.\n8n-manager.ps1 restart

# 更新版本
.\n8n-manager.ps1 update

# 备份数据
.\n8n-manager.ps1 backup
```

## 🤖 配置AI功能

### 1. 获取API密钥 (必须)

由于本设备性能有限(Celeron 6305RE)，**必须使用云端API**。

推荐选择:
- **OpenAI**: https://platform.openai.com (GPT-4o-mini，便宜)
- **Anthropic**: https://console.anthropic.com (Claude 3 Haiku)
- **Groq**: https://console.groq.com (极速，Llama 3.1)

### 2. 配置n8n

1. 打开 http://localhost:5678
2. 进入 Settings → Credentials
3. 添加你的API密钥
4. 在工作流中使用AI节点

### 3. 创建工作流示例

**简单的AI对话工作流:**
```
Webhook → AI Agent (OpenAI) → Respond to Webhook
```

**带记忆的对话:**
```
Webhook → Window Buffer Memory → AI Agent → Respond
```

## 💡 针对Celeron的优化建议

### 1. 永远不要做的事 ❌
- 不要尝试本地Ollama模型
- 不要运行大参数模型(>7B)
- 不要同时运行多个重任务

### 2. 推荐做法 ✅
- 使用云端API (OpenAI/Claude/Groq)
- 限制并发执行数 (Settings → Executions)
- 定期清理执行历史
- 使用简单的Prompt

### 3. 性能监控

```powershell
# 查看Docker资源使用
docker stats

# 查看系统资源
Get-Process | Sort-Object WorkingSet -Descending | Select-Object -First 10
```

## 🔧 故障排查

### 问题1: 启动失败
```powershell
# 检查日志
docker-compose logs

# 检查端口占用
Get-NetTCPConnection -LocalPort 5678
```

### 问题2: 内存不足
```powershell
# 检查内存
Get-CimInstance Win32_OperatingSystem | Select-Object FreePhysicalMemory

# 关闭不必要的服务
Stop-Service -Name "WSearch"
```

### 问题3: 响应缓慢
- 检查是否使用了云端API
- 检查网络连接
- 降低工作流复杂度

## 📊 资源占用

本配置专为Celeron 6305RE优化:

| 服务 | 内存限制 | CPU限制 |
|------|----------|---------|
| n8n | 1.5GB | 1.5核 |
| PostgreSQL | 512MB | 0.5核 |
| Qdrant | 512MB | 0.5核 |
| **总计** | **~2.5GB** | **2.5核** |

## 📖 学习资源

- n8n官方文档: https://docs.n8n.io/
- AI工作流指南: https://docs.n8n.io/integrations/builtin/cluster-nodes/root-nodes/
- 工作流示例: https://n8n.io/workflows/

## ⚠️ 重要提醒

**本设备性能有限**:
- 处理器: Intel Celeron 6305RE (2核2线程，1.8GHz)
- 可用内存: ~8GB
- **仅适合轻量级AI应用**
- **必须使用云端API**

## 🆘 获取帮助

- GitHub: https://github.com/n8n-io/n8n
- 社区论坛: https://community.n8n.io/
- Discord: https://discord.gg/n8n

---

配置文件路径: $DockerDir
数据存储路径: $StoragePath
"@

$GuideContent | Out-File -FilePath "$DockerDir\使用说明.md" -Encoding UTF8
Write-Success "使用说明已创建"

# Step 8: 完成
Write-Step "8" "安装完成!"

Write-Host ""
Write-Host "═══════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "║              n8n AI Starter Kit 安装完成! 🎉                  ║" -ForegroundColor Cyan
Write-Host "═══════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""
Write-Success "✅ 轻量级n8n已成功部署到您的Windows 11设备"
Write-Host ""
Write-Host "📊 部署摘要:" -ForegroundColor Green
Write-Host "  • 设备: Windows 11 + Intel Celeron 6305RE"
Write-Host "  • 数据存储: $StoragePath"
Write-Host "  • 内存限制: 2.5GB (针对低功耗优化)"
Write-Host "  • 包含组件: n8n + PostgreSQL + Qdrant"
Write-Host ""
Write-Host "🚀 快速开始:" -ForegroundColor Green
Write-Host "  1. 启动服务: $DockerDir\n8n-manager.bat start"
Write-Host "  2. 访问地址: http://localhost:5678"
Write-Host "  3. 配置AI:   添加云端API密钥 (OpenAI/Claude/Groq)"
Write-Host ""
Write-Host "📚 管理命令:" -ForegroundColor Green
Write-Host "  • n8n-manager.bat start    # 启动"
Write-Host "  • n8n-manager.bat stop     # 停止"
Write-Host "  • n8n-manager.bat status   # 状态"
Write-Host "  • n8n-manager.bat logs     # 日志"
Write-Host "  • n8n-manager.bat backup   # 备份"
Write-Host ""
Write-Host "⚠️  重要提示:" -ForegroundColor Red
Write-Host "  • 本设备性能有限，请勿尝试本地模型!" -ForegroundColor Yellow
Write-Host "  • 必须使用云端API (OpenAI/Claude/Groq)" -ForegroundColor Yellow
Write-Host "  • 首次使用请修改默认密码: $DockerDir\.env" -ForegroundColor Yellow
Write-Host ""
Write-Host "📖 详细说明: $DockerDir\使用说明.md" -ForegroundColor Cyan
Write-Host ""

# 询问是否立即启动
$startNow = Read-Host "是否立即启动n8n? [Y/n]"
if ($startNow -eq "" -or $startNow -eq "Y" -or $startNow -eq "y") {
    Write-Host ""
    Write-Host "正在启动n8n..." -ForegroundColor Cyan
    Set-Location $DockerDir
    docker-compose up -d
    
    Write-Host ""
    Write-Host "⏳ 等待服务启动..." -ForegroundColor Yellow
    Start-Sleep -Seconds 10
    
    Write-Host ""
    Write-Success "✅ n8n已启动!"
    Write-Host ""
    Write-Host "🌐 访问地址: http://localhost:5678" -ForegroundColor Green
    Write-Host ""
    
    # 尝试打开浏览器
    Start-Process "http://localhost:5678"
}

Write-Host ""
Write-Host "按任意键退出..."
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
