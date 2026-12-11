# DEV full-load approach

I used this approach when converting migration pilots to full loads:

- Start with the existing pilot and reuse its proven components.
- Map fields with suitable sources. Omit fields without confirmed mappings;
  revisit them later without delaying the load.
- Reuse established evidence. Do not repeat checks unless something has
  changed or the check is needed for a safe, correct load.
- Do not add checks merely for completeness or to demonstrate activity.
  Repeat a check only when it is changed, prerequisite, or required to
  confirm a load decision or reconcile an uncertain result.
- For a new object, use the minimum evidence set: source scope and
  eligibility; unique identity and target duplicates; parent/dependency
  coverage; approved payload fields; bounded partial-load proof; tracking;
  reconciliation; and exception/uncertain-POST handling.
- Check the load scope and protect against duplicates. Load safe candidates;
  review identity conflicts separately.
- Track the records created in Dynamics, including their source ID, Dynamics ID
  and run ID. Confirm tracking for each object before relying on it.
- Reuse the shared dispatcher where appropriate. Preserve existing object
  routing, response-ID selection and XREF capture.
- Keep local SQL definitions up to date with the changes made in DEV.

The user makes Snowflake and ADF changes. Work and testing are DEV only.

Tracking identifies records for possible removal; it does not by itself
provide a tested removal-and-reload process. That process must be verified
before it is relied on.
