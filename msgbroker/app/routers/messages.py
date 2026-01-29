from fastapi import APIRouter, Depends
from app.dependencies import require_producer, require_consumer
from app.queue_service import message_queue
from app.models import MessageBatch

router = APIRouter(prefix="/messages", tags=["messages"])


@router.post("")
async def send_messages(
    batch: MessageBatch,
    user = Depends(require_producer)
):
    message_queue.add_messages(batch.messages)
    return {"status": "success", "messages_added": len(batch.messages)}


@router.get("")
async def receive_messages(
    user = Depends(require_consumer)
):
    messages = message_queue.get_all_messages()
    return {"messages": messages}
