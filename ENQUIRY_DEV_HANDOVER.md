# Enquiry DEV pilot handover

## Status at 2 December 2026

One RE Proposal was used to create a minimal Enquiry in Dynamics DEV.
ADF success was reported, and live Dynamics readback confirmed the created
record, source reference, Account relationship and GBP currency.

**Dynamics creation is verified; final Snowflake capture evidence remains
outstanding.** This is a one-record technical pilot, not a complete workbook
mapping, a full load or an ongoing update process. Do not rerun the POST.

| Item | Value |
|---|---|
| Workbook | [Source-to-target workbook](<./NAS DM Source to Target Mappings Current WIP 1.xlsx>), Mapping V6, rows 2216-2494 |
| Dynamics display name | Enquiry / Enquiries |
| Logical name / entity set | `opportunity` / `opportunities` |
| Primary ID / primary name | `opportunityid` / `name` |
| RE Proposal ID | `361` |
| Created Dynamics ID | `330d76bb-47ee-f111-84e9-7c1e5202a949` |
| Linked Account | `0ac3965b-73df-f111-84ea-000d3ad5c0cc` |
| GBP currency | `ef715fd1-e6fc-ec11-82e5-0022481b7c7b` |
| Isolated tracking key | `ENQUIRY_TEST:361` |
| ADF pipeline | `PL_D365_DispatchRequests` |
| ADF run ID | Not supplied |

## Source investigation and selection

The source evidence was obtained from RE extracts in Snowflake, not directly
from the live RE application.

- `RAW.RAISERS_EDGE.VW_ODS_T_PROPOSALS`:
  [Proposal source definition](./RAW/RAISERS_EDGE/Tables/ODS_T_PROPOSALS.sql).
- `RAW.RAISERS_EDGE.VW_ODS_T_PROSPECTS`:
  [Prospect source definition](./RAW/RAISERS_EDGE/Tables/ODS_T_PROSPECTS.sql).

| Check | Result |
|---|---:|
| Proposal rows | 37,844 |
| Distinct Proposal IDs | 37,844 |
| Missing Proposal IDs | 0 |
| Duplicate ID excess | 0 |
| Missing Prospect IDs | 0 |
| Missing Proposal names | 0 |
| Proposals resolving to exactly one Prospect with a Constituent ID | 37,844 |
| Proposals with blank status | 179 |

Donor resolution followed:

```text
Proposal.PROSPECTID
    -> Prospect.ID
    -> Prospect.CONSTITUENT_ID
    -> RE XREF
    -> Golden record
    -> Dynamics Account GUID
```

Proposal 361 had status Submitted, `INACTIVE = FALSE`, and blank Amount
Asked, Amount Expected and Appeal. Identity checks resolved one golden
identity, one Account, no Contact ambiguity and known non-suppression.
Live Dynamics readback confirmed that the selected Account exists and is active.

Live source-ID duplicate searches returned no matching Enquiry before the
run, including the refreshed pre-run check. This checks source ID 361 only,
not every possible duplicate identity.

Blank Appeal means the pilot did not establish the general
Proposal-to-Enquiry routing rule. The existing
[community Appeal reference](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_REF_COMMUNITY_APPEAL.sql)
provisionally routes some proposals to Event Participant instead.

The local RE source view definitions reference `RAW_PROD.RAISERS_EDGE`.
All writes in this exercise were DEV-only; database naming does not by itself
establish source-environment isolation.

## Approved pilot payload

```json
{
  "name": "TEST-ENQUIRY-361",
  "mha_source": "Raisers Edge",
  "mha_sourceid": "361",
  "customerid_account@odata.bind": "/accounts(0ac3965b-73df-f111-84ea-000d3ad5c0cc)",
  "transactioncurrencyid@odata.bind": "/transactioncurrencies(ef715fd1-e6fc-ec11-82e5-0022481b7c7b)"
}
```

The name was a made-up test label. Dynamics generated the primary GUID.
Live metadata confirmed the entity identifiers and the Account and currency
navigation-property names used above.

The user approved:

- GBP as a technical pilot choice, not confirmation of the original
  Proposal's currency.
- Omission of blank amounts and Appeal, rather than zero or invented values.
- A minimal test omitting custom fields marked ApplicationRequired.
- DEV creation safety regarding unwanted communications, financial processing
  and synchronisation to live systems.
- The isolated local shared-dispatcher change.

