# dingtalk-reality-manager

[中文](#中文) | [English](#english)

---

## 中文

一个专注于**极简一键部署**的 VLESS + Reality + XHTTP 节点管理面板。

### 核心亮点

- **真正的一键部署**：一条命令同时完成 Xray 服务端 + 管理面板安装
- **开箱即用**：部署完成后登录面板即可自动获得一个可直接使用的默认 Reality 节点
- **后续管理全网页化**：修改 SNI、添加节点、编辑完整配置、启停 Xray 等全部通过网页操作
- **安全设计**：Reality 私钥绝不存入面板数据库

### 快速开始（推荐）

在干净的 Debian / Ubuntu 服务器上执行以下命令：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/su8023/dingtalk-reality-manager/main/install.sh)
```

安装完成后，浏览器访问 `http://你的服务器IP:8788`，注册账号后即可看到**默认 Reality 节点**，直接复制 VLESS 链接使用。

**详细部署教程**：请查看 [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md)

### 主要功能

- 一键安装 Xray + 管理面板 + systemd 服务
- 网页实时监控 Xray 运行状态并支持一键启停
- 生成完整生产级 Xray config.json（支持 log、routing、多 inbound）
- Reality 私钥安全管理（私钥仅存在于服务器 config.json）
- 登录后自动导入默认可用节点（极简体验）
- 在线编辑 Xray 配置（带备份和验证）

### 系统要求

- Debian 11 / 12 或 Ubuntu 20.04 / 22.04 / 24.04
- 最低 1 核 1G 内存（推荐 2 核 2G 以上）
- 拥有 root 权限

### 项目架构

本项目采用**面板与 Xray 同机部署**模式（方案一），适合个人或小团队快速搭建 Reality 节点。

详细架构说明请查看 [ARCHITECTURE.md](ARCHITECTURE.md)。

---

## English

A VLESS + Reality + XHTTP node management panel focused on **extremely simple one-click deployment**.

### Key Highlights

- **True one-click deployment**: One command installs both the Xray server and the management panel
- **Ready to use out of the box**: After deployment, log into the panel and automatically get a working default Reality node
- **All management via web UI**: Change SNI, add nodes, edit full config, start/stop Xray — everything done through the browser
- **Security by design**: Reality private keys are never stored in the panel database

### Quick Start (Recommended)

Run the following command on a clean Debian / Ubuntu server:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/su8023/dingtalk-reality-manager/main/install.sh)
```

After installation, open `http://your-server-ip:8788` in your browser, register an account, and you will immediately see a **default Reality node** ready to copy.

**Detailed Deployment Guide**: See [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md)

### Main Features

- One-command installation of Xray + Web Panel + systemd services
- Real-time Xray status monitoring and one-click start/stop/restart from the web UI
- Generate full production-grade Xray `config.json` (with logging, routing, and multi-inbound support)
- Secure Reality private key management (private key only exists in the server config)
- Automatic import of a working default node after first login
- Online editor for Xray configuration with automatic backup and validation

### System Requirements

- Debian 11/12 or Ubuntu 20.04/22.04/24.04
- Minimum 1 CPU core and 1GB RAM (2 cores + 2GB+ recommended)
- Root access

### Architecture

This project uses **co-located deployment** (panel and Xray on the same server). It is designed for individuals or small teams who want to quickly set up Reality nodes.

For architecture decisions, see [ARCHITECTURE.md](ARCHITECTURE.md).

---

## License

MIT License

## Contributing

Contributions are welcome. Please open an issue or pull request if you have suggestions or improvements.

## Acknowledgments

This project was significantly refactored in v1.0.0 to deliver a truly simple deployment experience. Special thanks to the parallel development approach that allowed rapid delivery of installation, service control, and configuration management features.