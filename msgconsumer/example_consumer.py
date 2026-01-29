#!/usr/bin/env python3
"""
消费者示例脚本
演示如何使用 Consumer 类从消息代理接收消息
"""

import sys
import os

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from msgconsumer.consumer import Consumer
import time


def main():
    """主函数：演示消费者使用方法"""
    print("=== 消息消费者示例 ===")
    print("注意：请确保消息代理服务器正在运行，并且已有生产者发送了消息")

    # 方法1：使用 with 语句（推荐）
    print("\n1. 使用 with 语句自动管理连接:")
    print("   注意：使用 HTTPS 和自签名证书，禁用 SSL 验证")
    try:
        with Consumer(verify=False) as consumer:
            print("正在接收消息...")
            messages = consumer.receive_messages()

            if messages:
                print(f"收到 {len(messages)} 条消息:")
                for i, msg in enumerate(messages, 1):
                    print(f"  消息 {i}:")
                    print(f"    时间: {msg.get('createTime')}")
                    print(f"    操作: {msg.get('action')}")
                    print(f"    股票: {msg.get('stock')}")
                    print(f"    数量: {msg.get('amount')}")
            else:
                print("队列为空，没有收到消息")
                print("提示：请先运行生产者示例发送消息")

    except Exception as e:
        print(f"接收失败: {e}")

    # 方法2：手动管理连接
    print("\n2. 手动管理连接:")
    print("   注意：使用 HTTPS 和自签名证书，禁用 SSL 验证")
    consumer = None
    try:
        consumer = Consumer(verify=False)

        # 连接服务器
        if consumer.connect():
            # 接收消息
            messages = consumer.receive_messages()
            print(f"手动连接收到 {len(messages)} 条消息")

            # 显示消息详情（可选）
            for msg in messages[:3]:  # 最多显示前3条
                print(
                    f"  - {msg.get('stock')}: {msg.get('action')} {msg.get('amount')}"
                )
        else:
            print("连接失败")

    except Exception as e:
        print(f"操作失败: {e}")
    finally:
        if consumer:
            consumer.close()

    # 方法3：使用自定义配置
    print("\n3. 使用自定义配置:")
    try:
        # 可以指定不同的服务器地址、用户名和密码
        with Consumer(
            server_url="https://localhost",
            username="consumer1",
            password="hello",
            verify=False,  # 使用自签名证书时禁用验证
        ) as custom_consumer:
            print("使用自定义配置接收消息...")
            messages = custom_consumer.receive_messages()
            print(f"自定义配置收到 {len(messages)} 条消息")

    except Exception as e:
        print(f"自定义配置接收失败: {e}")

    # 方法4：模拟持续监控（可选）
    print("\n4. 模拟持续监控（按 Ctrl+C 停止）:")
    print("   注意：使用 HTTPS 和自签名证书，禁用 SSL 验证")
    try:
        with Consumer(verify=False) as monitor:
            print("开始监控消息队列...")
            for i in range(3):  # 只检查3次作为演示
                messages = monitor.receive_messages()
                if messages:
                    print(f"第 {i + 1} 次检查: 收到 {len(messages)} 条消息")
                else:
                    print(f"第 {i + 1} 次检查: 队列为空")

                if i < 2:  # 前两次等待
                    time.sleep(2)

    except KeyboardInterrupt:
        print("\n监控已停止")
    except Exception as e:
        print(f"监控失败: {e}")

    print("\n=== 示例完成 ===")


if __name__ == "__main__":
    main()
