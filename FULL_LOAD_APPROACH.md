# DEV full-load approach

I used this approach when converting migration pilots to full loads:

- Start with the existing pilot and reuse its proven components.
- For mappings, consult both the [current WIP workbook](<./NAS DM Source to Target Mappings Current WIP 1.xlsx>)
  and the [new workbook](<./NAS Source to Target Mappings New.xlsx>).
  Identify any differences and seek confirmation rather than silently choosing.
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

## Dynamics object creation order

Maintain these confirmed dependencies as further objects are investigated.
This is not one mandatory sequence for all objects: independent branches can
be prepared in any order. For partial loads, only the specific parents needed
by the selected child records must already exist and resolve; no full parent
population load is implied.

| Parent or reference first | Child after it | Evidence / qualification |
|---|---|---|
| Campaign | Appeal | The Appeal DEV load resolves its Campaign before creating. See [Appeal handover](APPEAL_DEV_HANDOVER.md). |
| Appeal and its Campaign | Package | Package requires both resolved parents. Package 79 was created after its specific Appeal 1513, without a full Appeal load. See [Package handover](PACKAGE_DEV_HANDOVER.md). |
| Campaign, Event Type and applicable Event Category | Event | The DEV Event process resolves these references; Event Category handling depends on the source value. See [Event handover](EVENT_MIGRATION_DEV_HANDOVER.md). |
| Event and Contact | Event Participant | The verified participant pilot required its Event and a unique Contact. Parent lookup readback and status-source precedence remain to be confirmed before scaling. See [Event Participant handover](EVENT_PARTICIPANT_DEV_HANDOVER.md). |
| Membership Category and Contact or Account | Membership | The existing Membership view requires one active, uniquely resolved Category and one customer identity. The 11 historical Category name matches remain under review; newly captured IDs must be available to the Membership view. See [Membership Category handover](MEMBERSHIP_CATEGORY_DEV_HANDOVER.md) and [Membership view](INTEGRATION_DB/DYNAMICS/Views/VW_D365_MSNFP_MEMBERSHIP.sql). |
| Contact and Payment Method | Direct Debit test | The successful DEV test linked both. The missing Payment Method was a likely, not proven, cause of earlier failures; this does not establish a general real-data rule. See [Direct Debit handover](DIRECT_DEBIT_DEV_HANDOVER.md). |

Existing Dynamics parents may be used when their identity is resolved and
appropriate; the order does not require recreating them. Keep missing or
ambiguous parent records on hold, and update this table when a dependency is
confirmed or changed.

Tracking identifies records for possible removal; it does not by itself
provide a tested removal-and-reload process. That process must be verified
before it is relied on.
