from fastapi import Depends, HTTPException, status


def get_current_user():
    # TODO: Decode JWT, fetch user, and attach request context.
    raise HTTPException(status_code=status.HTTP_501_NOT_IMPLEMENTED, detail="Not implemented")


def require_manager_or_super_admin(user=Depends(get_current_user)):
    # TODO: Enforce RBAC for transcript and analytics visibility.
    return user