No amounts, dates, Opportunity Type, Outcome, Campaign, Project, Event or
explicit state/status values were sent. Successful creation does not approve
these omissions for a full load. Unselected fields may have received defaults
or automation-generated values; they were not verified in the supplied readback.

Metadata marked Currency, Potential Donor and several custom contact/address,
corporate-interest and enquiry-category fields ApplicationRequired. API
acceptance of this particular minimal payload does not settle their business
requirements or behaviour under other processes.

## Snowflake and dispatcher implementation

The user deployed the SQL supplied in chat. The same supplied definitions and
grants have now been saved in the repository as the three scripts below.
These are not a fresh live DDL export; reconcile with deployed definitions
before future changes.

| Object | Repository script | Purpose |
|---|---|---|
| `AUDIT_DB.MONITORING.ENQUIRY_PILOT_TRACKING_DEV` | [Tracking table](./AUDIT_DB/Monitoring/Tables/ENQUIRY_PILOT_TRACKING_DEV.sql) | Stores the test key, returned Dynamics GUID and capture timestamp |
| `AUDIT_DB.MONITORING.SP_CAPTURE_ENQUIRY_PILOT_DEV(VARCHAR)` | [Capture procedure](./AUDIT_DB/Monitoring/Procedures/SP_CAPTURE_ENQUIRY_PILOT_DEV.sql) | Validates and captures the GUID; rejects conflicting or duplicate tracking |
| `INTEGRATION_DB.DYNAMICS.VW_D365_ENQUIRY_PILOT_REQUESTS_DEV` | [Request view](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_ENQUIRY_PILOT_REQUESTS_DEV.sql) | Produces the fixed, guarded request for Proposal 361 |

For a new DEV deployment, run the tracking-table script, capture-procedure
script and request-view script in that order as the object owner/admin.
Each script includes its related grants; the request-view script also grants
access to the existing shared logging procedure. Shared schemas, source objects,
logging and connection metadata are prerequisites, not created by these scripts.

Saving these files did not redeploy any objects or rerun the pilot.

The request view checks:

- One matching Proposal and one Prospect.
- Submitted status, inactive flag false, populated source name and the expected
  blank amounts and Appeal.
- One golden identity, known non-suppression, one expected Account and no Contact.
- Exact DEV endpoint and `SNOWFLAKE_DEV` source instance.
- No row in the isolated tracking table.
- No matching writeback-state or Dynamics XREF entry under
  `ENQUIRY_TEST:361`, `ENQUIRY:361` or `OPPORTUNITY:361`.
- Exactly one final request.

The existing `D365_WRITEBACK / SNOWFLAKE_DEV / CAMPAIGN` metadata row is reused
only as a DEV connection template. This does not enable a Campaign load.

The owner-executed capture procedure normalises the returned GUID, rejects
malformed and zero GUIDs, inserts when tracking is empty, accepts an identical
existing capture idempotently and raises on conflicts or duplicates.
Failures roll back and are rethrown.

This is isolated pilot tracking, not a general Opportunity XREF implementation.
The capture procedure alone does not prove target creation.

**These ordinary-table guards are not concurrency-safe. No overlapping runs
or blind retries are permitted.**

With explicit approval, the local
[dispatcher](<./ADF Pipeline/Dynamics/PL_D365_DISPATCHREQUESTS.json>)
was updated to select the Enquiry request view, request `opportunityid` from
the POST response and call the isolated capture procedure.

Static checks confirmed JSON parsing, balanced expressions and exact
preservation of the previous dispatcher after removing the new wrappers and
restoring the two related descriptions. The five-field payload and SQL
safeguards were also checked statically. Live regression testing of earlier
routes was not performed.

| ADF Debug parameter | Value |
|---|---|
| `PipelineId` | `D365_ENQUIRY_PILOT` |
| `SourceInstance` | `SNOWFLAKE_DEV` |
| `EntityId` | `ENQUIRY_TEST` |
| `TestRowsPerCombo` | `1` |

## Evidence and observed behaviour

