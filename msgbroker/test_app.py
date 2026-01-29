import sys
sys.path.insert(0, '.')
from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)


def test_login():
    # Test producer login
    response = client.post("/auth/login", json={"username": "producer1", "password": "hello"})
    assert response.status_code == 200
    data = response.json()
    assert "access_token" in data
    producer_token = data["access_token"]
    
    # Test consumer login
    response = client.post("/auth/login", json={"username": "consumer1", "password": "hello"})
    assert response.status_code == 200
    data = response.json()
    assert "access_token" in data
    consumer_token = data["access_token"]
    
    return producer_token, consumer_token


def test_producer_send_messages(producer_token):
    headers = {"Authorization": f"Bearer {producer_token}"}
    messages = {
        "messages": [
            {
                "createTime": "2026-01-10 14:10",
                "action": "buy",
                "stock": "000867.XSHE",
                "amount": 1000
            },
            {
                "createTime": "2026-01-10 14:11",
                "action": "sell",
                "stock": "000869.XSHE",
                "amount": 500
            }
        ]
    }
    response = client.post("/messages", json=messages, headers=headers)
    assert response.status_code == 200
    data = response.json()
    assert data["status"] == "success"
    assert data["messages_added"] == 2


def test_consumer_receive_messages(consumer_token):
    headers = {"Authorization": f"Bearer {consumer_token}"}
    response = client.get("/messages", headers=headers)
    assert response.status_code == 200
    data = response.json()
    assert "messages" in data
    messages = data["messages"]
    assert len(messages) == 2
    assert messages[0]["stock"] == "000867.XSHE"
    assert messages[1]["stock"] == "000869.XSHE"


def test_permission_denied():
    # Producer cannot receive messages
    response = client.post("/auth/login", json={"username": "producer1", "password": "hello"})
    producer_token = response.json()["access_token"]
    headers = {"Authorization": f"Bearer {producer_token}"}
    response = client.get("/messages", headers=headers)
    assert response.status_code == 403
    
    # Consumer cannot send messages
    response = client.post("/auth/login", json={"username": "consumer1", "password": "hello"})
    consumer_token = response.json()["access_token"]
    headers = {"Authorization": f"Bearer {consumer_token}"}
    messages = {"messages": []}
    response = client.post("/messages", json=messages, headers=headers)
    assert response.status_code == 403


if __name__ == "__main__":
    print("Running tests...")
    try:
        producer_token, consumer_token = test_login()
        print("OK Login test passed")
        test_producer_send_messages(producer_token)
        print("OK Producer send messages test passed")
        test_consumer_receive_messages(consumer_token)
        print("OK Consumer receive messages test passed")
        test_permission_denied()
        print("OK Permission denied test passed")
        print("All tests passed!")
    except AssertionError as e:
        print(f"Test failed: {e}")
        sys.exit(1)
