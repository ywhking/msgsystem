from collections import deque
from typing import List
from app.models import Message


class MessageQueue:
    def __init__(self):
        self._queue = deque()

    def add_message(self, message: Message):
        self._queue.append(message)

    def add_messages(self, messages: List[Message]):
        self._queue.extend(messages)

    def get_all_messages(self) -> List[Message]:
        messages = list(self._queue)
        self._queue.clear()
        return messages

    def size(self) -> int:
        return len(self._queue)


message_queue = MessageQueue()
