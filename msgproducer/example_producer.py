#!/usr/bin/env python3
"""
生产者示例脚本
演示如何使用 Producer 类发送消息到消息代理
"""

import sys
import os

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from msgproducer.producer import Producer
from datetime import datetime


def main():
    """主函数：演示生产者使用方法"""
    print("=== 消息生产者示例 ===")

    # 方法1：使用 with 语句（推荐）
    print("\n1. 使用 with 语句自动管理连接:")
    print("   注意：使用 HTTPS 和自签名证书，禁用 SSL 验证")
    try:
        with Producer(verify=False) as producer:
            # 准备消息数据
            messages = [
                {
                    "createTime": datetime.now().strftime("%Y-%m-%d %H:%M"),
                    "action": "buy",
                    "stock": "000001.XSHE",
                    "amount": 1000,
                },
                {
                    "createTime": datetime.now().strftime("%Y-%m-%d %H:%M"),
                    "action": "sell",
                    "stock": "000002.XSHE",
                    "amount": 500,
                },
            ]

            print(f"发送 {len(messages)} 条消息...")
            result = producer.send_messages(messages)
            print(f"发送成功: {result}")

    except Exception as e:
        print(f"发送失败: {e}")

    # 方法2：手动管理连接
    print("\n2. 手动管理连接:")
    print("   注意：使用 HTTPS 和自签名证书，禁用 SSL 验证")
    producer = None
    try:
        producer = Producer(verify=False)

        # 连接服务器
        if producer.connect():
            # 发送单条消息
            message = {
                "createTime": datetime.now().strftime("%Y-%m-%d %H:%M"),
                "action": "hold",
                "stock": "000003.XSHE",
                "amount": 200,
            }

            print(f"发送消息: {message}")
            result = producer.send_messages([message])
            print(f"发送结果: {result}")
        else:
            print("连接失败")

    except Exception as e:
        print(f"操作失败: {e}")
    finally:
        if producer:
            producer.close()

    # 方法3：使用自定义配置
    print("\n3. 使用自定义配置:")
    try:
        # 可以指定不同的服务器地址、用户名和密码
        with Producer(
            server_url="https://localhost",
            username="producer1",
            password="hello",
            verify=False,  # 使用自签名证书时禁用验证
        ) as custom_producer:
            custom_messages = [
                {
                    "createTime": "2026-01-28 10:30",
                    "action": "buy",
                    "stock": "AAPL",
                    "amount": 50,
                }
            ]

            result = custom_producer.send_messages(custom_messages)
            print(f"自定义配置发送成功: {result}")

    except Exception as e:
        print(f"自定义配置发送失败: {e}")

    print("\n=== 示例完成 ===")


if __name__ == "__main__":
    main()
