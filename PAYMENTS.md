# SAFRA v6.1 payment integration — isolated development
Status: adapters only, NOT deployed, NOT connected to a merchant, no real charges.
Existing v6-cloud-pilot and Netlify production remain unchanged.

## Decisions
Kaspi Pay: use the restaurant's own official remote payment link (different per outlet). Show immutable order total and reference; customer enters amount. Cashier checks actual Kaspi Pay transaction and fiscal receipt. No unverified callback, customer screenshot or redirect marks payment paid.
Halyk ePay: use bank-hosted payment page (rather than collecting card details or requiring customer phone/email for invoice link API). Sandbox adapter generates an operation token server-side, using trusted order total, invoice and secret; verifies status via bank API. No real paid state can be set by this module. Bank-specific test credentials must be supplied via secure runtime config; never publish merchant secrets or card data.

## Before deployment
1. Add private payment attempt storage with unique provider invoice (last six digits unique for the terminal), environment, order, immutable amount, random secret, status and unique transaction reference. Lock order/attempt, ensure one active payment method per order; safe retries and expiry/reconciliation before switching method. Never cancel while bank charge is unresolved.
2. Deploy authenticated / rate-limited token and status endpoints, with table/order access validation. Treat callback and return page only as signals to fetch authoritative status. Do not echo callback payloads, tokens or card data into logs. Keep sandbox completely separate from production paid state.
3. Run actual Halyk sandbox on an isolated test order; check successful charge, declined payment, timeout, duplicate callback, mismatch, refund and retry. Current tests use mock fetch only.
4. Obtain the chosen restaurant's merchant agreement and approved terminal. Confirm Halyk domain/hosting requirements and local data residency, fiscal receipt, refunds and commission conditions. Implement production reconciliation, amount and terminal checks, audit trail; confirm fiscalization with the venue. Never submit real customer payments during development.
5. Add checkout method selector and admin payment settings only after backend gates. No production change yet.

Official references:
- https://guide.kaspi.kz/partner/ru/pos/payments/remote/q2021
- https://guide.kaspi.kz/partner/ru/pos/payments/remote/q2022
- https://epayment.kz/ru/docs-new/platezhnaya-stranica
- https://dev-epay-landing.epayment.kz/ru/docs/platezhnaya-stranica
- https://epayment.kz/docs/check-status-payment
- https://epayment.kz/ru/docs-new/invoice-link-api
- https://res.halykbank.kz/business/payment/epay
