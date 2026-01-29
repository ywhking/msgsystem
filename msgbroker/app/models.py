from pydantic import BaseModel, Field
from typing import List
from datetime import datetime


class Message(BaseModel):
    createTime: str = Field(..., description="创建时间，格式: YYYY-MM-DD HH:MM")
    action: str = Field(..., description="操作类型，如 buy/sell")
    stock: str = Field(..., description="股票代码")
    amount: int = Field(..., description="数量")


class MessageBatch(BaseModel):
    messages: List[Message]


class User(BaseModel):
    username: str
    password_hash: str
    role: str


class Token(BaseModel):
    access_token: str
    token_type: str


class TokenData(BaseModel):
    username: str = None
    role: str = None


class LoginRequest(BaseModel):
    username: str
    password: str
