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