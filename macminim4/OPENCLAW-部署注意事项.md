# OpenClaw Mac Mini M4 部署注意事项

## 📋 适用配置
- **设备**: Mac Mini M4
- **内存**: 16GB RAM
- **存储**: 256GB 内置SSD + 1TB 外置SSD
- **系统**: macOS Sonoma 14.0+ 或 macOS Sequoia 15.0+

---

## ⚠️ 重要注意事项

### 1. 存储空间管理

#### 内置256GB限制
- **系统文件**: 约占用 40-60GB
- **应用程序**: 约占用 20-30GB
- **可用空间**: 约 150-170GB

#### 外置1TB SSD配置建议
```
外置SSD目录结构建议:
/Volumes/外置SSD/
└── openclaw-data/
    ├── config/          # 配置文件 (~500MB)
    ├── memory/          # 记忆数据 (~5-10GB)
    ├── logs/            # 日志文件 (~1-2GB)
    ├── models/          # 本地模型 (~50-500GB)
    └── backups/         # 备份文件 (~20GB)
```

#### 性能考虑
- **外置SSD类型**: 优先使用 Thunderbolt 4 (40Gbps) 或 USB 4
- **最低要求**: USB 3.2 Gen 2 (10Gbps)
- **避免使用**: USB 3.0 (5Gbps) 或机械硬盘

### 2. 内存使用优化

#### 16GB RAM 分配建议
```
系统保留:        2GB
OpenClaw核心:    4-6GB
模型缓存:        6-8GB
其他应用:        2GB
```

#### 内存压力监控
```bash
# 查看内存使用情况
memory_pressure

# 持续监控
vm_stat 1
```

### 3. Apple Silicon (M4) 专项优化

#### 架构优势
- **统一内存架构**: CPU/GPU 共享内存，减少数据复制
- **神经引擎 (ANE)**: 16核神经网络引擎加速AI推理
- **高效能核心**: 4个性能核心 + 6个能效核心

#### 优化配置
```json
{
  "appleSilicon": {
    "optimizeForM4": true,
    "useANE": true,
    "memoryPressure": "balanced",
    "cpuPreference": "efficiency"
  }
}
```

### 4. 电源管理与24/7运行

#### 推荐设置
```bash
# 防止系统休眠（需接电源）
sudo pmset -c sleep 0

# 显示器休眠时间（分钟）
sudo pmset -a displaysleep 10

# 启用网络唤醒
sudo pmset -a womp 1

# 硬盘休眠
sudo pmset -a disksleep 0
```

#### Amphetamine 应用（强烈推荐）
- **用途**: 防止Mac进入睡眠状态
- **下载**: Mac App Store (免费)
- **配置**: 
  - 创建"OpenClaw运行"会话
  - 设置为"无限期"保持唤醒
  - 启用"显示器关闭但系统保持唤醒"

### 5. 网络配置

#### 端口需求
```
3000/tcp    - OpenClaw Web UI
8080/tcp    - OpenClaw API Gateway
11434/tcp   - Ollama (本地模型，可选)
```

#### 防火墙配置
```bash
# 允许OpenClaw端口
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --add /opt/homebrew/bin/openclaw

# 或使用系统偏好设置
# 系统设置 -> 网络 -> 防火墙
```

#### 远程访问（可选）
如需外网访问，建议使用:
- **Tailscale**: 零配置VPN
- **Cloudflare Tunnel**: 安全隧道
- **Ngrok**: 临时隧道（开发测试）

**不推荐**: 直接开放公网端口

### 6. 安全性注意事项

#### ⚠️ 安全警告
OpenClaw 是一个实验性软件，具有以下安全风险:

1. **文件系统访问**: Agent可以读写文件
2. **命令执行**: Agent可以执行shell命令
3. **网络访问**: Agent可以发起网络请求

#### 最小权限原则
```bash
# 创建专用用户运行OpenClaw（可选）
sudo sysadminctl -addUser openclaw -fullName "OpenClaw Agent"

# 限制该用户权限
# 1. 不允许SSH登录
# 2. 限制文件访问范围
# 3. 使用chroot jail（高级）
```

#### 敏感数据保护
- **API密钥**: 存储在 ~/.openclaw/config/，确保权限 600
- **聊天记录**: 本地加密存储
- **记忆文件**: 定期备份到加密卷

```bash
# 设置配置文件权限
chmod 600 ~/.openclaw/config/*
chmod 700 ~/.openclaw

# 使用Keychain存储API密钥（更安全）
security add-generic-password -s "openclaw-anthropic" -a "$USER" -w "your-api-key"
```

### 7. 备份策略

