# 消息系统 (Message System)

基于 RESTful API 的消息代理系统，包含生产者和消费者客户端。

## 项目结构

```
msgsystem/
├── docker-compose.yml       # Docker Compose 编排文件
├── msgbroker/              # 消息代理服务器 (FastAPI)
│   ├── Dockerfile          # 容器构建文件
│   ├── app/                # FastAPI 应用
│   └── config.json         # 配置文件
├── caddy/                  # HTTPS 反向代理
│   ├── Caddyfile           # Caddy 配置
│   ├── data/               # 证书数据
│   └── config/             # 配置存储
├── scripts/                # 工具脚本
│   ├── generate-certificate.sh   # Linux/Mac 证书脚本
│   └── export-certificate.ps1    # Windows 证书脚本
├── msgproducer/            # 生产者客户端
├── msgconsumer/            # 消费者客户端
├── demo.py                 # 完整演示脚本
└── README.md               # 本文档
```

## 快速开始

### 方式一：容器化部署 (推荐，提供 HTTPS)

```bash
# 启动所有服务 (msgbroker + Caddy HTTPS 代理)
docker-compose up -d

# 检查服务状态
docker-compose ps

# 查看日志
docker-compose logs -f
```

访问地址:
- HTTPS: https://localhost (自签名证书)
- API 文档: https://localhost/docs

### 方式二：本地运行

```bash
cd msgbroker
pip install -r requirements.txt
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

访问 API 文档: http://localhost:8000/docs

### 2. 安装客户端依赖

```bash
pip install requests
```

### 3. 运行演示

```bash
# 运行完整演示
python demo.py

# 或分别运行生产者和消费者示例
python msgproducer/example_producer.py
python msgconsumer/example_consumer.py
```

## 模块说明

### 消息代理服务器 (msgbroker)

基于 FastAPI 的 RESTful 消息代理，提供：
- JWT 认证和授权
- 基于角色的权限控制（生产者/消费者）
- 内存队列存储
- OpenAPI 文档

详细文档：`msgbroker/README.md`

### 生产者客户端 (msgproducer)

`Producer` 类提供：
- 自动连接和认证
- 消息发送功能
- 错误处理和重试
- 上下文管理器支持

```python
from msgproducer.producer import Producer

with Producer() as producer:
    messages = [{"createTime": "...", "action": "buy", "stock": "AAPL", "amount": 100}]
    result = producer.send_messages(messages)
```

详细文档：`msgproducer/README.md`

### 消费者客户端 (msgconsumer)

`Consumer` 类提供：
- 自动连接和认证
- 消息接收功能
- 队列监控支持
- 上下文管理器支持

```python
from msgconsumer.consumer import Consumer

with Consumer() as consumer:
    messages = consumer.receive_messages()
    for msg in messages:
        print(f"{msg['stock']}: {msg['action']} {msg['amount']}")
```

详细文档：`msgconsumer/README.md`

## 默认用户

系统包含两个默认用户：

| 用户名 | 密码 | 角色 | 权限 |
|--------|------|------|------|
| producer1 | hello | producer | 只能发送消息 |
| consumer1 | hello | consumer | 只能接收消息 |

## 消息格式

```json
{
  "messages": [
    {
      "createTime": "2026-01-28 10:30",
      "action": "buy",
      "stock": "AAPL",
      "amount": 100
    }
  ]
}
```

## API 接口

- `POST /auth/login` - 用户登录，获取 JWT token
- `POST /messages` - 生产者发送消息（需要生产者权限）
- `GET /messages` - 消费者接收消息（需要消费者权限）

## 使用示例

### 完整工作流程 (容器化部署)

1. **启动容器服务**
   ```bash
   docker-compose up -d
   ```

2. **生产者发送消息** (使用 HTTPS，禁用 SSL 验证)
   ```python
   from msgproducer.producer import Producer
   
   with Producer(verify=False) as producer:
       messages = [...]
       producer.send_messages(messages)
   ```

3. **消费者接收消息** (使用 HTTPS，禁用 SSL 验证)
   ```python
   from msgconsumer.consumer import Consumer
   
   with Consumer(verify=False) as consumer:
       messages = consumer.receive_messages()
       # 处理消息...
   ```

### 完整工作流程 (本地运行)

1. **启动服务器**
   ```bash
   cd msgbroker
   uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
   ```

2. **生产者发送消息** (使用 HTTP)
   ```python
   from msgproducer.producer import Producer
   
   with Producer(server_url="http://localhost:8000") as producer:
       messages = [...]
       producer.send_messages(messages)
   ```

3. **消费者接收消息** (使用 HTTP)
   ```python
   from msgconsumer.consumer import Consumer
   
   with Consumer(server_url="http://localhost:8000") as consumer:
       messages = consumer.receive_messages()
       # 处理消息...
   ```

### 自定义配置

```python
# 使用 HTTPS 和自签名证书 (容器化部署)
producer = Producer(
    server_url="https://localhost",
    username="producer1",
    password="hello",
    verify=False  # 禁用 SSL 验证
)

consumer = Consumer(
    server_url="https://localhost",
    username="consumer1",
    password="hello",
    verify=False  # 禁用 SSL 验证
)

# 使用 HTTP (本地运行)
producer = Producer(
    server_url="http://localhost:8000",
    username="producer1",
    password="hello"
    # verify 默认为 True
)

# 使用自定义证书文件
producer = Producer(
    server_url="https://your-domain.com",
    username="myproducer",
    password="mypassword",
    verify="/path/to/certificate.pem"  # 证书文件路径
)
```

## 错误处理

客户端包含基本的错误处理：
- 网络连接错误
- 认证失败
- 权限不足
- 服务器错误

建议在生产环境中添加额外的重试机制和日志记录。

## 许可证

MIT