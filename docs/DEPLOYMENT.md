# 一键部署教程 / One-Click Deployment Guide

[中文](#中文部署教程) | [English](#english-deployment-guide)

---

## 中文部署教程

### 1. 系统要求

**推荐系统**：
- Debian 12 / Debian 11
- Ubuntu 24.04 / 22.04 / 20.04

**最低配置**：
- 1 核 CPU + 1GB 内存（可运行，但不推荐长期使用）
- 推荐配置：2 核 CPU + 2GB 以上内存

**网络要求**：
- 拥有公网 IP（或能被客户端访问）
- 防火墙已开放部署端口（默认 443 用于 Reality，8788 用于面板）

**权限要求**：
- 必须使用 `root` 用户执行安装脚本

### 2. 一键安装命令

在服务器上执行以下命令即可完成全部安装：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/su8023/dingtalk-reality-manager/main/install.sh)
```

**安装过程会自动完成**：
- 安装 Xray 核心
- 安装管理面板及依赖
- 创建两个 systemd 服务（`xray` 和 `dingtalk-reality-manager`）
- 生成 Reality 密钥对（使用官方 `xray x25519`）
- 创建初始 Xray 配置文件（默认使用 `tms.dingtalk.com` 作为 SNI）
- 启动 Xray 和面板服务

整个过程通常在 1-3 分钟内完成。

### 3. 安装完成后

安装成功后，终端最后会输出类似以下信息：

```
🌐 面板访问地址： http://你的服务器IP:8788
```

请使用浏览器打开该地址。

### 4. 首次使用流程（极简体验）

1. 打开面板地址 `http://服务器IP:8788`
2. 点击「注册」创建一个管理员账号
3. 登录后，系统会**自动为你创建一个「默认 Reality 节点」**
4. 在节点卡片中点击「复制客户端链接」
5. 将链接粘贴到 v2rayN、Nekobox、Clash Meta 等客户端即可使用

**你几乎不需要做任何额外配置**，即可拥有一个可用的 Reality 节点。

### 5. 验证安装是否成功

登录面板后，建议检查以下几点：

- **Xray 服务状态卡片**显示为绿色「运行中」
- 列表中存在「默认 Reality 节点」
- 点击「复制客户端链接」能正常复制内容
- 尝试用客户端连接，确认能成功握手

### 6. 常用管理命令

```bash
# 查看面板状态
systemctl status dingtalk-reality-manager

# 重启面板
systemctl restart dingtalk-reality-manager

# 查看面板日志
journalctl -u dingtalk-reality-manager -f

# 查看 Xray 状态
systemctl status xray

# 重启 Xray（修改配置后常用）
systemctl restart xray

# 查看 Xray 日志
journalctl -u xray -f
```

### 7. 更新面板（保留数据）

当有新版本发布时，执行以下命令即可更新面板（Xray 和用户数据会保留）：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/su8023/dingtalk-reality-manager/main/install.sh) --update
```

### 8. 后续自定义（全部通过网页操作）

安装完成后，你可以在面板中完成以下所有操作，无需登录服务器修改文件：

- 修改 SNI（Reality serverName）
- 修改端口
- 添加多个 Reality 节点（多端口 / 多 ShortID）
- 在线编辑完整 `config.json`
- 启停、重启 Xray 服务
- 查看 Xray 运行日志

### 9. 安全加固建议（生产环境必看）

**强烈建议**在生产环境中进行以下加固：

1. **关闭面板 8788 端口公网访问**
   - 使用 Nginx / Caddy 反向代理 + HTTPS
   - 或通过 Cloudflare Tunnel / frp 等方式访问
   - 或仅允许特定 IP 访问 8788 端口

2. **配置防火墙**
   ```bash
   ufw allow 443/tcp
   ufw allow 8788/tcp     # 仅在测试阶段开放，生产建议关闭
   ufw enable
   ```

3. **定期更新**
   - 定期执行 `--update` 更新面板
   - 关注 Xray 官方更新

4. **备份重要文件**
   - 数据库：`/opt/dingtalk-reality-manager/dingtalk_reality.db`
   - Xray 配置：`/usr/local/etc/xray/config.json`（包含私钥）

### 10. 常见问题排查

**问题1：访问面板 8788 端口打不开**
- 检查安全组 / 防火墙是否放行 8788
- 确认面板服务是否正常运行：`systemctl status dingtalk-reality-manager`

**问题2：Xray 服务状态显示未安装或异常**
- 在面板 Xray 状态卡片中点击「启动」
- 或在服务器执行：`systemctl restart xray`

**问题3：客户端连接不上**
- 确认 443 端口已开放
- 检查 Reality 公钥是否匹配
- 查看 Xray 日志：`journalctl -u xray -f`

**问题4：想修改 SNI 或其他参数**
- 全部在面板「当前 Xray 完整配置」区域进行在线编辑并保存
- 保存后点击「重启 Xray」即可生效

---

## English Deployment Guide

### 1. System Requirements

**Recommended OS**:
- Debian 12 / Debian 11
- Ubuntu 24.04 / 22.04 / 20.04

**Minimum Requirements**:
- 1 CPU core + 1GB RAM (works but not recommended for production)
- Recommended: 2 CPU cores + 2GB+ RAM

**Network Requirements**:
- Public IP address (or reachable by your clients)
- Firewall must allow the Reality port (default 443) and panel port (8788 during setup)

**Permission Requirements**:
- Must run the installation script as `root`

### 2. One-Click Installation Command

Execute the following command on your server:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/su8023/dingtalk-reality-manager/main/install.sh)
```

