---
name: py-app-stripe-checkout
description: "Implement FastAPI Stripe Checkout in four steps: create a Checkout Session when the user opens checkout, save a pending order immediately before the Stripe handoff, complete the order on the return redirect, and re-check status on the confirmation page. Use when adding or changing Stripe Checkout (`ui_mode: custom`), pending orders keyed by checkout session id, the `{CHECKOUT_SESSION_ID}` return URL, or the paid and confirmation handlers."
---

# Stripe Checkout

A Stripe Checkout implementation takes four steps:

1. Create a checkout session. This happens when the user visits the checkout page.
2. Create a pending order. This happens right before the user is sent to Stripe.
3. Complete the order. This happens when the user is redirected back to the app after payment.
4. Check the order status. This happens when the user visits the confirmation page, which can happen multiple times.

Keep this control flow when adapting the example to another app. Replace the sample price and the order fields marked "and other fields" with the app's real price and model. Keep the session-status checks, the return URL construction, and the duplicate checkout-session behavior.

## Rules

- Create the Checkout Session with `ui_mode` `custom` and `mode` `payment`. Return `session.client_secret` to the checkout page.
- Set `return_url` to the absolute URL of the complete route plus `?session_id={CHECKOUT_SESSION_ID}`. `{CHECKOUT_SESSION_ID}` is a placeholder Stripe replaces with the real session id. Do not use `include_query_params`, because that Stripe template variable is escaped. `request` is required so `request.url_for(...)` can build an absolute URL.
- Save the pending order immediately before handing the user to Stripe. This endpoint can run multiple times if Stripe's form submission returns an error. Assume the user is always redirected back: many payment methods require a redirect to a confirmation page, and this flow relies on that redirect.
- The database schema ensures duplicate Stripe checkout session ids never happen. If an order already exists for that session id, update it (email and the other order fields) instead of inserting another row.
- Before saving, retrieve the Checkout Session and require `status == "open"`. Otherwise return HTTP 400 with detail `Your checkout session has expired. Please refresh the page and try again.`
- On the return route, retrieve the session and require `status == "complete"`. Otherwise return HTTP 404. Load the order by `stripe_checkout_session_id`, set `order.status` to `OrderState.paid`, save it, and redirect to `{origin_url}/screening/{order.screening_id}/confirmation/{session_id}`.
- The confirmation page can be visited more than once. Retrieve the session with the distribution-scoped client (`distribution.stripe_client()`), not the module-level `stripe_client` used by the earlier routes. Require `status == "complete"`, or return HTTP 400 with detail `Checkout is not complete`. Then load the order by checkout session id and return `order.id`.
- The sample confirmation handler references `distribution` directly. If that name is not already in scope, inject it the same way the pending route does: `Depends(get_distribution_by_host)`. Do not switch confirmation back to the module-level client.
- Mount the router with `public_api_app.include_router(screening_api_app)`.

## Example

```python
from .configuration import stripe_client, origin_url


@screening_api_app.post("/")
def create_order_session(
    request: Request,
) -> str:
    """
    Creates a checkout session. This happens after the user visits
    the checkout page.
    """
    session = stripe_client.v1.checkout.sessions.create(
        params={
            "ui_mode": "custom",
            "line_items": [
                {
                    "price": "price_123",
                    "quantity": 1,
                }
            ],
            "mode": "payment",
            # CHECKOUT_SESSION_ID is a placeholder for the actual session id, which is replaced by Stripe
            # cannot use include_query_params because the Stripe checkout template variable is escaped
            "return_url": (
                # `request` required for abs URL generation
                str(request.url_for("complete_ticket_purchase"))
                + "?session_id={CHECKOUT_SESSION_ID}"
            ),
        }
    )

    return session.client_secret


class PendingOrderRequest(BaseModel):
    stripe_checkout_session_id: str

    email: str
    # and other fields...


@screening_api_app.post("/pending")
def create_pending_order(
    data: PendingOrderRequest,
    distribution: Distribution = Depends(get_distribution_by_host),
) -> TypeID:
    """
    Right before we pass off the user to Stripe, we save all order information.

    This can happen multiple times if there is a form submission error with Stripe.

    This pending step is in place largely because many payment methods require a redirect to a confirmation page,
    so we assume we'll always be redirected.

    The database schema ensures duplicate stripe checkout session ids never happen.
    """

    # let's validate the stripe checkout session id is real
    stripe_session = stripe_client.v1.checkout.sessions.retrieve(
        data.stripe_checkout_session_id
    )

    if stripe_session.status != "open":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Your checkout session has expired. Please refresh the page and try again.",
        )

    order = Order.one_or_none(
        stripe_checkout_session_id=data.stripe_checkout_session_id
    )

    if order:
        order.email = data.email
        # ...and other fields...
        order.save()
    else:
        order = Order(
            stripe_checkout_session_id=data.stripe_checkout_session_id,
            email=data.email,
        ).save()

    return order.id


@screening_api_app.get("/complete")
def complete_ticket_purchase(
    request: Request,
    session_id: str = Query(),
):
    stripe_session = stripe_client.v1.checkout.sessions.retrieve(session_id)

    if stripe_session.status != "complete":
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND)

    order = Order.one(stripe_checkout_session_id=session_id)

    order.status = OrderState.paid
    order.save()

    redirect_url = (
        f"{origin_url}/screening/{order.screening_id}/confirmation/{session_id}"
    )
    return RedirectResponse(url=redirect_url)


@screening_api_app.get("/confirmation")
def ticket_purchase_status(
    request: Request,
    stripe_checkout_session_id: str = Query(),
    screening_id: TypeID = Query(),
) -> str:
    stripe_client = distribution.stripe_client()
    stripe_session = stripe_client.v1.checkout.sessions.retrieve(
        stripe_checkout_session_id
    )

    if stripe_session.status != "complete":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Checkout is not complete",
        )

    order = Order.one(stripe_checkout_session_id=stripe_checkout_session_id)
    return order.id


public_api_app.include_router(screening_api_app)
```
