"""Authentication middleware placeholder."""

from __future__ import annotations

from starlette.middleware.base import BaseHTTPMiddleware, RequestResponseEndpoint
from starlette.requests import Request
from starlette.responses import Response

from app.utils.logger import get_logger

logger = get_logger(__name__)


class AuthenticationMiddleware(BaseHTTPMiddleware):
    """Attach auth context to requests.

    TODO: Extract JWT, validate, and set request.state.user.
    """

    async def dispatch(self, request: Request, call_next: RequestResponseEndpoint) -> Response:
        # TODO: Parse Authorization header and populate request.state.user
        request.state.user = None
        return await call_next(request)


class AuthorizationMiddleware(BaseHTTPMiddleware):
    """Enforce route-level authorization.

    TODO: Integrate with permissions module for RBAC checks.
    """

    async def dispatch(self, request: Request, call_next: RequestResponseEndpoint) -> Response:
        return await call_next(request)