**The script will automatically**:
- Install the latest Xray core
- Install the web management panel and dependencies
- Create two systemd services (`xray` and `dingtalk-reality-manager`)
- Generate Reality key pair using official `xray x25519`
- Create initial Xray configuration (using `tms.dingtalk.com` as default SNI)
- Start both Xray and the panel

The whole process usually takes 1–3 minutes.

### 3. After Installation

At the end of the installation, the script will display the panel address:

```
🌐 Panel URL: http://your-server-ip:8788
```

Open this address in your browser.

### 4. First-Time Usage (Minimal Effort Experience)

1. Open the panel at `http://your-server-ip:8788`
2. Click "Register" to create an administrator account
3. After logging in, the system will **automatically create a "Default Reality Node"** for you
4. Click "Copy Client Link" on the node card
5. Paste the link into v2rayN, Nekobox, Clash Meta, etc.

You can start using it immediately with almost zero manual configuration.

### 5. Verify Successful Installation

After logging into the panel, please check:

- The Xray status card shows green "Running"
- A "Default Reality Node" appears in the node list
- Clicking "Copy Client Link" works correctly
- Test connecting from a client and confirm the handshake succeeds

### 6. Common Management Commands

```bash
# Check panel status
systemctl status dingtalk-reality-manager

# Restart panel
systemctl restart dingtalk-reality-manager

# View panel logs
journalctl -u dingtalk-reality-manager -f

# Check Xray status
systemctl status xray

# Restart Xray (commonly used after config changes)
systemctl restart xray

# View Xray logs
journalctl -u xray -f
```

### 7. Updating the Panel (Preserves Data)

To update the panel to the latest version while keeping Xray and your data:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/su8023/dingtalk-reality-manager/main/install.sh) --update
```

### 8. Post-Deployment Customization (All Done via Web UI)

After installation, you can perform all of the following operations through the web panel without logging into the server:

- Change SNI (Reality serverName)
- Change port
- Add multiple Reality nodes (different ports / ShortIDs)
- Edit the full `config.json` online
- Start / Stop / Restart Xray service
- View Xray logs

### 9. Security Hardening Recommendations (Production)

**Strongly recommended** for production environments:

1. **Do not expose port 8788 publicly**
   - Use Nginx / Caddy as reverse proxy with HTTPS
   - Or use Cloudflare Tunnel / FRP
   - Or restrict 8788 access to specific IPs only

2. **Configure Firewall**
   ```bash
   ufw allow 443/tcp
   ufw allow 8788/tcp     # Only during initial setup; close in production
   ufw enable
   ```

3. **Keep the system updated**
   - Regularly run the `--update` command
   - Follow official Xray releases

4. **Backup important files**
   - Database: `/opt/dingtalk-reality-manager/dingtalk_reality.db`
   - Xray config (contains private key): `/usr/local/etc/xray/config.json`

### 10. Troubleshooting

**Panel (8788) is not accessible**
- Check security group / firewall rules for port 8788
- Verify panel service status: `systemctl status dingtalk-reality-manager`

**Xray shows as not installed or abnormal**
- Use the "Start" button in the Xray status card in the panel
- Or run on server: `systemctl restart xray`

**Client cannot connect**
- Confirm port 443 is open
- Verify Reality public key matches
- Check Xray logs: `journalctl -u xray -f`

**Want to change SNI or other parameters**
- Edit the full configuration in the "Current Xray Full Config" section of the panel
- Click "Restart Xray" after saving

---

## 文档维护说明 / Documentation Notes

本文档为 v1.0.0 版本配套的详细部署教程。  
如有疑问或建议，欢迎提交 Issue。

This document is the detailed deployment guide for version v1.0.0.  
If you have questions or suggestions, please open an Issue.