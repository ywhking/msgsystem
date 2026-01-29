import requests
import json
import warnings
from typing import List, Dict, Any, Optional, Union
from datetime import datetime


class Producer:
    def __init__(
        self,
        server_url: str = "https://localhost",
        username: str = "producer1",
        password: str = "hello",
        verify: Union[bool, str] = True,
    ):
        self.server_url = server_url
        self.username = username
        self.password = password
        self.verify = verify
        self.token: Optional[str] = None
        self.session = requests.Session()

        # 配置会话
        self.session.verify = verify

        # 警告：如果使用 HTTP 但启用了 SSL 验证
        if server_url.startswith("http://") and verify:
            warnings.warn(
                "使用 HTTP 协议但启用了 SSL 验证，建议使用 HTTPS 或禁用验证",
                UserWarning,
            )

        # 提示：如果禁用 SSL 验证
        if verify is False:
            warnings.warn("SSL 验证已禁用，不建议在生产环境中使用", UserWarning)
            # 禁用 SSL 警告
            import urllib3

            urllib3.disable_warnings(urllib3.exceptions.InsecureRequestWarning)

    def connect(self) -> bool:
        """连接到消息代理服务器并获取认证令牌"""
        try:
            login_url = f"{self.server_url}/auth/login"
            payload = {"username": self.username, "password": self.password}

            response = self.session.post(login_url, json=payload)
            response.raise_for_status()

            data = response.json()
            self.token = data.get("access_token")

            if self.token:
                print(f"连接成功，用户: {self.username}")
                return True
            else:
                print("登录失败：未收到令牌")
                return False

        except requests.exceptions.RequestException as e:
            print(f"连接失败：{e}")
            return False
        except json.JSONDecodeError as e:
            print(f"响应解析失败：{e}")
            return False

    def send_messages(self, messages: List[Dict[str, Any]]) -> Dict[str, Any]:
        """发送消息到服务器

        Args:
            messages: 消息列表，每条消息应包含 createTime, action, stock, amount 字段

        Returns:
            服务器响应数据
        """
        if not self.token:
            raise ValueError("未连接，请先调用 connect() 方法")

        try:
            messages_url = f"{self.server_url}/messages"
            headers = {
                "Authorization": f"Bearer {self.token}",
                "Content-Type": "application/json",
            }

            payload = {"messages": messages}
            response = self.session.post(messages_url, json=payload, headers=headers)
            response.raise_for_status()

            return response.json()

        except requests.exceptions.RequestException as e:
            print(f"发送消息失败：{e}")
            if e.response is not None:
                if e.response.status_code == 403:
                    print("权限不足：当前用户没有生产者权限")
                elif e.response.status_code == 401:
                    print("认证失效：请重新连接")
            raise

    def close(self):
        """关闭连接，清理资源"""
        self.session.close()
        self.token = None
        print("连接已关闭")

    def __enter__(self):
        self.connect()
        return self

    def __exit__(self, exc_type, exc_val, exc_tb):
        self.close()
