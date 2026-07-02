from fastapi import APIRouter, Depends

from app.auth.dependencies import require_manager_or_super_admin

router = APIRouter(dependencies=[Depends(require_manager_or_super_admin)])


@router.get("/dashboard")
async def dashboard() -> dict[str, str]:
    # TODO: Provide analytics aggregates and executive live status.
    return {"status": "manager dashboard placeholder"}


@router.get("/transcripts")
async def transcripts() -> dict[str, str]:
    # TODO: Return transcript list for manager and super admin only.
    return {"status": "transcripts placeholder"}