#### 需要备份的内容
```bash
# 创建备份脚本
cat > ~/openclaw-backup.sh << 'EOF'
#!/bin/bash
DATE=$(date +%Y%m%d-%H%M%S)
BACKUP_DIR="$HOME/.openclaw/backups"
STORAGE_PATH=$(cat /tmp/openclaw_storage_path 2>/dev/null || echo "$HOME/.openclaw")
mkdir -p "$BACKUP_DIR"


# 停止服务
launchctl unload ~/Library/LaunchAgents/com.openclaw.agent.plist 2>/dev/null

# 创建备份
tar -czf "$BACKUP_DIR/openclaw-backup-$DATE.tar.gz" \
    -C "$STORAGE_PATH" config memory

# 重启服务
launchctl load ~/Library/LaunchAgents/com.openclaw.agent.plist 2>/dev/null

# 保留最近10个备份
ls -t "$BACKUP_DIR"/openclaw-backup-*.tar.gz | tail -n +11 | xargs rm -f

echo "备份完成: $BACKUP_DIR/openclaw-backup-$DATE.tar.gz"
EOF

chmod +x ~/openclaw-backup.sh
```

#### 推荐备份频率
- **配置变更后**: 立即备份
- **日常使用**: 每日自动备份
- **完整备份**: 每周一次

### 8. 故障排查

#### 常见问题

##### 问题1: 启动失败
```bash
# 检查日志
tail -f ~/.openclaw/logs/launchagent.err.log

# 检查Node.js版本
node --version  # 需要 >= 22

# 检查端口占用
lsof -i :3000
lsof -i :8080
```

##### 问题2: 内存不足
```bash
# 查看内存使用
vm_stat

# 清理缓存
sudo purge

# 调整OpenClaw内存限制
# 编辑 ~/.openclaw/config/settings.json
```

##### 问题3: 外置SSD断开
```bash
# 检查磁盘状态
diskutil list

# 重新挂载
diskutil mountDisk /dev/diskX

# 检查文件系统
diskutil verifyVolume /Volumes/外置SSD
```

##### 问题4: API连接失败
```bash
# 检查网络
curl -I https://api.anthropic.com

# 检查API密钥
cat ~/.openclaw/config/settings.json | grep -i api

# 重置配置
openclaw configure
```

### 9. 性能调优

#### Mac Mini M4 专属优化
```bash
# 1. 禁用Spotlight索引外置SSD（减少IO）
sudo mdutil -i off /Volumes/外置SSD

# 2. 调整日志级别（减少磁盘写入）
# 编辑 ~/.openclaw/config/settings.json
# 设置 "logLevel": "warn"

# 3. 启用内存压缩（macOS自动管理）

# 4. 限制同时运行的Agent数量
# 建议: 1-2个同时运行
```

#### 监控脚本
```bash
cat > ~/.openclaw/monitor.sh << 'EOF'
#!/bin/bash
# OpenClaw 监控脚本

while true; do
    # 检查OpenClaw进程
    if ! pgrep -f "openclaw" > /dev/null; then
        echo "$(date): OpenClaw 未运行，尝试重启..."
        openclaw start
    fi
    
    # 检查内存使用
    MEMORY_PRESSURE=$(memory_pressure | grep "System-wide memory free percentage" | awk '{print $5}')
    if [ "$MEMORY_PRESSURE" -lt 10 ]; then
        echo "$(date): 内存压力高，清理缓存..."
        purge
    fi
    
    # 检查磁盘空间
    DISK_USAGE=$(df ~/.openclaw | awk 'NR==2 {print $5}' | tr -d '%')
    if [ "$DISK_USAGE" -gt 85 ]; then
        echo "$(date): 磁盘使用率高: ${DISK_USAGE}%"
    fi
    
    sleep 60
done
EOF

chmod +x ~/.openclaw/monitor.sh
```

### 10. 更新与维护

#### 更新流程
```bash
# 1. 停止服务
launchctl unload ~/Library/LaunchAgents/com.openclaw.agent.plist

# 2. 创建备份
~/.openclaw/openclaw-manager.sh backup

# 3. 更新OpenClaw
npm update -g openclaw
# 或
openclaw update

# 4. 重启服务
launchctl load ~/Library/LaunchAgents/com.openclaw.agent.plist

# 5. 验证
openclaw health
```

#### 自动更新（可选）
```bash
# 添加到 crontab
crontab -e

# 添加以下行（每周一凌晨3点检查更新）
0 3 * * 1 /opt/homebrew/bin/openclaw update >> ~/.openclaw/logs/update.log 2>&1
```

---

## 📊 性能预期

### 在 Mac Mini M4 16GB 上:
- **响应时间**: 1-3秒（Claude API）
- **本地模型**: Llama 3.2 (8GB模型可流畅运行)
- **并发请求**: 建议 3-5个
- **24/7稳定性**: ⭐⭐⭐⭐⭐（Apple Silicon优异能效比）

### 资源占用监控
```bash
# CPU/内存监控
htop

# 特定进程监控
ps aux | grep openclaw

# 网络监控
nettop
```

---

## 🔗 有用链接

- **官方文档**: https://openclawcn.com/docs/
- **GitHub**: https://github.com/openclaw/openclaw
- **社区论坛**: https://github.com/openclaw/openclaw/discussions
- **Discord**: https://discord.gg/openclaw

---

**最后更新**: 2026-02-12
**版本**: v1.0.0
