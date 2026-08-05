# External evidence required

Local deterministic checks cannot verify:

- App Store Connect product configuration or localized display prices;
- sandbox purchase, pending approval, restore, or refund/revocation timing;
- real grace-period and billing-retry lifecycle observations;
- user-visible StoreKit subscription-management presentation; or
- production Private CloudKit transport, account availability, and conflict delivery.

The implementation returns typed unavailable/unsupported outcomes for unavailable service paths and does not turn missing evidence into Pro entitlement.
