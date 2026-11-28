---
name: py-stripe-backend
description: "Apply Stripe Python backend rules for StripeClient, ExpandableField typing, pagination, and disputed charges. Use when writing or reviewing Python that calls the Stripe SDK: type the client as StripeClient and pass API parameters in params=, cast ExpandableField values to the concrete resource (for example PaymentIntent), import Stripe types from the top-level package, read attributes directly and assert them, iterate complete lists with auto_paging_iter, and read a disputed charge's amount from the dispute's balance_transactions."
---

# Stripe Python backend

Use these rules for Python that calls the Stripe SDK. The generic ban on `cast(object, ...)` already lives in `instructions.md`. The cast rule below is how to type a Stripe `ExpandableField`.

Assume a `StripeClient` instance named `stripe_client` is already constructed.

## StripeClient and `params=`

Type every parameter and attribute that holds the client as `StripeClient`.

Call services on `stripe_client.v1`. Pass API parameters as one dictionary on the `params=` keyword. Resource ids stay positional. Put per-request options (`stripe_account`, `idempotency_key`) in `options=`.

```python
from stripe import Charge, PaymentIntent, StripeClient


def create_payment_intent(stripe_client: StripeClient) -> PaymentIntent:
    "Create a PaymentIntent through StripeClient"

    return stripe_client.v1.payment_intents.create(
        params={
            "amount": 2000,
            "currency": "usd",
            "automatic_payment_methods": {"enabled": True},
        },
    )


def retrieve_connected_charge(
    stripe_client: StripeClient,
    charge_id: str,
    connected_account_id: str,
) -> Charge:
    "Retrieve a charge on a connected account"

    return stripe_client.v1.charges.retrieve(
        charge_id,
        params={"expand": ["customer"]},
        options={"stripe_account": connected_account_id},
    )
```

`stripe_client.charges` and `stripe_client.prices` are deprecated aliases of `stripe_client.v1.charges` and `stripe_client.v1.prices`. New code uses `v1`.

Replace module-level `stripe.*` calls and flat keyword arguments with `StripeClient` and `params=`:

```python
import stripe

stripe.api_key = api_key
stripe.PaymentIntent.create(amount=2000, currency="usd")

stripe_client.v1.payment_intents.create(amount=2000, currency="usd")
```

## Top-level imports

Import resource classes from the top-level `stripe` package:

```python
from stripe import (
    BalanceTransaction,
    Charge,
    Customer,
    Dispute,
    PaymentIntent,
    Price,
    StripeClient,
)
```

A type that Stripe only exports from a public namespace is imported from that namespace:

```python
from stripe.checkout import Session
```

A private module is one whose name starts with `_`, and `stripe.api_resources` is the legacy package. Replace imports like these:

```python
from stripe._charge import Charge
from stripe.checkout._session import Session
from stripe.api_resources.payment_intent import PaymentIntent
```

## Cast `ExpandableField` to the concrete type

An expandable attribute is an `ExpandableField[T]`, defined as `str | T`. With `expand`, the runtime value is the resource, and the annotation stays the union. Cast it to the resource class you expanded, such as `PaymentIntent`, `Charge`, or `Customer`.

```python
from typing import cast

from stripe import PaymentIntent, StripeClient


def payment_intent_for_session(
    stripe_client: StripeClient,
    session_id: str,
) -> PaymentIntent:
    "Return the expanded PaymentIntent on a Checkout Session"

    session = stripe_client.v1.checkout.sessions.retrieve(
        session_id,
        params={"expand": ["payment_intent"]},
    )

    payment_intent = session.payment_intent
    assert payment_intent is not None

    return cast(PaymentIntent, payment_intent)
```

`cast(object, session.payment_intent)` drops the resource type. Cast to the expanded class, and only after that field is listed in `expand`. An unexpanded value is the id string.

## Direct attribute access

Read Stripe attributes by name and `assert` the value is present. Use this for every Stripe object.

```python
customer = session.customer
assert customer is not None

latest_charge = payment_intent.latest_charge
assert latest_charge is not None

disputed_charge = dispute.charge
assert disputed_charge is not None
```

`getattr(session, "customer", None)` hides a typo and drops the attribute's type. The attribute exists on the class. Missing data is `None`, which `assert` checks.

## Pagination

Iterating a list result yields only the current page (`data`). The default page size is 10 and the maximum is 100. When the loop must see every match, call `auto_paging_iter()`:

```python
price_ids: list[str] = []

for price in stripe_client.v1.prices.list(
    params={"active": True, "limit": 100}
).auto_paging_iter():
    price_ids.append(price.id)
```

That call is `stripe_client.prices.list(params={...}).auto_paging_iter()` on `stripe_client.v1.prices`. `limit` belongs inside `params`.

This loop stops after the first page. Keep it only when a single page is intentional:

```python
for price in stripe_client.v1.prices.list(params={"active": True}):
    price_ids.append(price.id)
```

## Disputed charges

`amount_refunded` is `0` when a charge is disputed. A dispute is not a refund, so Stripe leaves `amount_refunded` at `0` and `refunded` false unless a refund was also created. `charge.disputed` is the flag that funds were questioned. `charge.balance_transaction` excludes disputes.

The dispute amount lives on the dispute object's `balance_transactions`. The current `Charge` resource has no embedded dispute. Load disputes for that charge and read those balance transactions:

```python
from stripe import Charge, StripeClient


def withdrawn_dispute_amount(stripe_client: StripeClient, charge: Charge) -> int:
    "Cents withdrawn for disputes on this charge"

    assert charge.disputed

    withdrawn = 0

    for dispute in stripe_client.v1.disputes.list(
        params={"charge": charge.id}
    ).auto_paging_iter():
        for balance_transaction in dispute.balance_transactions:
            # A withdrawal is a negative amount
            # A won dispute adds a positive reinstatement
            if balance_transaction.amount < 0:
                withdrawn += -balance_transaction.amount

    return withdrawn
```

Each entry is a `BalanceTransaction` with `type` `adjustment`:

- A negative `amount` is the disputed funds withdrawn from the Stripe balance. The absolute value is the dispute amount, in the balance transaction's currency.
- `fee` on that transaction is the dispute fee. It is separate from `amount`.
- A later positive `amount` reinstates the withdrawn funds when the dispute is won. Summing negative `amount` values keeps the original dispute amount. Summing `net` is the account impact, including the fee and any reinstatement.
- `balance_transactions` is empty while the dispute is still an inquiry (`warning_needs_response` and the other `warning_*` statuses), because Stripe has not withdrawn funds yet.

`Dispute.amount` is the disputed face value in the charge currency. It omits the fee and stays unchanged when funds are reinstated. Use `balance_transactions` for the amount that moved.
