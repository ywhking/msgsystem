# Message Broker

一个简单的消息代理系统，采用生产者和消费者模式，消息保存在先进先出队列中。

## 功能特性

- 生产者通过 RESTful 接口发送消息
- 消费者通过 RESTful 接口接收消息
- JWT 认证和授权
- 基于角色的权限控制（生产者/消费者）
- 内存队列存储

## 安装

1. 克隆仓库
2. 创建虚拟环境：`python -m venv venv`
3. 激活虚拟环境：
   - Windows: `venv\Scripts\activate`
   - Linux/Mac: `source venv/bin/activate`
4. 安装依赖：`pip install -r requirements.txt`

## 配置

1. 复制 `config.json` 并根据需要修改：
   - `users`: 用户列表，包含用户名、密码哈希和角色
   - `jwt_secret`: JWT 密钥（生产环境请修改）
   - `jwt_expiry_minutes`: JWT 过期时间（分钟）

2. 生成密码哈希：
   ```python
   import hashlib
   password = "your_password"
   hash = hashlib.sha256(password.encode()).hexdigest()
   print(hash)
   ```

## 运行

启动服务器：
```bash
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

访问 API 文档：http://localhost:8000/docs

## API 接口

### 认证

- `POST /auth/login` - 用户登录，获取 JWT token

### 消息

- `POST /messages` - 生产者发送消息（需要生产者权限）
- `GET /messages` - 消费者接收消息（需要消费者权限）

## 消息格式

```json
{
  "messages": [
    {
      "createTime": "2026-01-10 14:10",
      "action": "buy",
      "stock": "000867.XSHE",
      "amount": 1000
    }
  ]
}
```

## 用户角色

- **producer**: 只能发送消息
- **consumer**: 只能接收消息

## 默认用户

配置文件中包含两个默认用户：

- 用户名: `producer1`，密码: `hello`，角色: `producer`
- 用户名: `consumer1`，密码: `hello`，角色: `consumer`

密码哈希为 SHA-256("hello")。

## 许可证

MIT
