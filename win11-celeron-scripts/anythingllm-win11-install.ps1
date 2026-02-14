#Requires -RunAsAdministrator
<#
.SYNOPSIS
    AnythingLLM Windows 11 安装脚本
.DESCRIPTION
    专为 Intel Celeron 6305RE 优化
    使用云端AI服务，最小化本地资源占用
.NOTES
    需要管理员权限
#>

$ErrorActionPreference = "Stop"

Write-Host @"
╔═══════════════════════════════════════════════════════════════╗
║   AnythingLLM Windows 11 安装程序                             ║
║   适配: Intel Celeron 6305RE (云端AI版)                       ║
║   特点: 轻量级知识库，不使用本地模型                          ║
╚═══════════════════════════════════════════════════════════════╝
"@ -ForegroundColor Cyan

Write-Host ""
Write-Host "⚠️  说明:" -ForegroundColor Yellow
Write-Host "  本版本配置为使用云端AI服务" -ForegroundColor Cyan
Write-Host "  适合Celeron 6305RE低功耗设备" -ForegroundColor Cyan
Write-Host ""

# Step 1: 检查系统
Write-Host "[STEP 1] 检查系统环境..." -ForegroundColor Yellow

$processor = Get-CimInstance CIM_Processor
$os = Get-CimInstance CIM_OperatingSystem

Write-Host "  处理器: $($processor.Name)" -ForegroundColor Gray
Write-Host "  内存: $([math]::Round($os.TotalVisibleMemorySize/1MB, 2)) GB" -ForegroundColor Gray
Write-Host "  系统: $($os.Caption)" -ForegroundColor Gray

# Step 2: 选择安装方式
Write-Host ""
Write-Host "[STEP 2] 选择安装方式..." -ForegroundColor Yellow

Write-Host "  请选择安装方式:" -ForegroundColor Blue
Write-Host "    [1] Docker版 (推荐，功能完整)"
Write-Host "    [2] Desktop版 (轻量级，仅GUI)"
Write-Host ""

$installChoice = Read-Host "  请选择 [1]"
if ([string]::IsNullOrEmpty($installChoice)) { $installChoice = "1" }

# Step 3: 配置存储路径
Write-Host ""
Write-Host "[STEP 3] 配置数据存储位置..." -ForegroundColor Yellow

Write-Host "  请选择数据存储位置:" -ForegroundColor Blue
Write-Host "    [1] C:\anythingllm-data (默认)"
Write-Host "    [2] D:\anythingllm-data (如果有D盘)"
Write-Host ""

$pathChoice = Read-Host "  请选择 [1]"
if ([string]::IsNullOrEmpty($pathChoice)) { $pathChoice = "1" }

switch ($pathChoice) {
    "1" { $StoragePath = "C:\anythingllm-data" }
    "2" { $StoragePath = "D:\anythingllm-data" }
    default { $StoragePath = "C:\anythingllm-data" }
}

# 创建目录
$Directories = @(
    "$StoragePath\documents",
    "$StoragePath\vectors",
    "$StoragePath\backups"
)

foreach ($dir in $Directories) {
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
}

Write-Host "  ✅ 存储路径配置完成: $StoragePath" -ForegroundColor Green

