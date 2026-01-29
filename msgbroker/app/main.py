from fastapi import FastAPI
from app.routers import auth, messages

app = FastAPI(title="Message Broker", description="A simple message broker for producers and consumers")

app.include_router(auth.router)
app.include_router(messages.router)


@app.get("/")
async def root():
    return {"message": "Message Broker API"}


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
