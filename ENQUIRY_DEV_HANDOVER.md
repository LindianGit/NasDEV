# Enquiry DEV handover

## Status at 14 December 2026

The pilot and the standalone partial-load route have created Enquiries in DEV.
The pilot's Dynamics ID and isolated Snowflake capture match. The new route has
created 13 records: one Account test, one Contact test and an 11-record test.
Tracking and XREF matched for all 13 in the supplied results.

The controller accepts a positive record count or `ALL` and processes sequential
bounded batches. A count of 11 was tested as batches of 10 and 1; `ALL` was
not tested. This is not a full-volume load or an incremental process.

### DEV test decisions and scope

- Include all Proposal appeal classifications, including draft Community, as
  Enquiries for the DEV test. This is not an approved general routing rule.
- Use the RE Proposal name and GBP; omit source status and use the Dynamics
  default for the DEV test. This is not an approved historical status mapping.
- Resolve a unique Contact or Account through Prospect, Constituent and XREF.
  Hold missing, ambiguous or suppressed identities.
- Hold existing pilot, writeback and XREF identities. Proposal 361 must not be
  recreated. Check the live customer and Source ID before each POST.
- The Source ID duplicate check cannot find Opportunities lacking that same ID.
  Do not use the submitted name as a duplicate check.

The preview returned 37,886 Proposals and 2,934 potential candidates across
the three classifications in the supplied results. These are point-in-time
preview figures, not a count of created records or a guarantee of current
eligibility.

### Partial-load evidence

| Test | Result |
|---|---|
| Pilot Proposal 361 | Dynamics and `ENQUIRY_TEST:361` capture both `330d76bb-47ee-f111-84e9-7c1e5202a949`; captured `2026-12-02 11:59:22.392 Z` |
| Account Proposal 208 | `CREATED`; Dynamics/XREF `1583c5b2-b7f7-f111-a2d0-7c1e5202a949`; run `079ce28d-b150-4c18-bbe4-4b77a77cf85a` |
| Contact Proposal 12968 | `CREATED`; Dynamics/XREF `c622abb2-c1f7-f111-a2d0-70a8a575b39d`; run `a4b4d61e-ee49-4135-aa5d-7921833968a4` |
| Batch of 10 | 10 created with matching XREF; run `22f4a5de-c30c-4fe0-b38e-13579fc19fd5` |
| Batch of 1 | 1 created with matching XREF; run `4ae2f024-fb84-489c-af11-982526077be7` |

For Proposal 208, the user confirmed Source ID 208, GBP and Potential Donor
The Gannochy Trust. The submitted Topic was `Proposal for The Gannochy Trust`;
the user reported the displayed Topic as `The Gannocky Trust`. The reason for
the name change is unconfirmed.

For Proposal 12968, the preview resolved Contact ID
`3987208d-1ce1-f111-84ea-70a8a575b5fc`; the user found the record and reported
Potential Donor Jones Charitable Trust. The displayed Contact ID and Source ID
were not independently supplied in the Dynamics readback.

### Standalone load assets and operation

| Asset | Local definition |
|---|---|
| Create-once tracking | [Enquiry full tracking](./MDM_DB/GOLD/Tables/ENQUIRY_FULL_TRACKING_DEV.sql) |
| Eligibility preview | [Enquiry full preview](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_ENQUIRY_FULL_PREVIEW_DEV.sql) |
| Request payload | [Enquiry full requests](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_ENQUIRY_FULL_REQUESTS_DEV.sql) |
| Start and capture | [Enquiry tracking procedures](./MDM_DB/GOLD/Procedures/SP_ENQUIRY_FULL_TRACKING_DEV.sql) |
| Sequential batch worker | [Enquiry batch pipeline](<./ADF Pipeline/Dynamics/PL_D365_ENQUIRY_FULL_DEV.json>) |
| Count-or-ALL controller | [Enquiry controller](<./ADF Pipeline/Dynamics/PL_D365_ENQUIRY_FULL_CONTROLLER_DEV.json>) |

The user compiled the SQL in DEV and validated both ADF pipelines. For a new
DEV deployment, the pilot tracking table is a preview prerequisite; then create
the full tracking table, preview, request view and tracking procedures, in that
order. The tracking table is create-once: never replace or clear it.

Run the controller, not an overlapping worker or another Enquiry writer.
`RecordCount` is `1`, `5`, `10`, `ALL`, or another positive whole number;
the default is `1`. `FirstProposalId` sets the lower bound and
`LastProposalId=0` means no upper bound. `AllowDevCreate` defaults to false.
`ALL` means all currently eligible records in the selected range, not held
records; its path has not been tested. It is not a fixed source snapshot.
Each worker batch has its own run ID. After a failed or uncertain run,
reconcile the whole last batch before retrying; later iterations within that
batch may have executed. Do not clear the ledger or blindly retry.

## Pilot history

## Status at 2 December 2026

One RE Proposal was used to create a minimal Enquiry in Dynamics DEV.
ADF success was reported, and live Dynamics readback confirmed the created
record, source reference, Account relationship and GBP currency.

This was a one-record technical pilot, not a complete workbook mapping.
Its Snowflake capture was later confirmed. Do not rerun the pilot POST.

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
| Snowflake captured GUID and timestamp | Confirmed: matching `ENQUIRY_TEST:361` capture |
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
The subsequent DEV test sends the RE Proposal name, but Dynamics also changed
the Topic for Proposal 208. The general Topic behaviour remains unconfirmed.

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

## Before a full load

The standalone route provides partial-load tracking, duplicate checks and
bounded batching. `ALL`, full-volume performance and recovery have not been
tested. Review routing, naming, defaults and remaining business mappings as
needed; missing mappings do not by themselves block otherwise eligible records.
Investigate held identities and uncertain creates before retrying them.

RE retirement does not itself prevent historical migration from retained
Snowflake data, provided Proposal/Prospect extracts, XREF, golden records,
metadata and permissions remain available. This fixed pilot does not provide
ongoing post-RE integration.

**Current conclusion: partial DEV creates are verified; `ALL`, full-volume
execution and incremental loading remain unverified.**
