
Tenantrix is a simple, on-chain registry that records rental payment history and landlord verifications to derive a transparent tenant score. It is designed for clarity and composability, avoiding cross-contract calls and traits for simplicity.

Key components:

- tenant-registry.clar
  - Maintains tenant records: on-time payments, late payments, disputes, total rent paid, and a computed score.
  - Allows contract owner to whitelist landlords who can record payments.
  - Tenants can self-register and add notes to their profile.
  - Read-only getters expose tenant info and scores.

- landlord-verification.clar
  - Keeps a registry of landlords and aggregates ratings submitted by tenants.
  - Stores basic landlord metadata and computes average ratings.
  - Does not interact with tenant-registry to comply with the no cross-contract calls rule.

Design choices:

- No cross-contract calls or trait usage.
- Clean, minimal logic with strong input validation.
- Uses only core Clarity data types.
- Ownership model: a single contract owner manages admin-only actions (e.g., whitelisting landlords, managing landlord registry).

Workflow overview:

1) Tenant self-registers with tenant-registry.
2) Contract owner whitelists landlords permitted to record payment events.
3) Whitelisted landlords record on-time or late payments and amounts.
4) The contract computes a tenant score from recorded metrics.
5) Separately, tenants can rate landlords in landlord-verification; the contract aggregates to an average rating.

Local development (Clarinet):

- Create project: already done via `clarinet new tenantrix`.
- Add contracts: created via `clarinet contract new tenant-registry` and `clarinet contract new landlord-verification`.
- Check: `clarinet check` to verify syntax.
- Tests: the scaffold includes a tests directory you can expand.

Security considerations:

- Only the owner can manage whitelists and landlord registry.
- Tenants can only modify their own notes and initiate their registration.
- Payment recording restricted to whitelisted landlords.
- All state changes validate preconditions and return informative error codes.

Limitations:

- No on-chain linkage between tenant-registry and landlord-verification (by design per requirements).
- Scores are simple and may not capture complex credit behaviors.

License:

MIT (or your preferred license).
