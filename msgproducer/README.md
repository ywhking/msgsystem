# 消息生产者客户端

基于 msgbroker 消息代理的 Python 生产者客户端。

## 安装依赖

```bash
pip install requests
```

## Producer 类

### 初始化

```python
from producer import Producer

# 使用默认配置 (HTTPS + 自签名证书，验证禁用)
producer = Producer(verify=False)

# 使用自定义配置
producer = Producer(
    server_url="https://localhost",  # 或 "http://localhost:8000"
    username="producer1",
    password="hello",
    verify=False  # 自签名证书时禁用验证，或提供证书路径
)

# 使用证书文件验证
producer = Producer(
    server_url="https://your-domain.com",
    verify="/path/to/certificate.pem"  # 或 True 使用系统证书
)
```

### 方法

#### `connect() -> bool`
连接到消息代理服务器并获取 JWT 令牌。

```python
if producer.connect():
    print("连接成功")
else:
    print("连接失败")
```

#### `send_messages(messages: List[Dict]) -> Dict`
发送消息到服务器。

消息格式：
```python
messages = [
    {
        "createTime": "2026-01-28 10:30",
        "action": "buy",
        "stock": "AAPL",
        "amount": 100
    },
    {
        "createTime": "2026-01-28 10:31",
        "action": "sell",
        "stock": "GOOGL",
        "amount": 50
    }
]

result = producer.send_messages(messages)
```

#### `close()`
关闭连接，清理资源。

### 使用上下文管理器（推荐）

```python
with Producer() as producer:
    messages = [...]  # 准备消息
    result = producer.send_messages(messages)
    print(f"发送结果: {result}")
# 连接自动关闭
```

## 示例

运行示例脚本：
```bash
python example_producer.py
```

或直接使用：

```python
from producer import Producer
from datetime import datetime

with Producer() as producer:
    # 准备消息
    messages = [
        {
            "createTime": datetime.now().strftime("%Y-%m-%d %H:%M"),
            "action": "buy",
            "stock": "000001.XSHE",
            "amount": 1000
        }
    ]
    
    # 发送消息
    result = producer.send_messages(messages)
    print(f"发送成功: {result}")
```

## 错误处理

- `ValueError`: 未连接时尝试发送消息
- `requests.exceptions.RequestException`: 网络或服务器错误
- `json.JSONDecodeError`: 响应解析错误

## 配置说明

### 默认配置 (容器化部署)
当使用 Docker Compose 容器化部署时：
- 服务器地址: `https://localhost`
- SSL 验证: 禁用 (`verify=False`)，使用自签名证书
- 用户名: `producer1`
- 密码: `hello`

### 本地开发配置
如果直接运行 msgbroker (非容器)：
- 服务器地址: `http://localhost:8000`
- SSL 验证: 启用 (`verify=True` 或省略)
- 用户名: `producer1`
- 密码: `hello`

### SSL 验证选项
- `verify=True`: 使用系统证书验证 (生产环境)
- `verify=False`: 禁用 SSL 验证 (开发环境，自签名证书)
- `verify="/path/to/cert.pem"`: 使用指定证书文件验证

## 要求

- Python 3.6+
- requests 库
- msgbroker 服务器正在运行

## 部署方式

### 1. 容器化部署 (推荐)
```bash
# 启动所有服务
docker-compose up -d

# 检查服务状态
docker-compose ps

# 查看日志
docker-compose logs -f

# 停止服务
docker-compose down
```

访问地址: https://localhost

### 2. 本地运行
```bash
cd msgbroker
pip install -r requirements.txt
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

访问地址: http://localhost:8000

### 3. 证书管理
容器化部署使用自签名证书，客户端需要禁用 SSL 验证：
```python
producer = Producer(verify=False)
```

要信任证书，可运行：
```bash
# Windows
.\scripts\export-certificate.ps1 Trust

# Linux/Mac
./scripts/generate-certificate.sh trust
```