"""Executive customer list endpoints."""

from __future__ import annotations

from fastapi import APIRouter, Depends

from app.auth.dependencies import RequireExecutive
from app.core.dependencies import get_meeting_service
from app.models.entities import User
from app.schemas.base import CommonResponse
from app.schemas.customer import CreateCustomerRequest, CustomerResponse
from app.services.meeting_service import MeetingService

router = APIRouter(prefix="/customers", tags=["Customers"])


@router.get("", response_model=CommonResponse[list[CustomerResponse]])
async def list_assigned_customers(
    user: User = Depends(RequireExecutive),
    meeting_service: MeetingService = Depends(get_meeting_service),
) -> CommonResponse[list[CustomerResponse]]:
    customers = meeting_service.list_assigned_customers(user)
    data = [
        CustomerResponse(
            id=customer.id,
            customer_code=customer.customer_code,
            name=customer.name,
            phone=customer.phone,
            email=customer.email,
            address=customer.address,
            city=customer.city,
            state=customer.state,
        )
        for customer in customers
    ]
    return CommonResponse(message="Customers loaded", data=data)


@router.post("", response_model=CommonResponse[CustomerResponse])
async def create_customer(
    payload: CreateCustomerRequest,
    user: User = Depends(RequireExecutive),
    meeting_service: MeetingService = Depends(get_meeting_service),
) -> CommonResponse[CustomerResponse]:
    customer = meeting_service.create_customer(user, payload)
    return CommonResponse(message="Customer created", data=customer)
