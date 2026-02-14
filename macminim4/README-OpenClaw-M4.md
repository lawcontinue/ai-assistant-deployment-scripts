# 🚀 OpenClaw Mac Mini M4 一键部署方案

为 **Mac Mini M4 (16GB RAM, 256GB+1TB SSD)** 量身定制的 OpenClaw 部署方案，支持一键安装、外置SSD优化、24/7自动运行。

---

## 📦 方案概述

本方案提供两种部署方式：

### 方案A: 原生部署（推荐）
- **适用场景**: 日常使用、开发测试
- **优势**: 性能最佳、配置灵活
- **启动脚本**: `openclaw-deploy-m4.sh`

### 方案B: Docker部署
- **适用场景**: 生产环境、隔离运行
- **优势**: 环境隔离、易于管理
- **启动脚本**: `openclaw-docker-setup.sh`

---

## 🎯 快速开始

### 第一步：选择部署方案

```bash
# 方案A: 原生部署（推荐）
bash openclaw-deploy-m4.sh

# 方案B: Docker部署
bash openclaw-docker-setup.sh
```

### 第二步：配置API密钥

```bash
# 交互式配置
openclaw configure

# 或手动编辑
nano ~/.openclaw/config/settings.json
```

### 第三步：启动服务

```bash
# 原生方式
openclaw start

# Docker方式
~/.openclaw/docker/openclaw-docker.sh start
```

---

## 📁 文件说明

| 文件 | 用途 | 大小 |
|------|------|------|
| `openclaw-deploy-m4.sh` | 原生部署主脚本 | ~15KB |
| `openclaw-docker-setup.sh` | Docker部署脚本 | ~10KB |
| `OPENCLAW-部署注意事项.md` | 详细注意事项 | ~15KB |
| `README.md` | 本文件 | ~8KB |

---

## ⚙️ 系统要求

### 必需
- [x] macOS Sonoma 14.0+ 或 Sequoia 15.0+
- [x] Apple Silicon (M4芯片)
- [x] 16GB RAM
- [x] 互联网连接
- [x] API密钥 (Anthropic/Claude 或 OpenAI)

### 推荐
- [x] 外置SSD (Thunderbolt 4 或 USB 4)
- [x] 有线网络连接
- [x] Amphetamine App (保持唤醒)

---

## 📊 资源分配建议

针对 **Mac Mini M4 16GB** 配置：

```
┌─────────────────────────────────────────────────┐
│  内存分配 (16GB)                                │
├─────────────────────────────────────────────────┤
│  系统预留      │ ████░░░░░░░░░░░░░░  2GB       │
│  OpenClaw核心  │ ████████░░░░░░░░░░  4-6GB     │
│  模型缓存      │ ██████████░░░░░░░░  6-8GB     │
│  其他应用      │ ████░░░░░░░░░░░░░░  2GB       │
└─────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────┐
│  存储分配 (1TB 外置SSD)                         │
├─────────────────────────────────────────────────┤
│  配置文件      │ 500MB                         │
│  记忆数据      │ 5-10GB                        │
│  本地模型      │ 50-500GB (可选)               │
│  日志文件      │ 1-2GB                         │
│  备份空间      │ 20GB                          │
│  可用空间      │ ~450GB                        │
└─────────────────────────────────────────────────┘
```

---

## 🛠️ 常用命令

### 服务管理

```bash
# 原生部署
openclaw start           # 启动
openclaw stop            # 停止
openclaw restart         # 重启
openclaw status          # 查看状态

# 使用管理脚本 (oc-manager)
oc-manager start         # 启动
oc-manager stop          # 停止
oc-manager restart       # 重启
oc-manager status        # 状态
oc-manager logs          # 查看日志
oc-manager backup        # 备份数据
```

### Docker部署

```bash
# 管理脚本
~/.openclaw/docker/openclaw-docker.sh start     # 启动
~/.openclaw/docker/openclaw-docker.sh stop      # 停止
~/.openclaw/docker/openclaw-docker.sh restart   # 重启
~/.openclaw/docker/openclaw-docker.sh status    # 状态
~/.openclaw/docker/openclaw-docker.sh logs      # 日志
~/.openclaw/docker/openclaw-docker.sh update    # 更新
~/.openclaw/docker/openclaw-docker.sh backup    # 备份
```

### 配置与监控

```bash
# 配置
openclaw configure       # 交互式配置
openclaw doctor          # 诊断问题
openclaw health          # 健康检查

# 监控
htop                     # 系统资源
vm_stat 1                # 内存使用
lsof -i :3000            # 端口检查
```

---

## 🔐 API密钥配置

### 支持的AI提供商

