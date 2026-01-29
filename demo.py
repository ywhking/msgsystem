#!/usr/bin/env python3
"""
消息系统演示脚本
展示完整的生产者-消费者工作流程
"""

import sys
import os
import time
from datetime import datetime

# 添加当前目录到路径，以便导入模块
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))


def check_server_running():
    """检查消息代理服务器是否运行"""
    import requests
    import warnings

    # 禁用 SSL 警告（自签名证书）
    warnings.filterwarnings("ignore", message="Unverified HTTPS request")

    # 首先尝试 HTTPS (通过 Caddy)
    try:
        response = requests.get("https://localhost", timeout=2, verify=False)
        if response.status_code == 200:
            return True, "https"
    except:
        pass

    # 然后尝试 HTTP (直接访问 msgbroker)
    try:
        response = requests.get("http://localhost:8000", timeout=2)
        if response.status_code == 200:
            return True, "http"
    except:
        pass

    return False, None


def run_demo():
    """运行完整演示"""
    print("=== 消息系统完整演示 ===\n")

    # 检查服务器
    print("1. 检查消息代理服务器...")
    is_running, protocol = check_server_running()
    if is_running:
        if protocol == "https":
            print("   [OK] 服务器正在运行 (https://localhost)")
            print("   提示：通过 Caddy 容器提供 HTTPS")
        else:
            print("   [OK] 服务器正在运行 (http://localhost:8000)")
            print("   提示：直接访问 msgbroker，建议使用容器化部署")
    else:
        print("   [FAIL] 服务器未运行")
        print("\n请选择启动方式:")
        print("  A. 容器化部署 (推荐):")
        print("      docker-compose up -d")
        print("      访问: https://localhost")
        print("  B. 本地运行:")
        print("      cd msgbroker")
        print("      uvicorn app.main:app --reload --host 0.0.0.0 --port 8000")
        print("      访问: http://localhost:8000")
        return

    print("\n2. 导入生产者和消费者模块...")
    try:
        from msgproducer.producer import Producer
        from msgconsumer.consumer import Consumer

        print("   [OK] 模块导入成功")
    except ImportError as e:
        print(f"   [FAIL] 模块导入失败: {e}")
        return

    # 根据协议配置客户端
    if protocol == "https":
        server_url = "https://localhost"
        verify_ssl = False  # 自签名证书，禁用验证
        print(f"   使用 HTTPS 连接: {server_url} (SSL 验证已禁用)")
    else:
        server_url = "http://localhost:8000"
        verify_ssl = True
        print(f"   使用 HTTP 连接: {server_url}")

    print("\n3. 生产者发送消息...")
    producer = None
    consumer = None

    try:
        # 创建生产者并发送消息
        producer = Producer(server_url=server_url, verify=verify_ssl)
        if producer.connect():
            # 准备测试消息
            test_messages = [
                {
                    "createTime": datetime.now().strftime("%Y-%m-%d %H:%M"),
                    "action": "buy",
                    "stock": "AAPL",
                    "amount": 100,
                },
                {
                    "createTime": datetime.now().strftime("%Y-%m-%d %H:%M"),
                    "action": "sell",
                    "stock": "GOOGL",
                    "amount": 50,
                },
                {
                    "createTime": datetime.now().strftime("%Y-%m-%d %H:%M"),
                    "action": "hold",
                    "stock": "MSFT",
                    "amount": 75,
                },
            ]

            print(f"   发送 {len(test_messages)} 条测试消息...")
            result = producer.send_messages(test_messages)
            print(f"   [OK] 发送成功: {result}")
        else:
            print("   [FAIL] 生产者连接失败")
            return

    except Exception as e:
        print(f"   [FAIL] 生产者发送失败: {e}")
        return

    finally:
        if producer:
            producer.close()

    print("\n4. 消费者接收消息...")
    try:
        # 创建消费者并接收消息
        consumer = Consumer(server_url=server_url, verify=verify_ssl)
        if consumer.connect():
            print("   正在接收消息...")
            messages = consumer.receive_messages()

            if messages:
                print(f"   [OK] 收到 {len(messages)} 条消息:")
                for i, msg in enumerate(messages, 1):
                    print(
                        f"     消息{i}: {msg['stock']} - {msg['action']} {msg['amount']}股"
                    )
            else:
                print("   [FAIL] 没有收到消息（队列可能为空）")
        else:
            print("   [FAIL] 消费者连接失败")

    except Exception as e:
        print(f"   [FAIL] 消费者接收失败: {e}")

    finally:
        if consumer:
            consumer.close()

    print("\n5. 使用上下文管理器演示...")
    print("   使用 with 语句自动管理连接:")

    try:
        with (
            Producer(server_url=server_url, verify=verify_ssl) as p,
            Consumer(server_url=server_url, verify=verify_ssl) as c,
        ):
            # 发送一条新消息
            new_message = {
                "createTime": datetime.now().strftime("%Y-%m-%d %H:%M"),
                "action": "buy",
                "stock": "TSLA",
                "amount": 25,
            }

            print("     发送 Tesla 消息...")
            p.send_messages([new_message])
            print("     接收最新消息...")
            msgs = c.receive_messages()

            # 显示最新消息
            if msgs:
                latest = msgs[-1]  # 获取最后一条消息
                print(
                    f"     [OK] 最新消息: {latest['stock']} - {latest['action']} {latest['amount']}股"
                )
            else:
                print("     [FAIL] 没有收到消息")

    except Exception as e:
        print(f"     [FAIL] 上下文管理器演示失败: {e}")

    print("\n=== 演示完成 ===")
    print("\n下一步:")
    print("  1. 运行生产者示例: python msgproducer/example_producer.py")
    print("  2. 运行消费者示例: python msgconsumer/example_consumer.py")
    print("  3. 查看 API 文档: http://localhost:8000/docs")


def quick_test():
    """快速测试（不依赖服务器）"""
    print("\n=== 快速测试（检查模块） ===")

    # 检查模块是否存在
    modules = [
        ("msgproducer.producer", "生产者模块"),
        ("msgconsumer.consumer", "消费者模块"),
    ]

    all_ok = True
    for module_name, description in modules:
        try:
            __import__(module_name)
            print(f"  [OK] {description}: 存在")
        except ImportError:
            print(f"  [FAIL] {description}: 不存在")
            all_ok = False

    if all_ok:
        print("\n模块结构完整，可以开始使用。")
    else:
        print("\n模块不完整，请检查文件结构。")

    print(f"\n当前目录: {os.getcwd()}")
    print(f"Python 路径: {sys.path[:3]}")  # 显示前3个路径


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--test":
        quick_test()
    else:
        run_demo()
