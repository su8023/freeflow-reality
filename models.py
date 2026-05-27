# models.py
# Reality 节点管理工具 - 数据模型层
# 使用 SQLite 数据库，包含用户表和节点表

import sqlite3
from werkzeug.security import generate_password_hash, check_password_hash
import json
import os

DB_PATH = 'dingtalk_reality.db'

def get_db_connection():
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn

def init_db():
    conn = get_db_connection()
    cursor = conn.cursor()
    
    cursor.execute('''
        CREATE TABLE IF NOT EXISTS users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT UNIQUE NOT NULL,
            password_hash TEXT NOT NULL,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )
    ''')
    
    cursor.execute('''
        CREATE TABLE IF NOT EXISTS nodes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL,
            name TEXT NOT NULL,
            server TEXT NOT NULL,
            port INTEGER NOT NULL,
            uuid TEXT NOT NULL,
            server_name TEXT DEFAULT 'tms.dingtalk.com',
            short_id TEXT,
            public_key TEXT,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY (user_id) REFERENCES users (id)
        )
    ''')
    
    conn.commit()
    conn.close()
    print("数据库初始化完成")

def register_user(username, password):
    if not username or not password:
        return False, "用户名和密码不能为空"
    
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("SELECT id FROM users WHERE username = ?", (username,))
    if cursor.fetchone():
        conn.close()
        return False, "用户名已存在"
    
    password_hash = generate_password_hash(password)
    try:
        cursor.execute(
            "INSERT INTO users (username, password_hash) VALUES (?, ?)",
            (username, password_hash)
        )
        conn.commit()
        conn.close()
        return True, "注册成功"
    except Exception as e:
        conn.close()
        return False, f"注册失败: {str(e)}"

def verify_user(username, password):
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("SELECT id, password_hash FROM users WHERE username = ?", (username,))
    user = cursor.fetchone()
    conn.close()
    
    if user and check_password_hash(user['password_hash'], password):
        return True, user['id']
    return False, None

def get_user_by_id(user_id):
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("SELECT id, username FROM users WHERE id = ?", (user_id,))
    user = cursor.fetchone()
    conn.close()
    return user

def add_node(user_id, name, server, port, uuid, short_id, public_key):
    conn = get_db_connection()
    cursor = conn.cursor()
    try:
        cursor.execute('''
            INSERT INTO nodes (user_id, name, server, port, uuid, server_name, short_id, public_key)
            VALUES (?, ?, ?, ?, ?, 'tms.dingtalk.com', ?, ?)
        ''', (user_id, name, server, port, uuid, short_id, public_key))
        conn.commit()
        node_id = cursor.lastrowid
        conn.close()
        return True, node_id
    except Exception as e:
        conn.close()
        return False, str(e)

def get_nodes_by_user(user_id):
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute('SELECT * FROM nodes WHERE user_id = ? ORDER BY created_at DESC', (user_id,))
    nodes = cursor.fetchall()
    conn.close()
    return nodes

def delete_node(node_id, user_id):
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute('DELETE FROM nodes WHERE id = ? AND user_id = ?', (node_id, user_id))
    conn.commit()
    affected = cursor.rowcount
    conn.close()
    return affected > 0

def generate_vless_reality_link(node):
    remark = node['name']
    server = node['server']
    port = node['port']
    uuid = node['uuid']
    server_name = node['server_name'] or 'tms.dingtalk.com'
    short_id = node['short_id'] or ''
    public_key = node['public_key'] or ''

    params = [
        "encryption=none",
        "type=xhttp",
        "path=/",
        "host=tms.dingtalk.com",
        "mode=auto",
        "security=reality",
        f"sni={server_name}",
        "fp=chrome",
        f"pbk={public_key}",
    ]
    if short_id:
        params.append(f"sid={short_id}")
    params.append("spx=%2F")

    param_str = "&".join(params)
    return f"vless://{uuid}@{server}:{port}?{param_str}#{remark}"

def generate_xray_server_config(node):
    server = node['server']
    port = node['port']
    uuid = node['uuid']
    server_name = node['server_name'] or 'tms.dingtalk.com'
    short_id = node['short_id'] or ''
    public_key = node['public_key'] or ''
    name = node['name']

    reality_settings = {
        "serverName": server_name,
        "fingerprint": "chrome",
        "publicKey": public_key,
        "spiderX": "/"
    }
    if short_id:
        reality_settings["shortId"] = short_id

    config = {
        "tag": "proxy",
        "protocol": "vless",
        "settings": {
            "vnext": [{
                "address": server,
                "port": port,
                "users": [{"id": uuid, "encryption": "none", "level": 0}]
            }]
        },
        "streamSettings": {
            "network": "xhttp",
            "security": "reality",
            "realitySettings": reality_settings,
            "xhttpSettings": {"path": "/", "host": server_name, "mode": "auto"}
        }
    }
    return json.dumps(config, indent=2, ensure_ascii=False)

