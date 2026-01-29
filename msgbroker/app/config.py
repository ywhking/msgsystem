import json
import os
from typing import Dict, List
from app.models import User


CONFIG_FILE = "config.json"


class Config:
    def __init__(self):
        self.users: Dict[str, User] = {}
        self.jwt_secret: str = ""
        self.jwt_expiry_minutes: int = 30
        self.load()

    def load(self):
        if not os.path.exists(CONFIG_FILE):
            raise FileNotFoundError(f"Config file {CONFIG_FILE} not found")
        with open(CONFIG_FILE, "r", encoding="utf-8") as f:
            data = json.load(f)
        self.jwt_secret = data.get("jwt_secret", "your-secret-key-change-in-production")
        self.jwt_expiry_minutes = data.get("jwt_expiry_minutes", 30)
        for user_data in data.get("users", []):
            user = User(**user_data)
            self.users[user.username] = user

    def get_user(self, username: str) -> User:
        return self.users.get(username)

    def verify_password(self, username: str, password: str) -> bool:
        user = self.get_user(username)
        if not user:
            return False
        import hashlib
        password_hash = hashlib.sha256(password.encode()).hexdigest()
        return password_hash == user.password_hash


config = Config()
