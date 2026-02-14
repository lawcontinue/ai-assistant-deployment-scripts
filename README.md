# AI助手部署脚本合集

这个仓库包含了在不同平台上部署AI助手的脚本和工具，包括Mac Mini M4和Windows 11 Celeron平台。

## 项目结构

```
├── macminim4/                    # Mac Mini M4部署脚本
│   ├── README-OpenClaw-M4.md    # OpenClaw部署指南
│   ├── README-方案大全.md       # 方案大全文档
│   ├── anythingllm-ollama-deploy.sh    # AnythingLLM部署脚本
│   ├── n8n-ai-starter-deploy.sh        # n8n AI工作流部署
│   ├── openclaw-deploy-m4.sh           # OpenClaw主部署脚本
│   ├── openclaw-docker-setup.sh        # Docker环境设置
│   ├── config-example.json             # 配置文件示例
│   └── 各种文档和指南文件
│
└── win11-celeron-scripts/       # Windows 11 Celeron部署脚本
    ├── README.md                # Windows部署指南
    ├── anythingllm-win11-install.ps1    # AnythingLLM Windows安装
    ├── n8n-win11-install.ps1           # n8n Windows安装
    ├── openclaw-win11-lite.ps1         # OpenClaw轻量版安装
    ├── install-prerequisites.ps1       # 系统依赖安装
    ├── check-system.ps1                # 系统检查脚本
    ├── optimize-windows.ps1            # Windows优化脚本
    └── 总览文档.md                     # 项目总览
```

## 功能特点

### Mac Mini M4平台
- **AnythingLLM部署**：基于Ollama的本地AI聊天应用
- **n8n工作流**：可视化AI工作流自动化
- **OpenClaw系统**：完整的AI助手生态系统
- **Docker容器化**：一键部署和管理

### Windows 11 Celeron平台
- **系统优化**：针对低功耗设备的Windows优化
- **一键安装**：PowerShell自动化安装脚本
- **依赖管理**：自动安装所需运行环境
- **轻量部署**：适合资源有限的设备

## 快速开始

### Mac Mini M4部署
```bash
# 进入macminim4目录
cd macminim4

# 授予执行权限
chmod +x *.sh

# 运行OpenClaw部署
./openclaw-deploy-m4.sh
```

### Windows 11 Celeron部署
```powershell
# 以管理员身份运行PowerShell
# 进入win11-celeron-scripts目录
cd win11-celeron-scripts

# 运行系统检查
.\check-system.ps1

# 安装OpenClaw轻量版
.\openclaw-win11-lite.ps1
```

## 系统要求

### Mac Mini M4
- macOS Sonoma或更高版本
- Docker Desktop
- 至少8GB RAM
- 20GB可用磁盘空间

### Windows 11 Celeron
- Windows 11 22H2或更高版本
- PowerShell 7+
- 至少4GB RAM
- 15GB可用磁盘空间

## 文档

详细部署指南请参考各目录中的README文件：
- [Mac Mini M4部署指南](./macminim4/README-OpenClaw-M4.md)
- [Windows 11部署指南](./win11-celeron-scripts/README.md)

## 许可证

本项目采用MIT许可证。详见LICENSE文件。

## 贡献

欢迎提交Issue和Pull Request来改进这个项目。

## 支持

如有问题，请查看相关文档或提交Issue。