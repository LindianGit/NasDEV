# DEV full-load approach

Use this as the execution checklist for every pilot-to-FULL conversion,
not just background reading. Prioritise getting each object working with
an agreed partial FULL load; full-population runs and performance tuning
are later work, not prerequisites for moving to the next object.

## Required execution sequence

Start each object with three short statements: **pilot evidence being reused,
genuinely new blockers or differences, and the next concrete action**.
Do not begin with a fresh round of generic profiling.

| Step | Required action | Completion criterion |
|---|---|---|
| 1. Reuse evidence | Read the existing pilot/handover and reuse proven payloads, bindings, response-ID selection and capture components. Distinguish pilot-specific constants from reusable mappings. | State what is already proven and what has actually changed. Do not re-prove unchanged behaviour. |
| 2. Confirm scope and mappings | Use both the [WIP workbook](<./NAS DM Source to Target Mappings Current WIP 1.xlsx>) and [new workbook](<./NAS Source to Target Mappings New.xlsx>). Retain the agreed record scope and mapping decisions. | Confirm usable fields, approved omissions and discrepancies requiring a decision. Previously accepted omissions do not block the load again. |
| 3. Adapt the established pattern | Reuse the closest working FULL route and existing request, tracking and capture components. Prepare complete local SQL/JSON definitions, including every correction. | One coherent implementation with the standard controls below; no unnecessary replacement architecture or extra objects. |
| 4. Resolve only actual blockers | Investigate missing parents, ambiguous identities or errors affecting the selected records. Resolve only the specific dependencies needed. | Safe candidates can proceed. Do not require a full parent-population load or restart all earlier checks after fixing one dependency. |
| 5. Prove the changed FULL route | Run the agreed partial FULL load with duplicate protection, correct target IDs, capture and completion tracking. A new write path or dependency may need focused proof; unchanged pilot behaviour does not. | The run accounts for selected records and records successful source IDs, Dynamics IDs and run ID. Reconcile failures or uncertain writes before retrying. |
| 6. Close and move on | Immediately record the result, run ID, counts, scope, omissions and deferred work in the existing handover. Keep local definitions aligned with the user's deployed changes. | Once the agreed load and tracking succeed, close the FULL milestone and move to the next object. Do not introduce another confirmation loop. |

## Consistency rules

- Keep the operator-facing pattern **FULL and INCREMENTAL**. Do not introduce
  a separate BATCH load mode. Handle necessary pagination internally using
  an established compatible pattern; explain and obtain approval for a
  materially different design before building it.
- Standard record controls are default `10`, an operator-selected positive
  count, or `0 = ALL` eligible records. Do not turn the default into an
  arbitrary ten-row ceiling. Respect actual service limits without silent
  truncation. Document legacy exceptions honestly; align them when revised.
- Reuse existing tables, procedures, pipelines and capture helpers first.
  Identify why any additional object is necessary before creating it.
  Do not alter a successful FULL route merely to prepare incremental work.
- Snowflake classifies CREATE/PATCH requests and supplies their target and
  payload; ADF executes the permitted request and records the outcome.
  A captured ID alone is not evidence that a source record changed.
  Keep unapproved updates held and distinguish preparation from execution.
- Supply complete corrected ADF JSON in the normal local folder for the
  user to copy, not repeated fragments for manual repair. Validate JSON,
  references, variable types/defaults and safety gates locally before handoff.
  In this ADF editor, Boolean variables use `Boolean` with literal
  `true`/`false`; Boolean parameters use `bool`.
- Preserve existing shared-dispatcher routing, response-ID selection and
  XREF capture. Retain duplicate guards, explicit error reporting, identity
  tracking and uncertain-write protection; faster delivery does not mean
  bypassing these controls.

## Check gate and stopping rule

Before requesting another diagnostic or rerun, state **the unresolved
decision it will answer and why existing evidence is insufficient**.
If neither can be stated, do not request the check. Batch independent
necessary diagnostics rather than sending repeated one-query instructions.

When blocked, give the failure, the smallest targeted correction and the
next action. Do not revisit unrelated mappings, rebuild the process or
repeat the complete eligibility review. Stop an uncertain writer and
reconcile the affected records before retrying; never clear tracking to
force another create.

