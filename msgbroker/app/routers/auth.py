from datetime import timedelta
from fastapi import APIRouter, HTTPException, status
from app.config import config
from app.auth import create_access_token
from app.models import LoginRequest, Token

router = APIRouter(prefix="/auth", tags=["authentication"])


@router.post("/login", response_model=Token)
async def login(request: LoginRequest):
    user = config.get_user(request.username)
    if not user or not config.verify_password(request.username, request.password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect username or password",
            headers={"WWW-Authenticate": "Bearer"},
        )
    access_token = create_access_token(
        data={"sub": request.username, "role": user.role}
    )
    return {"access_token": access_token, "token_type": "bearer"}
