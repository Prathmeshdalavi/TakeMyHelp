# Policy draft reference (internal, not published)

What the app code and documents do today, for whoever approves the policies. None of this is approved
public policy, so the website shows no charge, amount or deadline.

Source: `docs/business-rules.md` and `docs/decision-table.md` in the main project (branch
`security/step10-audit`, read on 16 December 2026).

## Cancellation: the two versions disagree

| Source | Free cancellation | After that | After the professional arrives |
|---|---|---|---|
| One (decision table, row 4) | until 2 h before | ₹49 | full charge |
| The other (same row) | until 30 min before | not stated | 50% |

## Other implemented behaviour

- Reschedule: scheduled visits, once, free, up to the cancellation cut-off, only to a slot with the same price.
- Customer not available: after 15 minutes at the door, 50% is kept. The decision table notes that the app
  text charges 100% for a cancellation at the door, which conflicts with this.
- Professional late: 15 minutes past the promised time, the customer chooses another professional or a full refund.
- Instant booking nobody accepts within 5 minutes: refunded.

## To decide

1. Which cancellation version applies, and the amounts.
2. Door cancellation versus no answer at the door.
3. Who receives kept fees.