A successful tracked partial FULL load closes the agreed FULL scope.
It does not establish mapping completeness, multi-split support, full-volume
performance, incremental updates or production approval. List those as
deferred work instead of reopening the completed FULL milestone. Prepare
incremental changes separately only when requested, with execution gates
off until approved; do not describe an untested draft as working.

For Transaction Line, reuse the [Gift pilot and successful ten-line FULL
run](./TRANSACTION_LINE_DEV_HANDOVER.md). Fund 57 recovery was a genuine new
dependency; repeating basic line creation proof, changing pipeline structure
mid-task and repairing avoidable JSON type errors must not become the pattern
for subsequent objects.

The user makes Snowflake and ADF changes. Work and testing are DEV only.
Local changes require permission. The user reviews and creates Git commits;
the assistant must not start commits.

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
| Event Category | Event Sub Category | Marathon was captured under Sporting event; a DEV FULL debug reported one Half Marathon CREATED. The user reported a later successful Abseil/Adventure Trek run and visible Dynamics records; its counts were not provided. Other Category decisions and incremental existing-record updates remain held. See [Event Sub Category handover](EVENT_SUBCATEGORY_DEV_HANDOVER.txt). |
| Event and Contact | Event Participant | The verified participant pilot required its Event and a unique Contact. Parent lookup readback and status-source precedence remain to be confirmed before scaling. See [Event Participant handover](EVENT_PARTICIPANT_DEV_HANDOVER.md). |
| Membership Category and Contact or Account | Membership | The existing Membership view requires one active, uniquely resolved Category and one customer identity. The 11 historical Category name matches remain under review; newly captured IDs must be available to the Membership view. See [Membership Category handover](MEMBERSHIP_CATEGORY_DEV_HANDOVER.md) and [Membership view](INTEGRATION_DB/DYNAMICS/Views/VW_D365_MSNFP_MEMBERSHIP.sql). |
| Contact and Payment Method | Direct Debit test | The successful DEV test linked both. The missing Payment Method was a likely, not proven, cause of earlier failures; this does not establish a general real-data rule. See [Direct Debit handover](DIRECT_DEBIT_DEV_HANDOVER.md). |
| Unique unsuppressed Contact and active Donations Consent Type | Approved Donations opt-out Consent slice | Four source-explicit Out channels only. Reuses pilot bindings and choices; the original pilot is excluded. No Account handling or new Consent Type creation. FULL is prepared locally, not deployed or run. See [Consent handover](CONSENT_DEV_HANDOVER.md#current-approved-donations-only-full-preparation). |
| Transaction and Restriction (Designation) | Transaction Line | The Gift pilot linked both. Fund 57 was recovered and resolved through its captured Designation XREF before the extract refreshed. The user subsequently reported ten lines created and captured in FULL run `32b8c4dc-8dee-4caa-9947-9f5863f605ad`. This proves the agreed positive, single-split DEV scope, not full-population readiness. |

Existing Dynamics parents may be used when their identity is resolved and
appropriate; the order does not require recreating them. Keep missing or
ambiguous parent records on hold, and update this table when a dependency is
confirmed or changed.

Tracking identifies records for possible removal; it does not by itself
provide a tested removal-and-reload process. That process must be verified
before it is relied on.

## Exclusion Opt Out All Contact FULL draft

The user ran the DEV preview and reported 24 potential candidates, 127 rows
held for multiple source rows, 3,118 for party identity and 2,676 for
privacy. Deployment and compilation of the remaining components are not
confirmed, and the FULL route has not been run. There is no real Exclusion
pilot: the earlier Exclusion List pilot was synthetic and is not reused as a
real parent. The initial scope is RE `Contact Exclusions` /
`Opt Out All Contact` only, not the other exclusion types or solicit codes.
The WIP workbook maps the attribute date and reason; the newer workbook did
not identify an Exclusion entity. The review did not establish how to use
solicit codes or determine the current state from conflicting history.

The [preview](INTEGRATION_DB/DYNAMICS/Views/VW_D365_EXCLUSION_FULL_PREVIEW_DEV.sql)
identifies source rows and holds duplicate source rows, ambiguous or suppressed
parties, malformed dates and notes longer than 2,000 characters. Empty dates
are omitted. The user chose to include mapped reasons in Dynamics; the
preview does not display them, and request and response activities use secure
input/output. A potential candidate is not approval to dispatch.

The [request view](INTEGRATION_DB/DYNAMICS/Views/VW_D365_EXCLUSION_FULL_REQUESTS_DEV.sql),
[tracking/configuration setup](MDM_DB/GOLD/Tables/EXCLUSION_FULL_TRACKING_DEV.sql),
[reservation and capture procedures](MDM_DB/GOLD/Procedures/SP_EXCLUSION_FULL_TRACKING_DEV.sql),
and [FULL pipeline](<ADF Pipeline/Dynamics/PL_D365_EXCLUSION_FULL_DEV.json>)
form the draft route. It uses deterministic create-only IDs, live party,
list and duplicate checks, atomic reservation, and combined XREF/ledger
capture. The count defaults to 10; positive values select that many and zero
selects all eligible. Stop and reconcile uncertain writes; do not clear the
ledger or run overlapping writers. The shared dispatcher is unchanged.

For user testing, the user needs to create an appropriate Exclusion List.
The user approved the proposed separate DEV list name `Opt Out All Contact`;
the synthetic test list must not be used. An earlier DEV check found no real
lists, but the live environment has not been rechecked. Promotion follows
user testing; its scope, destination and approval remain to be agreed.
Current work remains DEV-only.

The configuration starts disabled
with no list ID. The existing `EXCLUSION_RULES` business gate remains open;
the draft independently requires exactly one closed gate and does not change
it. Both pipeline execution parameters default to false. DEV automation,
communications and live synchronisation safety is not yet confirmed.

Once the user has reviewed and approved the design and prerequisites, the
setup order is tracking/configuration, preview, request view, procedures and
ADF pipeline. Before a partial run, establish the real list ID, agree the
applicable business gate and source-history rules, and verify the actual
Dynamics lookup response properties `_mhnas_customerid_value` and
`_mhnas_exclusionlistid_value` used by the draft; they have not been proven
for this route. Review the exclusion payload and target metadata as a new
write path. Only an authorised operator may configure or enable it.
No independent incremental implementation is claimed.

## Consent Donations-only FULL preparation

The user approved the conservative Contact-only scope and confirmed that
the additional selected DEV Consent writes cannot trigger communications,
live synchronisation or automation overwriting existing preferences.
This is not approval for general Consent migration or production.

Reuse the Donations pilot's bindings and four Out values. The new FULL
route adds source-history/identity guards, live parent and duplicate checks,
create-only PATCH, response verification, and atomic XREF/ledger capture.
Default count is `10`, any positive count or `0 = ALL` eligible; no numeric
source range applies to the opaque Contact-based keys. Execution gates
default off. Existing-record updates remain held; the minimal incremental
route is a separate, disabled local approval draft, not true change detection.

Both mapping workbooks were consulted. Accepted field omissions and the
complete deployment order, one batched readiness query, run controls and
stopping rule are in the [Consent handover](CONSENT_DEV_HANDOVER.md#current-approved-donations-only-full-preparation).
The SQL and JSON are locally prepared only: no Snowflake compilation,
ADF publication or new Dynamics write has been performed by the assistant.
Do not rerun the original pilot or reopen its unreported evidence as a
prerequisite for this separately approved slice. Shared Consent business
gates and successful shared/pilot routes are unchanged.

## Restriction (Designation) FULL preparation

Local DEV definitions prepared for user review on 16 December 2026.
The user supplied a compiled request preview with ten eligible Funds:
two Active and eight Inactive, then reported that records were written to
Dynamics. No run ID or completion summary was supplied, so final-state
completion and ledger capture are not independently verified. The user
declined further checks; do not request another verification run.
Reuse the successful Fund 57 recovery and ten-line result above; do not
repeat that pilot. Existing Fund mapping, shared dispatcher, Transaction
and Transaction Line routes are unchanged.

### Mapping and scope

Reviewed both workbooks: WIP `Mapping V6`, rows 1265-1307, and new
`Metadata V4&5`, rows 3921-3983. Retain the proven mapping:

| RE / source | Dynamics | Treatment |
|---|---|---|
| Funds `ID` | `mha_sourceid` | Numeric RE row ID as text; also the tracking key `DESIGNATION:<ID>`. |
| Funds `FUNDCODE` | `msnfp_designationcode` | Restriction Code, preserving the existing mapper and Fund 57's `GENERAL`. The workbooks label this Fund ID; WIP row 1278's alphanumeric examples identify the business code, not the numeric row ID. |
| Funds `FUNDDESCRIPTION` | `msnfp_name` | Required nonblank name, maximum 160 characters. |
| Funds `FUNDCATEGORYDESCRIPTION` | `msnfp_designationgroup` | Optional mapped category description, maximum 100 characters. |
| Funds `ISRESTRICTED` | `msnfp_restrictiontype` | Existing values: `831250002` Restricted, `831250001` Unrestricted. Unknown values stay out. |
| Funds `DATESTART` / `DATEFINISH` | `msnfp_startdate` / `msnfp_enddate` | Send usable dates; omit absent dates. Malformed or reversed dates are not eligible. |
| Funds `ACTIVE` | `statecode` / `statuscode` | Create as `0`/`1`, capture, then apply and verify source `0`/`1` or `1`/`2`. WIP's blanket status-reason `1` conflicts with inactive Funds; retain the proven Fund 57 state/status pairs. |
| Constant `Raisers Edge` | `mha_source` | Same as the existing Fund payload. |
| Deterministic new GUID | URL `msnfp_designationid` | Create-only PATCH, `If-None-Match: *`; never update a pre-existing Restriction. |

Restriction Category still has no confirmed target field. WIP-only
Department Code and zz Project Code have no usable RE source or dimension
crosswalk in either workbook. Omit those fields, Gift Aid eligibility and
currency rather than guess; defaults are not verified. The request view
contains explicit instructions for adding confirmed mappings later.
These omissions do not prevent the agreed DEV partial FULL load.
No new User, parent Restriction or other reference object is required by
this payload; leave optional owner and parent bindings out.

Only unique positive RE Fund IDs, unique normalised Fund codes, valid mapped
fields and known state/status pairs are eligible. Retain the existing Fund
view's gates. Exclude all known existing extract matches, XREFs, previous
writeback attempts and FULL reservations, including Fund 57. A live duplicate
check also tests RE source ID, code and the deterministic GUID immediately
before reservation. Existing Restrictions are not automatically adopted,
updated or duplicated.

### Deployment order and next action

The user creates/grants these SQL objects in DEV, in order:

1. [Create-once ledger](MDM_DB/GOLD/Tables/DESIGNATION_FULL_TRACKING_DEV.sql).
   New because the one-off dependency test has no reusable FULL ledger;
   never replace or clear this table.
2. [FULL request view](INTEGRATION_DB/DYNAMICS/Views/VW_D365_DESIGNATION_FULL_REQUESTS_DEV.sql).
   Reuses the existing Fund mapper and DEV endpoint configuration; no
   metadata registration is needed for this standalone route.
3. [Reservation, capture and completion procedures](MDM_DB/GOLD/Procedures/SP_DESIGNATION_FULL_TRACKING_DEV.sql).
   Follow the existing Package atomic ledger/XREF capture pattern. The local
   generic `SP_XREF_CAPTURE_D365_ID` definition has an empty body, so it is
   not a reliable implementation to extend. No shared procedure is changed.

Then run this one read-only query to confirm compilation, permissions and
the first eligible requests, not to re-prove the existing pilot:

```sql
SELECT SOURCE_RECORD_ID, RE_FUND_CODE, TARGET_GUID,
       FINAL_STATECODE, FINAL_STATUSCODE, REQUEST_BODY, FINAL_STATE_BODY
FROM INTEGRATION_DB.DYNAMICS.VW_D365_DESIGNATION_FULL_REQUESTS_DEV
ORDER BY RE_FUND_ID
LIMIT 10;
```

After review, the user creates/validates/publishes the complete local
[FULL pipeline](<ADF Pipeline/Dynamics/PL_D365_DESIGNATION_FULL_DEV.json>).
Defaults: `TestRowsPerCombo = 10`, `FirstSourceId = 1`, `LastSourceId = 0`
(no upper bound), `AllowDevCreate = false`. Choose a positive count or
`0 = ALL`; no ten-row cap, BATCH helper or schedule is added. Only enable
creation for the agreed DEV run. One request per lookup avoids Lookup row
and output-volume ceilings. The inherited 24-hour Until timeout is a service
bound, not proof of full-volume throughput.

The route reserves before creation, verifies the returned Designation ID
and Active pair, atomically captures `DESIGNATION:<RE Fund ID>` in XREF, then
applies and verifies the final state on that same captured target using
update-only `If-Match: *`. It applies the final pair to both active and
inactive new records, keeping one linear, failure-stopping activity chain.
Only after final-state verification does the ledger become `CREATED` and
the successful count increase. Summary counts come from the persisted ledger
and must match the loop count. Zero/insufficient eligible rows are reported
explicitly. Native Boolean variables and failure-stop handlers follow the
successful Transaction Line FULL pattern.

Use one Designation/XREF writer across this route, shared dispatch and
dependency recovery; do not run dependent line/payment loads during the
create/capture/final-state sequence. Automatic retries are off. `STARTED`
means creation/capture may be uncertain; `CAPTURED` means the target/XREF
exists but finalisation/completion may be unfinished. Stop and reconcile
that same target before retrying; never clear a reservation, replay Fund 57
or create a replacement after a finalisation failure.

Record the reported Dynamics writes without claiming a separately verified
completion summary. Incremental preparation below is independent of that
result; it must not change or rerun the FULL route.

Local validation passed: JSON parsing; all 23 activities' references and
dependency scopes; native Boolean defaults/assignments; disabled create
gate; DEV authentication; conditional create/update headers; capture before
finalisation and completion; and both failure-stop paths. Twenty focused
local expression fixtures covered record counts `0`, `1`, `10`, `11` and
`5000`, invalid selections, gate control, loop stopping and Fund-code URL/
apostrophe escaping. All 42 expressions had balanced quotes/parentheses.
These checks do not substitute for Snowflake compilation or ADF validation.

### Restriction incremental: minimal local approval draft

Prepared at the user's request using the same scope as the parent Transaction
incremental draft: CREATE candidates now, existing-record PATCH held.
**Not deployed, Snowflake-compiled, ADF-validated or executed.**

- New [incremental request view](INTEGRATION_DB/DYNAMICS/Views/VW_D365_DESIGNATION_INCREMENTAL_REQUESTS_DEV.sql)
  reuses the FULL view's eligible CREATE requests, identities, fingerprint
  and final-state body unchanged. Other mapped Funds remain visible for
  review. A unique valid captured XREF can classify `PATCH_HELD` with
  `BASELINE_REQUIRED`; it does not imply that the source changed.
- Missing, reused or conflicting identities and unfinished FULL reservations
  remain `IDENTITY_REVIEW`. Known extract records without an approved XREF
  are not adopted for PATCH. Prior attempts without capture require
  reconciliation. Other uncaptured but non-ready sources are `CREATE_HELD`.
- All held rows have `DISPATCH_ALLOWED = false`, NULL executable body,
  final-state body and fingerprints. The existing mapped payload appears
  only as `DRAFT_REQUEST_BODY`, not an approved update body. No `NO_CHANGE`
  or source-change detection is claimed.
- New [incremental pipeline](<ADF Pipeline/Dynamics/PL_D365_DESIGNATION_INCREMENTAL_DEV.json>)
  selects only dispatchable CREATE requests with complete bodies/fingerprint.
  Both `AllowDevCreate` and `AllowCreateOnly` default to false. Default ten,
  a chosen positive count or `0 = ALL`, range controls, conditional creation,
  capture, final-state application and failure-stop behaviour follow FULL.
  Final-state PATCH applies only to a target created in this run; there is
  no branch executing updates to existing captured records.
- Reuse the unchanged FULL reservation/capture/completion procedures, ledger
  and XREF. No new table, procedure, shared-dispatcher edit or schedule.
  Use one writer across FULL, incremental, shared and recovery routes.
- Later deployment, if approved, needs the new view/grant first, then the
  new ADF definition. Do not enable or run the draft now. Reliable baseline/
  change detection, approved update fields and null-clearing rules, update
  outcome tracking and retry/reconciliation handling remain future work.

Local checks passed: 23 activity scopes/references, both enforced disabled
gates, native Booleans and 43 balanced expressions. Seventeen unchanged leaf
activities and all count/range/loop controls match FULL. Both request branches
have 20 columns; held bodies/fingerprints are NULL. Nine local dispatch-filter
fixtures passed, including a PATCH row with an allowed flag still being
excluded. These are static/portable-predicate checks, not Snowflake source
classification or ADF runtime tests. SHA256 confirmed all four FULL SQL/JSON
definitions unchanged. No deployment, execution, additional checks requested
from the user or commits.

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
