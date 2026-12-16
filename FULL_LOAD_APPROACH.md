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
| Transaction and Restriction (Designation) | Transaction Line | The Gift pilot linked both. Fund 57 was recovered and resolved through its captured Designation XREF before the extract refreshed. The user subsequently reported ten lines created and captured in FULL run `32b8c4dc-8dee-4caa-9947-9f5863f605ad`. This proves the agreed positive, single-split DEV scope, not full-population readiness. |

Existing Dynamics parents may be used when their identity is resolved and
appropriate; the order does not require recreating them. Keep missing or
ambiguous parent records on hold, and update this table when a dependency is
confirmed or changed.

Tracking identifies records for possible removal; it does not by itself
provide a tested removal-and-reload process. That process must be verified
before it is relied on.

## Transaction preparation

The existing Transaction view and Gift request outbox remain held. The
[incremental routing preview](INTEGRATION_DB/DYNAMICS/Views/VW_D365_TRANSACTION_INCREMENTAL_PREVIEW_DEV.sql)
distinguishes uncaptured candidates, consistently captured identities and
identity conflicts; all routes are held. It does not detect changes or send
requests. Possible existing Dynamics matches must be resolved before a create.

Gift-type scope, split attribution, Dynamics automation and conditional Gift
Aid claim-status gates remain open in the shared reference. The user approved
a bounded DEV-only Transaction partial load without those blanket holds.
Financial update fields and change detection remain undecided, so no
Transaction update PATCH is prepared for execution.

### Local create processing

The local [FULL worker](<ADF Pipeline/Dynamics/PL_D365_TRANSACTION_FULL_DEV.json>)
and [incremental worker](<ADF Pipeline/Dynamics/PL_D365_TRANSACTION_INCREMENTAL_DEV.json>)
implement the same standalone sequential create route. Both default to
`AllowDevCreate = false`. Incremental also requires the explicit
`AllowCreateOnly` parameter: it does not detect changes or update existing
records, and must not be presented as complete upsert processing.

The workers use these new objects, in dependency order:

1. [Create-once ledger](MDM_DB/GOLD/Tables/TRANSACTION_FULL_TRACKING_DEV.sql).
   Never replace or clear this table.
2. The incremental routing preview above, already reported compiled by the user.
3. [Create request view](INTEGRATION_DB/DYNAMICS/Views/VW_D365_TRANSACTION_FULL_REQUESTS_DEV.sql).
4. [Reservation and completion procedures](MDM_DB/GOLD/Procedures/SP_TRANSACTION_FULL_TRACKING_DEV.sql).

The request view builds its payload from resolved Transaction source fields
and the existing Gift-type reference, but not the preview's draft payload or
the disabled shared Gift outbox. It is an explicit
DEV-only exception to the shared blanket holds; it does not change those holds
for any other route. Only uniquely classified Transaction types are eligible;
the reference classifications have not been signed off for wider use. It
requires a unique source and resolved, unsuppressed donor, valid amount and
dates, and no known captured or duplicate identity.

The first request lookup returned zero rows: a diagnostic showed 26,681 rows
passed source, donor and data checks, but all failed the draft-payload check.
The request view was changed locally to build its payload directly from
validated fields; this change has not yet been compiled or run in DEV.

The payload sends RE Gift ID, Import ID as `mha_source` when present, amount,
Gift/receipt/post dates, resolved donor, and an adjustment reason when present.
Gift Aid, currency and split attribution are omitted rather than copied from
the single-record pilot. The workbook marks Tax Claim Applicable as required
for migration and lists its default as Yes; the user explicitly accepted the
potentially incorrect Dynamics default for this bounded DEV test only. The
live default has not been verified. Dynamics may reject the request or apply
defaults to omitted fields; check the actual created record in DEV. Other
unmapped fields remain omitted. This exception does not approve full-volume
use or production financial rules.

The worker checks the live target for the Gift ID and, when present, Import ID,
then reserves the source ID and request fingerprint before a conditional
create-only PATCH. It verifies the returned ID, calls the existing Gift
identity/XREF capture procedure, and marks the ledger created. An existing live
match is held in the ledger. A failed or uncertain write, an unexpected
response, a capture failure or an interrupted run can leave `STARTED`: inspect
the whole affected batch in Dynamics, the ledger and XREF before any retry.
Use one writer across all Gift pipelines, including the pilot and these workers.
Neither new worker sends Transaction Lines.

The existing parent Transaction FULL worker defaults to 10 requests and still
accepts only 1–10; it is unchanged by the incremental approval draft below.
Selection can include live duplicates, so its count is not a guaranteed create
count. Incremental processing must not be deployed or tested until authorised.

### Transaction incremental: minimal local approval draft

The user selected parent **Transaction**, not Transaction Line, and chose
minimal preparation without a new baseline table or procedures.

- New [incremental request view](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_TRANSACTION_INCREMENTAL_REQUESTS_DEV.sql):
  Snowflake classifies eligible new records as `CREATE`; existing captured
  targets are `PATCH_HELD` with `BASELINE_REQUIRED`, not presumed changed.
  Other create/identity holds remain visible for review.
- Updated [existing incremental pipeline](<./ADF Pipeline/Dynamics/PL_D365_TRANSACTION_INCREMENTAL_DEV.json>):
  selects only dispatchable CREATE candidates, defaults to ten, accepts a
  positive count or `0 = ALL`, and reads one request per iteration rather
  than introducing a BATCH pipeline or exceeding Lookup limits.
- `AllowDevCreate` and `AllowCreateOnly` both remain false. Financial and
  other PATCH updates cannot dispatch: held rows have no executable body or
  fingerprint, and the pipeline excludes them. The review-only draft payload
  is not an approved PATCH payload. No `NO_CHANGE` classification is claimed.
- Existing FULL eligibility, reservation/completion procedures, identity/XREF
  capture and ledger are reused unchanged. The shared preview consumed by
  FULL is unchanged. No new table, procedure, helper pipeline or schedule
  is introduced. Use one writer across FULL, incremental and pilot routes.
- Lookup/request failures explicitly stop the loop; uncertain writes retain
  their reservation for reconciliation. All automatic activity retries are off.

These are local review drafts only, not Snowflake-compiled, ADF-validated,
deployed or executed. After approval, the new SQL view must be created/granted
before the revised ADF definition can use it. Do not deploy or enable now.
Reliable change detection, a successful-payload baseline, allowed update
fields, financial rules, null-clearing semantics, PATCH outcome tracking and
controlled update retries remain separate work requiring approval and testing.