def generate_xray_inbound_config(node, listen_port=443):
    uuid = node['uuid']
    server_name = node['server_name'] or 'tms.dingtalk.com'
    short_id = node['short_id'] or ''
    public_key = node['public_key'] or ''
    name = node['name']

    reality_settings = {
        "show": False,
        "dest": "www.microsoft.com:443",
        "xver": 0,
        "serverNames": [server_name],
        "privateKey": "",
        "shortIds": [short_id] if short_id else []
    }

    inbound = {
        "listen": "0.0.0.0",
        "port": listen_port,
        "protocol": "vless",
        "settings": {
            "clients": [{"id": uuid, "email": f"{name}@local", "flow": ""}],
            "decryption": "none"
        },
        "streamSettings": {
            "network": "xhttp",
            "security": "reality",
            "realitySettings": reality_settings,
            "xhttpSettings": {"path": "/", "host": server_name, "mode": "auto"}
        },
        "sniffing": {"enabled": True, "destOverride": ["http", "tls"]},
        "tag": "reality-in"
    }
    return json.dumps(inbound, indent=2, ensure_ascii=False)

def generate_debian_install_script():
    """返回推荐的一键安装命令（始终拉取权威 install.sh，支持首次/更新）"""
    return '''bash <(curl -fsSL https://raw.githubusercontent.com/su8023/dingtalk-reality-manager/main/install.sh)

# 更新面板（保留数据）：
#   bash <(curl -fsSL https://raw.githubusercontent.com/su8023/dingtalk-reality-manager/main/install.sh) --update
'''


# ==================== 默认节点自动导入（支持一键部署后极简体验） ====================

INSTALL_ARTIFACTS_DIR = "/opt/dingtalk-reality-manager"
DEFAULT_PUBLIC_KEY_FILE = os.path.join(INSTALL_ARTIFACTS_DIR, "reality-public.key")
DEFAULT_SERVER_IP_FILE = os.path.join(INSTALL_ARTIFACTS_DIR, "default-server-ip")
XRAY_CONFIG_PATH = "/usr/local/etc/xray/config.json"


def _detect_server_ip():
    """尽力获取服务器主 IP（用于默认节点）"""
    try:
        import socket
        # 尝试通过 UDP 连接外部获取本机 IP（不发包）
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.settimeout(0.5)
        s.connect(("8.8.8.8", 80))
        ip = s.getsockname()[0]
        s.close()
        if ip and not ip.startswith("127.") and not ip.startswith("169.254."):
            return ip
    except Exception:
        pass

    # 回退：尝试读取安装时保存的 IP
    try:
        if os.path.exists(DEFAULT_SERVER_IP_FILE):
            with open(DEFAULT_SERVER_IP_FILE, "r") as f:
                ip = f.read().strip()
                if ip:
                    return ip
    except Exception:
        pass

    return "你的服务器公网IP"


def _read_xray_inbound_details():
    """从当前 Xray config.json 读取第一个 Reality inbound 的关键信息"""
    try:
        with open(XRAY_CONFIG_PATH, "r", encoding="utf-8") as f:
            cfg = json.load(f)
    except Exception:
        return None

    for inbound in cfg.get("inbounds", []):
        if inbound.get("protocol") == "vless" and inbound.get("streamSettings", {}).get("security") == "reality":
            settings = inbound.get("settings", {})
            clients = settings.get("clients", [{}])
            uuid = clients[0].get("id", "") if clients else ""
            stream = inbound.get("streamSettings", {})
            reality = stream.get("realitySettings", {})
            xhttp = stream.get("xhttpSettings", {})

            return {
                "port": inbound.get("port", 443),
                "uuid": uuid,
                "short_id": (reality.get("shortIds") or [""])[0],
                "server_name": (reality.get("serverNames") or ["tms.dingtalk.com"])[0],
                "public_key": reality.get("publicKey", ""),  # 通常为空，优先用文件
            }
    return None


def auto_import_default_node(user_id):
    """
    为首次登录的用户自动导入安装时创建的默认 Reality 节点。
    实现“一键部署后，登录面板即可直接复制链接”的极简体验。
    """
    # 已经存在节点则不重复导入
    existing = get_nodes_by_user(user_id)
    if existing:
        return False, "已有节点，跳过自动导入"

    # 读取公钥（安装时唯一可靠来源）
    public_key = ""
    try:
        if os.path.exists(DEFAULT_PUBLIC_KEY_FILE):
            with open(DEFAULT_PUBLIC_KEY_FILE, "r") as f:
                public_key = f.read().strip()
    except Exception:
        pass

    if not public_key:
        return False, "未找到安装时生成的公钥文件，跳过自动导入"

    # 读取 Xray 当前配置中的 inbound 详情
    details = _read_xray_inbound_details() or {}

    port = details.get("port", 443)
    uuid = details.get("uuid", "")
    short_id = details.get("short_id", "01234567")
    server_name = details.get("server_name", "tms.dingtalk.com")
    server_ip = _detect_server_ip()

    # 如果 config 里没读到 UUID，生成一个（不理想但容错）
    if not uuid:
        import uuid as uuid_module
        uuid = str(uuid_module.uuid4())

    name = "默认 Reality 节点"

    success, result = add_node(
        user_id=user_id,
        name=name,
        server=server_ip,
        port=port,
        uuid=uuid,
        short_id=short_id,
        public_key=public_key
    )

    if success:
        # 可选：把 server_name 也更新进节点（当前 add_node 写死 tms.dingtalk.com，可后续增强）
        return True, "已自动导入默认节点"
    else:
        return False, f"自动导入失败: {result}"