| Evidence | Status |
|---|---|
| Source profiling and Prospect join | Confirmed from user-supplied query results |
| One dispatchable request before execution | Confirmed |
| Correct DEV endpoint and exact five-field payload | Confirmed |
| Capture-procedure USAGE granted to `R_NAS_ETL_DEV` | Confirmed; checks were supplied with secondary roles disabled |
| ADF execution success | User reported |
| Dynamics record creation and readback | Confirmed |
| Expected Account and GBP currency | Confirmed |
| Returned state/status | `statecode=0`, `statuscode=1`; neither was explicitly sent |
| Snowflake captured GUID and timestamp | Not yet supplied |
| Zero dispatchable requests after execution | Not yet supplied |
| Separate audit/log results | Not yet supplied |
| ADF validation confirmation, publication and run ID | Not supplied separately |
| Target record found in the UI | Not yet confirmed |

### Name changed in Dynamics

The returned `name` differed from the submitted `TEST-ENQUIRY-361` label.
The mechanism is not established; no plugin/workflow investigation has
confirmed the cause.

Do not use the submitted marker name as reliable duplicate detection.
Find the record in Enquiries using Source ID 361 or its Dynamics GUID.
Confirm naming behaviour before implementing the full Topic mapping.

## Business questions and full-load decisions

| Area | Question |
|---|---|
| Scope and routing | Which RE Proposals become Enquiries and which become Event Participants? How are blank Appeals handled? |
| Potential Donor | Confirm the Prospect-to-Constituent relationship and handling of unresolved or ambiguous identities |
| Opportunity Type | How should RE values map where no like-for-like field exists? |
| Topic/name | Should RE Proposal Name be retained, and what Dynamics logic changes the name? |
| Amounts and currency | Confirm currency, missing-versus-zero treatment and estimated revenue calculation |
| Outcome/status | Confirm all RE translations, including blank/open statuses, Completed and Transferred |
| Dates | Confirm Application Deadline, Expected Decision Date, Date Requested, Internal Deadline and Revisit Date sources |
| Related records | Confirm Campaign, Appeal, Project and Event relationships and missing-parent handling |
| Audit history | Should original creation dates/users be preserved, and where are the source values available? |
| Custom required fields | Do contact/address, corporate-interest and enquiry-category requirements apply to historical migration? |
| Calculated fields | Confirm Dynamics should calculate Projected Income rather than importing a value |

The workbook contains both RE and FS source entries; FS entries do not
establish an RE mapping. For example, Expected Decision Date says FS
Proposal / Deadline, while the RE extract contains both DATEEXPECTED and
DATEDEADLINE. Record Created On says FS Proposal / Date added, but the
Proposal extract has no Date Added column.

The existing
[proposal-status reference](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_REF_PROPOSAL_STATUS.sql)
and routing rules remain provisional. The broader
[load gates](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_REF_LOAD_GATE.sql),
including `PROPOSAL_APPEAL_SPLIT` and `PROPOSAL_OUTCOME_MAP`, were not closed
by this isolated pilot.

## Immediate verification still required

Run in Snowflake DEV:

```sql
SELECT TEST_KEY, D365_GUID, CAPTURED_AT
FROM AUDIT_DB.MONITORING.ENQUIRY_PILOT_TRACKING_DEV;

SELECT COUNT(*) AS DISPATCHABLE_ROWS
FROM INTEGRATION_DB.DYNAMICS.VW_D365_ENQUIRY_PILOT_REQUESTS_DEV;
```

Expected:

- Exactly one tracking row for `ENQUIRY_TEST:361`.
- Captured GUID `330d76bb-47ee-f111-84e9-7c1e5202a949`.
- Zero dispatchable rows.

Direct Dynamics readback:

```text
https://nasdatamig.crm11.dynamics.com/api/data/v9.2/opportunities(330d76bb-47ee-f111-84e9-7c1e5202a949)?$select=opportunityid,name,mha_source,mha_sourceid,_customerid_value,_transactioncurrencyid_value,statecode,statuscode
```

Retain the ADF run ID and audit evidence. If verification is unexpected,
reconcile the existing Dynamics record and tracking; do not rerun the POST
or clear guards.

## Before a full load

Complete the business mappings, resolve parent identities, investigate naming
and default behaviour, and implement generalised duplicate protection, capture
and recovery. Validate representative records and controlled batches before
increasing volume. Do not simply remove the pilot's fixed source filters.

RE retirement does not itself prevent historical migration from retained
Snowflake data, provided Proposal/Prospect extracts, XREF, golden records,
metadata and permissions remain available. This fixed pilot does not provide
ongoing post-RE integration.

**Current conclusion: one minimal Enquiry creation is verified in Dynamics DEV;
capture verification and full-load readiness remain outstanding.**
