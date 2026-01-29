# 消息消费者客户端

基于 msgbroker 消息代理的 Python 消费者客户端。

## 安装依赖

```bash
pip install requests
```

## Consumer 类

### 初始化

```python
from consumer import Consumer

# 使用默认配置 (HTTPS + 自签名证书，验证禁用)
consumer = Consumer(verify=False)

# 使用自定义配置
consumer = Consumer(
    server_url="https://localhost",  # 或 "http://localhost:8000"
    username="consumer1",
    password="hello",
    verify=False  # 自签名证书时禁用验证，或提供证书路径
)

# 使用证书文件验证
consumer = Consumer(
    server_url="https://your-domain.com",
    verify="/path/to/certificate.pem"  # 或 True 使用系统证书
)
```

### 方法

#### `connect() -> bool`
连接到消息代理服务器并获取 JWT 令牌。

```python
if consumer.connect():
    print("连接成功")
else:
    print("连接失败")
```

#### `receive_messages() -> List[Dict]`
从服务器接收消息。

```python
messages = consumer.receive_messages()
if messages:
    print(f"收到 {len(messages)} 条消息")
    for msg in messages:
        print(f"  {msg['stock']}: {msg['action']} {msg['amount']}")
else:
    print("队列为空")
```

#### `close()`
关闭连接，清理资源。

### 使用上下文管理器（推荐）

```python
with Consumer() as consumer:
    messages = consumer.receive_messages()
    # 处理消息...
# 连接自动关闭
```

## 示例

运行示例脚本：
```bash
python example_consumer.py
```

或直接使用：

```python
from consumer import Consumer

with Consumer() as consumer:
    # 接收消息
    messages = consumer.receive_messages()
    
    # 处理消息
    for i, msg in enumerate(messages, 1):
        print(f"消息 {i}:")
        print(f"  时间: {msg['createTime']}")
        print(f"  操作: {msg['action']}")
        print(f"  股票: {msg['stock']}")
        print(f"  数量: {msg['amount']}")
```

## 错误处理

- `ValueError`: 未连接时尝试接收消息
- `requests.exceptions.RequestException`: 网络或服务器错误
- `json.JSONDecodeError`: 响应解析错误

## 消息格式

收到的消息格式与发送时一致：
```json
{
  "createTime": "2026-01-28 10:30",
  "action": "buy",
  "stock": "AAPL",
  "amount": 100
}
```

## 配置说明

### 默认配置 (容器化部署)
当使用 Docker Compose 容器化部署时：
- 服务器地址: `https://localhost`
- SSL 验证: 禁用 (`verify=False`)，使用自签名证书
- 用户名: `consumer1`
- 密码: `hello`

### 本地开发配置
如果直接运行 msgbroker (非容器)：
- 服务器地址: `http://localhost:8000`
- SSL 验证: 启用 (`verify=True` 或省略)
- 用户名: `consumer1`
- 密码: `hello`

### SSL 验证选项
- `verify=True`: 使用系统证书验证 (生产环境)
- `verify=False`: 禁用 SSL 验证 (开发环境，自签名证书)
- `verify="/path/to/cert.pem"`: 使用指定证书文件验证

## 使用场景

### 1. 一次性接收
```python
consumer = Consumer()
consumer.connect()
messages = consumer.receive_messages()
consumer.close()
```

### 2. 持续监控
```python
import time

with Consumer() as consumer:
    while True:
        messages = consumer.receive_messages()
        if messages:
            process_messages(messages)
        time.sleep(5)  # 每5秒检查一次
```

### 3. 批量处理
```python
with Consumer() as consumer:
    # 接收所有消息
    all_messages = []
    messages = consumer.receive_messages()
    while messages:
        all_messages.extend(messages)
        messages = consumer.receive_messages()
    
    print(f"总共收到 {len(all_messages)} 条消息")
```

## 要求

- Python 3.6+
- requests 库
- msgbroker 服务器正在运行
- 生产者已经发送了消息（否则队列为空）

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
consumer = Consumer(verify=False)
```

要信任证书，可运行：
```bash
# Windows
.\scripts\export-certificate.ps1 Trust

# Linux/Mac
./scripts/generate-certificate.sh trust
```