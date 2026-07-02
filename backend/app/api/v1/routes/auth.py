from fastapi import APIRouter

from app.auth.jwt import create_access_token
from app.schemas.auth import LoginRequest, TokenResponse

router = APIRouter()


@router.post("/login", response_model=TokenResponse)
async def login(payload: LoginRequest) -> TokenResponse:
    # TODO: Validate credentials against Users table.
    token = create_access_token(subject=payload.email)
    return TokenResponse(access_token=token)