if ($installChoice -eq "1") {
    # Docker版安装
    Write-Host ""
    Write-Host "[STEP 4] Docker版安装..." -ForegroundColor Yellow
    
    # 检查Docker
    $dockerInstalled = Test-Path "C:\Program Files\Docker\Docker\Docker Desktop.exe"
    if (-not $dockerInstalled) {
        Write-Host "  ❌ Docker Desktop未安装" -ForegroundColor Red
        Write-Host "  请先安装Docker Desktop或使用Desktop版" -ForegroundColor Yellow
        exit 1
    }
    
    # 检查Docker运行
    try {
        $dockerInfo = docker info 2>$null
        if (-not $?) {
            Write-Host "  ❌ Docker Desktop未运行" -ForegroundColor Red
            Write-Host "  请先启动Docker Desktop" -ForegroundColor Yellow
            exit 1
        }
    } catch {
        Write-Host "  ❌ Docker Desktop未运行" -ForegroundColor Red
        exit 1
    }
    
    Write-Host "  ✅ Docker已就绪" -ForegroundColor Green
    
    # 创建Docker Compose
    Write-Host "  正在创建Docker配置..." -ForegroundColor Blue
    
    $DockerDir = "$StoragePath\docker"
    if (-not (Test-Path $DockerDir)) {
        New-Item -ItemType Directory -Path $DockerDir -Force | Out-Null
    }
    
    $DockerCompose = @"
version: '3.8'

services:
  anything-llm:
    image: mintplexlabs/anythingllm:master
    container_name: anythingllm
    restart: unless-stopped
    ports:
      - "3001:3001"
    environment:
      - STORAGE_DIR=/app/server/storage
      - VECTOR_DB=lancedb
      - LANCEDB_PATH=/app/server/storage/lancedb
      - JWT_SECRET=$(-join ((65..90) + (97..122) | Get-Random -Count 32 | ForEach-Object {[char]$_}))
      - ENABLE_HTTPS=false
      # Celeron优化 - 使用云端嵌入
      - EMBEDDING_ENGINE=openai
      - EMBEDDING_MODEL=text-embedding-3-small
      # LLM使用云端
      - LLM_PROVIDER=openai
      - AI_MODEL_PREF=gpt-4o-mini
    volumes:
      - ${StoragePath}/documents:/app/server/storage/documents
      - ${StoragePath}/vectors:/app/server/storage/lancedb
      - ${StoragePath}/env:/app/server/storage/.env
    networks:
      - anythingllm-network
    deploy:
      resources:
        limits:
          memory: 1.5G
          cpus: '1.5'
        reservations:
          memory: 512M
          cpus: '0.5'

networks:
  anythingllm-network:
    driver: bridge
"@

    $DockerCompose | Out-File -FilePath "$DockerDir\docker-compose.yml" -Encoding UTF8
    
    # 创建环境文件
    $EnvContent = @"
# AnythingLLM 环境配置
# 适配: Intel Celeron 6305RE

# 存储路径
STORAGE_PATH=$StoragePath

# 服务器配置
SERVER_PORT=3001

# AI提供商配置 (使用云端API)
LLM_PROVIDER=openai
OPEN_AI_KEY=your-openai-key-here
AI_MODEL_PREF=gpt-4o-mini

# 嵌入模型配置 (使用云端)
EMBEDDING_ENGINE=openai
EMBEDDING_MODEL=text-embedding-3-small
OPEN_AI_KEY=your-openai-key-here

# 向量数据库
VECTOR_DB=lancedb

# 禁用本地模型 (Celeron性能不足)
CACHE_VECTORS=true
"@

    $EnvContent | Out-File -FilePath "$DockerDir\.env" -Encoding UTF8
    
    # 创建管理脚本
    $ManagerScript = @"
param(
    [Parameter(Mandatory=`$true)]
    [ValidateSet("start", "stop", "restart", "status", "logs", "update", "backup")]
    [string]`$Action
)

`$DockerDir = "$DockerDir"
`$StoragePath = "$StoragePath"

switch (`$Action) {
    "start" {
        Write-Host "🚀 启动 AnythingLLM..." -ForegroundColor Cyan
        Set-Location `$DockerDir
        docker-compose up -d
        Write-Host ""
        Write-Host "✅ 服务已启动!" -ForegroundColor Green
        Write-Host ""
        Write-Host "📱 访问地址: http://localhost:3001" -ForegroundColor Yellow
        Write-Host ""
        Write-Host "⚠️  提醒: 首次使用请配置OpenAI API密钥" -ForegroundColor Yellow
    }
    "stop" {
        Write-Host "🛑 停止 AnythingLLM..." -ForegroundColor Cyan
        Set-Location `$DockerDir
        docker-compose down
        Write-Host "✅ 服务已停止" -ForegroundColor Green
    }
    "restart" {
        Write-Host "🔄 重启 AnythingLLM..." -ForegroundColor Cyan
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
        Write-Host "📜 查看日志..." -ForegroundColor Cyan
        Set-Location `$DockerDir
        docker-compose logs -f
    }
    "update" {
        Write-Host "⬆️  更新 AnythingLLM..." -ForegroundColor Cyan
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
        `$BackupFile = "`$BackupDir\anythingllm-backup-`$Date.zip"
        
        Write-Host "💾 创建备份..." -ForegroundColor Cyan
        Set-Location `$DockerDir
        docker-compose stop
        Compress-Archive -Path "`$StoragePath\documents", "`$StoragePath\vectors" -DestinationPath `$BackupFile -Force
        docker-compose start
        Write-Host "✅ 备份完成: `$BackupFile" -ForegroundColor Green
    }
}
"@

    $ManagerScript | Out-File -FilePath "$DockerDir\anythingllm-manager.ps1" -Encoding UTF8
    
    # 批处理快捷方式
    $BatchScript = @"
@echo off
chcp 65001 > nul
powershell -ExecutionPolicy Bypass -File "$DockerDir\anythingllm-manager.ps1" %*
"@

    $BatchScript | Out-File -FilePath "$DockerDir\anythingllm-manager.bat" -Encoding ASCII
    
    # 创建开机启动任务
    $TaskAction = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-ExecutionPolicy Bypass -File `"$DockerDir\anythingllm-manager.ps1`" start"
    $TaskTrigger = New-ScheduledTaskTrigger -AtStartup
    $TaskSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
    $TaskPrincipal = New-ScheduledTaskPrincipal -UserId "$env:USERNAME" -RunLevel Highest
    
    $ExistingTask = Get-ScheduledTask -TaskName "anythingllm-autostart" -ErrorAction SilentlyContinue
    if ($ExistingTask) {
        Unregister-ScheduledTask -TaskName "anythingllm-autostart" -Confirm:$false
    }
    
    Register-ScheduledTask -TaskName "anythingllm-autostart" -Action $TaskAction -Trigger $TaskTrigger -Settings $TaskSettings -Principal $TaskPrincipal -Force | Out-Null
    
    Write-Host "  ✅ Docker配置和管理脚本已创建" -ForegroundColor Green
    
    # Desktop版安装
} else {
    Write-Host ""
    Write-Host "[STEP 4] Desktop版安装..." -ForegroundColor Yellow
    
    # 下载AnythingLLM Desktop
    Write-Host "  正在下载AnythingLLM Desktop..." -ForegroundColor Blue
    
    $DownloadUrl = "https://s3.us-west-1.amazonaws.com/public.useanything.com/latest/AnythingLLMDesktop.exe"
    $Installer = "$env:TEMP\AnythingLLM-Setup.exe"
    
    try {
        Invoke-WebRequest -Uri $DownloadUrl -OutFile $Installer -UseBasicParsing
        Write-Host "  ✅ 下载完成" -ForegroundColor Green
        
        Write-Host "  正在安装..." -ForegroundColor Blue
        Start-Process -FilePath $Installer -ArgumentList "/S" -Wait
        Write-Host "  ✅ 安装完成" -ForegroundColor Green
        
        # 创建配置目录链接
        $AppDataPath = "$env:APPDATA\anythingllm-desktop"
        if (Test-Path $AppDataPath) {
            if (-not (Test-Path "$StoragePath\appdata")) {
                Move-Item $AppDataPath "$StoragePath\appdata"
            }
            cmd /c "mklink /J `"$AppDataPath`" `"$StoragePath\appdata`" 2>nul"
        }
        
    } catch {
        Write-Host "  ❌ 下载或安装失败" -ForegroundColor Red
        Write-Host "  请手动下载安装: https://anythingllm.com/download" -ForegroundColor Yellow
    }
}

# Step 5: 创建使用说明
Write-Host ""
Write-Host "[STEP 5] 创建使用说明..." -ForegroundColor Yellow

$GuideContent = @"
# AnythingLLM Windows 使用指南

## 🚀 快速开始

$(if ($installChoice -eq "1") {@"
### Docker版启动
```powershell
# 启动服务
$DockerDir\anythingllm-manager.bat start

# 访问
http://localhost:3001
```
"@} else {@"
### Desktop版启动
1. 从开始菜单打开 AnythingLLM
2. 或使用桌面快捷方式
```
"@})

## 📚 管理命令

$(if ($installChoice -eq "1") {@"
```powershell
# Docker版管理
$DockerDir\anythingllm-manager.bat start    # 启动
$DockerDir\anythingllm-manager.bat stop     # 停止
$DockerDir\anythingllm-manager.bat status   # 状态
$DockerDir\anythingllm-manager.bat logs     # 日志
$DockerDir\anythingllm-manager.bat backup   # 备份
```
"@} else {@"
Desktop版通过应用程序界面管理
"@})

## 🔧 配置AI服务

由于本设备性能有限 (Intel Celeron 6305RE)，**必须使用云端AI服务**。

### 1. 获取API密钥

推荐选择 (按性价比排序):
1. **OpenAI** - GPT-4o-mini + text-embedding-3-small
2. **Groq** - 极速推理
3. **Anthropic** - Claude 3 Haiku

### 2. 配置步骤

1. 打开 AnythingLLM 界面
2. 点击左下角设置图标
3. 选择 **LLM Preference**
4. 选择提供商 (OpenAI推荐)
5. 输入API密钥
6. 选择模型: **gpt-4o-mini** (轻量且便宜)
7. 保存设置

### 3. 配置嵌入模型

1. 进入 **Embedder Preference**
2. 选择 **OpenAI**
3. 模型选择: **text-embedding-3-small**
4. 输入相同的API密钥

## 💡 使用技巧

### 创建工作区
1. 点击 "+ New Workspace"
2. 输入名称 (如: "我的知识库")
3. 选择AI模型

### 上传文档
1. 进入工作区
2. 点击 "Upload"
3. 支持: PDF, Word, TXT, Markdown
4. 自动处理并向量化

### 开始对话
1. 选择工作区
2. 在聊天框输入问题
3. AI基于文档内容回答

## ⚠️ 重要提示

**本设备性能限制**:
- 处理器: Intel Celeron 6305RE (2核2线程)
- 可用内存: ~8GB
- **仅支持云端AI服务**
- **不支持本地模型**

**推荐配置**:
- LLM: GPT-4o-mini 或 Claude 3 Haiku
- 嵌入: text-embedding-3-small
- 并发: 单用户访问

## 🆘 故障排查

### 问题1: 文档处理缓慢
**原因**: 文档太大或太多
**解决**: 
- 分批上传
- 压缩PDF
- 只上传必要部分

### 问题2: AI响应缓慢
**原因**: 使用了较重的模型或网络问题
**解决**:
- 切换到GPT-4o-mini
- 检查网络连接
- 减少上下文长度

### 问题3: 内存不足
**原因**: 系统内存不足
**解决**:
```powershell
# 关闭Windows搜索
Stop-Service -Name "WSearch"

# 关闭视觉效果
SystemPropertiesPerformance
# 选择"调整为最佳性能"
```

## 📖 更多信息

- 官方文档: https://docs.anythingllm.com/
- GitHub: https://github.com/Mintplex-Labs/anything-llm
- 数据存储: $StoragePath
"@

$GuideContent | Out-File -FilePath "$StoragePath\使用说明.md" -Encoding UTF8
Write-Host "  ✅ 使用说明已创建" -ForegroundColor Green

# 完成
Write-Host ""
Write-Host "═══════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "║        AnythingLLM Windows 安装完成! 🎉                     ║" -ForegroundColor Cyan
Write-Host "═══════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""
Write-Host "✅ AnythingLLM已成功部署" -ForegroundColor Green
Write-Host ""
Write-Host "📊 配置摘要:" -ForegroundColor Green
Write-Host "  • 设备: Windows 11 + Intel Celeron 6305RE"
Write-Host "  • 版本: $(if($installChoice -eq '1'){'Docker版'}else{'Desktop版'})"
Write-Host "  • 数据存储: $StoragePath"
Write-Host "  • AI服务: 云端API (OpenAI/Groq)"
Write-Host "  • 本地模型: ❌ 不支持"
Write-Host ""

if ($installChoice -eq "1") {
    Write-Host "🚀 快速开始:" -ForegroundColor Green
    Write-Host "  1. 启动服务: $DockerDir\anythingllm-manager.bat start"
    Write-Host "  2. 访问地址: http://localhost:3001"
    Write-Host "  3. 配置OpenAI API密钥"
    Write-Host "  4. 创建工作区并上传文档"
} else {
    Write-Host "🚀 快速开始:" -ForegroundColor Green
    Write-Host "  1. 从开始菜单打开AnythingLLM"
    Write-Host "  2. 配置OpenAI API密钥"
    Write-Host "  3. 创建工作区并上传文档"
}

Write-Host ""
Write-Host "⚠️  重要提示:" -ForegroundColor Red
Write-Host "  • 本设备仅支持云端AI服务!" -ForegroundColor Yellow
Write-Host "  • 推荐: GPT-4o-mini / text-embedding-3-small" -ForegroundColor Yellow
Write-Host "  • 请勿尝试本地模型，性能不足!" -ForegroundColor Yellow
Write-Host ""
Write-Host "📖 详细说明: $StoragePath\使用说明.md" -ForegroundColor Cyan
Write-Host ""

# 询问是否启动
if ($installChoice -eq "1") {
    $startNow = Read-Host "是否立即启动? [Y/n]"
    if ($startNow -eq "" -or $startNow -eq "Y" -or $startNow -eq "y") {
        Write-Host ""
        Write-Host "正在启动AnythingLLM..." -ForegroundColor Cyan
        Set-Location $DockerDir
        docker-compose up -d
        
        Start-Sleep -Seconds 10
        
        Write-Host ""
        Write-Host "✅ 已启动!" -ForegroundColor Green
        Write-Host "🌐 访问地址: http://localhost:3001" -ForegroundColor Green
        Write-Host ""
        
        Start-Process "http://localhost:3001"
    }
}

Write-Host ""
Write-Host "按任意键退出..."
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