| 提供商 | 配置键 | 获取地址 |
|--------|--------|----------|
| Anthropic Claude | `ANTHROPIC_API_KEY` | https://console.anthropic.com |
| OpenAI | `OPENAI_API_KEY` | https://platform.openai.com |
| Groq | `GROQ_API_KEY` | https://console.groq.com |
| Ollama | 本地运行 | http://localhost:11434 |

### 配置示例

```json
{
  "models": {
    "default": "claude-3-5-sonnet-20241022",
    "fallback": "gpt-4o"
  },
  "apiKeys": {
    "anthropic": "sk-ant-...",
    "openai": "sk-...",
    "groq": "gsk_..."
  }
}
```

---

## 📡 访问地址

部署完成后，可通过以下地址访问：

```
Web界面:    http://localhost:3000
API网关:    http://localhost:8080
Ollama:     http://localhost:11434 (如启用)
```

---

## 🚨 安全提醒

⚠️ **OpenClaw是实验性软件，请注意以下风险：**

1. **文件系统访问**: Agent可以读写您的文件
2. **命令执行**: Agent可以执行shell命令
3. **网络访问**: Agent可以发起网络请求

### 安全最佳实践

```bash
# 1. 设置配置目录权限
chmod 700 ~/.openclaw
chmod 600 ~/.openclaw/config/*

# 2. 定期备份
crontab -e
# 添加: 0 3 * * * ~/.openclaw/openclaw-manager.sh backup

# 3. 监控日志
tail -f ~/.openclaw/logs/*.log

# 4. 使用专用用户 (可选)
sudo sysadminctl -addUser openclaw
```

---

## 🔧 故障排查

### 问题1: 启动失败
```bash
# 检查日志
tail ~/.openclaw/logs/launchagent.err.log

# 检查Node版本
node --version  # 需要 >= 22

# 重置权限
chmod +x /opt/homebrew/bin/openclaw
```

### 问题2: 内存不足
```bash
# 查看内存使用
memory_pressure

# 清理缓存
sudo purge

# 调整内存限制
# 编辑 ~/.openclaw/config/settings.json
```

### 问题3: 外置SSD断开
```bash
# 检查磁盘
diskutil list external

# 重新挂载
diskutil mountDisk /dev/diskX

# 修复权限
diskutil repairVolume /Volumes/外置SSD
```

更多问题请参考：`OPENCLAW-部署注意事项.md`

---

## 📈 性能优化

### M4芯片专属优化

```bash
# 1. 禁用外置SSD的Spotlight索引
sudo mdutil -i off /Volumes/外置SSD

# 2. 调整日志级别
# 编辑 ~/.openclaw/config/settings.json
# 设置: "logLevel": "warn"

# 3. 启用内存压缩 (macOS自动)
# 无需手动配置

# 4. 限制并发连接数
# 建议: 3-5个并发
```

### 24/7运行优化

```bash
# 1. 安装Amphetamine (推荐)
mas install 937984704

# 2. 配置电源设置
sudo pmset -c sleep 0
sudo pmset -a displaysleep 10
sudo pmset -a womp 1

# 3. 设置自动更新
echo '0 3 * * 1 npm update -g openclaw' | crontab -
```

---

## 🔄 更新与维护

### 手动更新

```bash
# 1. 备份
~/.openclaw/openclaw-manager.sh backup

# 2. 停止服务
launchctl unload ~/Library/LaunchAgents/com.openclaw.agent.plist

# 3. 更新
npm update -g openclaw

# 4. 重启
launchctl load ~/Library/LaunchAgents/com.openclaw.agent.plist
```

### 自动更新

```bash
# 添加到crontab
crontab -e

# 每周一凌晨3点检查更新
0 3 * * 1 /opt/homebrew/bin/openclaw update >> ~/.openclaw/logs/update.log 2>&1
```

---

## 📞 获取帮助

### 官方资源
- 📖 文档: https://openclawcn.com/docs/
- 💻 GitHub: https://github.com/openclaw/openclaw
- 💬 Discord: https://discord.gg/openclaw
- 🐛 问题反馈: https://github.com/openclaw/openclaw/issues

### 社区支持
- 论坛: https://github.com/openclaw/openclaw/discussions
- Reddit: r/OpenClaw
- Twitter/X: @openclaw

---

## ⚖️ 许可

OpenClaw 使用 MIT 许可证开源。

本部署方案仅供学习和个人使用，请遵守当地法律法规。

---

## 📝 版本历史

| 版本 | 日期 | 更新内容 |
|------|------|----------|
| 1.0.0 | 2026-02-12 | 初始版本，支持Mac Mini M4 |

---

**🎉 祝您使用愉快！**
