# Donor Commitment DEV pilot handover

## Donor Commitment partial load: 13 December 2026

The user compiled the latest preview, create-once tracking table, request
view and tracking procedures in Snowflake DEV, and validated the child and
dispatcher pipelines in ADF DEV. The request view returned 159 eligible
pledges before dispatch. The first bounded batch contained one record:

| Item | Result |
|---|---|
| RE pledge ID | `3944` |
| RE donor | The Baily Thomas Charitable Fund |
| Amount | GBP 30,000 |
| RE status / Dynamics Status Reason | Terminated / Cancelled |
| Dynamics ID | `81533674-0ef7-f111-a2d0-7c1e5202a949` |
| Dispatcher run ID | `fe1e7291-1278-4035-be34-bdfca2abf466` |
| Tracking | `CREATED`; one matching Dynamics XREF |

The user reported ADF success and confirmed the Dynamics record exists,
with Source ID `3944`, Total Amount 30,000 and Status Reason Cancelled.
The user's browser API readback returned HTTP 401; the live donor lookup,
currency and separate writeback audit were not independently verified.
Do not rerun this create.

The DEV request maps the pledge ID to Source ID, resolves its constituent
to one Dynamics Contact or Account, sends the pledge amount, and binds
the GBP currency. The user approved these DEV status mappings:

| RE status | Dynamics Status Reason | Status code | State code |
|---|---|---:|---:|
| Active | In Progress | 844060005 | 0 |
| Completed | Completed | 844060000 | 0 |
| Cancelled | Cancelled | 844060001 | 0 |
| Terminated | Cancelled | 844060001 | 0 |

The workbook's migration-flagged fields still omitted are Appeal, Book
Date, Originating Campaign, Restriction, Total Amount Paid and Record
Created On. Pledge `DATE` and Gift `GIFTDATE` are possible Book Date
sources; Gift `DATEADDED` is available for Record Created On. These
mappings are not confirmed. The commented Book Date example is not an
active mapping. The preview is pledge-only and excludes possible gift-only
legacies. Omitted mappings do not prevent the bounded DEV load.

Local definitions:

- [Preview](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_DONORCOMMITMENT_FULL_PREVIEW_DEV.sql)
- [Request view](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_DONORCOMMITMENT_FULL_REQUESTS_DEV.sql)
- [Tracking table](./MDM_DB/GOLD/Tables/DONORCOMMITMENT_FULL_TRACKING_DEV.sql)
- [Tracking procedures](./MDM_DB/GOLD/Procedures/SP_DONORCOMMITMENT_FULL_TRACKING_DEV.sql)
- [ADF child](<./ADF Pipeline/Dynamics/PL_D365_DONORCOMMITMENT_FULL_DEV.json>)
- [Dispatcher](<./ADF Pipeline/Dynamics/PL_D365_DISPATCHREQUESTS.json>)

The child supports sequential batches of 1 to 10, not an uncapped full
load. The user chose to move to another object rather than run another
Donor Commitment batch now. Use one writer only. Live duplicate checks
match `mha_sourceid` and cannot detect existing records lacking that
source ID. After any failed or uncertain run, reconcile the whole batch
before retrying: later sequential iterations can still execute. Never
replace or clear the tracking table.

The earlier real pilot pledge `3109774` remains held for reconciliation
and must not be recreated. The earlier pilot details below are historical.

## Status at 1 December 2026

One real RE CAF voucher pledge was used to create a minimal Donor Commitment
in Dynamics DEV. The user reported ADF success, supplied the captured
Dynamics GUID from Snowflake, and supplied live Dynamics readback confirming
the amount, currency, donor Account, source identity and Draft status.

This is a verified one-record create-and-capture pilot, not a complete
workbook mapping, a full load, or an ongoing update process. The RE source
evidence comes from Snowflake extracts, not an independent live RE read.
Do not rerun this POST.

| Item | Value |
|---|---|
| Workbook | [Source-to-target workbook](<./NAS DM Source to Target Mappings Current WIP 1.xlsx>), sheet Mapping V6 |
| Workbook rows | Donor Commitment: 2157-2215 |
| Dynamics destination table | Donor Commitment, `msnfp_donorcommitment` |
| Dynamics entity set | `msnfp_donorcommitments` |
| Primary ID / primary name | `msnfp_donorcommitmentid` / `msnfp_name` |
| RE pledge / gift ID | `3109774` |
| Source classification | Pledge / CAF / Voucher |
| Amount | 100; user confirmed GBP |
| RE pledge status | Active |
| Pilot Dynamics status | Draft: `statecode=0`, `statuscode=1` |
| Dynamics Account | `d61dff65-14e1-f111-84ea-70a8a575b5fc` |
| GBP currency | `ef715fd1-e6fc-ec11-82e5-0022481b7c7b` |
| Created Donor Commitment | `2a6e2ea7-82ed-f111-84e9-7c1e5202a949` |
| Isolated tracking key | `DONORCOMMITMENT_TEST:3109774` |
| Capture timestamp | `2026-12-01 12:28:27.697 Z` |
| ADF pipeline | `PL_D365_DispatchRequests` |
| ADF run ID | Not supplied |

## Source investigation and selection

1. The user selected a CAF-backed pilot and confirmed that creating one
   test commitment in DEV would not trigger unwanted financial processing,
   transactions or notifications.
2. User-run classification queries found 96 gifts classified as
   Pledge / CAF / Voucher. Joining Gifts and Pledges on ID returned one
   pledge match per gift: 18 Active, 2 Cancelled and 76 Completed.
3. Of the 18 Active candidates, 17 had no linked rows in
   `VW_ODS_T_PLEDGEGIFTS`. One candidate had a linked payment equal to its
   amount and was not selected. No linked payment rows is not conclusive
   evidence that a pledge is unpaid.
4. Donor-link checks selected pledge 3109774: one golden record, no Contact
   ID, one Account ID and no privacy hold in the supplied results.
5. Live Dynamics readback confirmed that Account exists and is active.
6. Source checks confirmed Pledge and Gift amounts of 100, matching donor
   IDs, Pledge Date and Gift Date of 18 October 2022, and Date Added of
   `2022-10-18 13:29:33.0870000`.
7. Live Dynamics searches for `mha_sourceid='3109774'` returned no records,
   including a repeat immediately before the user was instructed to run.
   This checks that source ID only, not every possible duplicate identity.

The RE view definitions reference `RAW_PROD.RAISERS_EDGE`. All writes in
this exercise were intended for DEV; a local view definition or database
name is not approval for access to a different source environment.

Source definitions:

- [Pledges](./RAW/RAISERS_EDGE/Tables/ODS_T_PLEDGES.sql)
- [Gifts](./RAW/RAISERS_EDGE/Tables/ODS_T_GIFTS.sql)
- [Pledge payment links](./RAW/RAISERS_EDGE/Tables/ODS_T_PLEDGEGIFTS.sql)

## Approved pilot payload

```json
{
  "mha_source": "Raisers Edge",
  "mha_sourceid": "3109774",
  "msnfp_CustomerId_account@odata.bind": "/accounts(d61dff65-14e1-f111-84ea-70a8a575b5fc)",
  "msnfp_totalamount": 100,
  "transactioncurrencyid@odata.bind": "/transactioncurrencies(ef715fd1-e6fc-ec11-82e5-0022481b7c7b)",
  "statecode": 0,
  "statuscode": 1
}
```

The user explicitly approved this exact minimal payload and its omissions.
Draft is a test-only choice, not an approved RE Active-to-Draft mapping.
Dynamics generated the primary GUID.

Live metadata confirmed Donor and Total Amount as ApplicationRequired,
the Account navigation property `msnfp_CustomerId_account`, and Draft
status code 1 belonging to state 0. Metadata required levels alone do not
establish every workflow or API validation requirement.

No Name, dates, Appeal, Campaign, Restriction or paid totals were sent.
The primary name and other unselected defaults were not checked on
readback. Successful creation does not approve their omission for a full
load.

## Snowflake and dispatcher implementation

The user deployed the following SQL objects from code supplied in chat.
Their SQL definitions were not saved as separate repository files during
this pilot. Retrieve their deployed DDL before maintaining or redeploying
them; do not assume the local repository contains a complete deployment.

| Snowflake object | Purpose |
|---|---|
| `AUDIT_DB.MONITORING.DONORCOMMITMENT_PILOT_TRACKING_DEV` | Isolated test identity, returned GUID and capture time |
| `AUDIT_DB.MONITORING.SP_CAPTURE_DONORCOMMITMENT_PILOT_DEV(VARCHAR)` | Validates returned GUID format; detects conflicting or duplicate tracking; commits capture or rolls back and rethrows |
| `INTEGRATION_DB.DYNAMICS.VW_D365_DONORCOMMITMENT_PILOT_REQUESTS_DEV` | Exact one-record DEV request with source, donor, privacy, payment-link, state and tracking checks |

The request uses the existing `D365_WRITEBACK / SNOWFLAKE_DEV / CAMPAIGN`
metadata row as a DEV connection template, not as a request to enable or
run the general Campaign load.

The request view rechecks:

- Unique source Gift and Pledge rows and matching donor IDs.
- Exact CAF voucher classification, Active source status, amount 100 and
  source date 18 October 2022.
- One golden identity, known non-suppression, one expected Account and no
  Contact ID.
- No linked pledge payment rows.
- Exact Dynamics DEV endpoint and metadata source instance.
- No isolated tracking, relevant writeback state or matching Dynamics XREF
  under the test or real commitment key.
- Exactly one final request row.

The user approved edits to the local shared
[dispatcher](<./ADF Pipeline/Dynamics/PL_D365_DISPATCHREQUESTS.json>):

1. Lookup route for `D365_DONORCOMMITMENT_PILOT`.
2. POST response selection of `msnfp_donorcommitmentid`.
3. Capture route for entity `DONORCOMMITMENT_TEST` to the isolated procedure.
4. Descriptions identifying this test's isolated tracking.

Local JSON parsing and expression quote/parenthesis checks passed.
Removing the isolated additions restored prior route expressions and
other dispatcher settings exactly against the pre-change Git baseline.
This is static preservation evidence, not a rerun of every earlier pilot.
The user reported ADF validation passed; publication was not confirmed.

### Setup issue resolved

The request initially failed compilation because its tracking table did
not exist or was not accessible. After the table was created, the request
returned one row. Follow-up checks found no visible capture procedure.
The user then created the procedure and granted access.

Using primary role `R_NAS_ETL_DEV` with secondary roles disabled, the user
confirmed one dispatchable request. Supplied grants confirmed procedure
ownership by ACCOUNTADMIN and USAGE for `R_NAS_ETL_DEV`.

### Parameters used for the instructed one-record run

| Parameter | Value |
|---|---|
| `PipelineId` | `D365_DONORCOMMITMENT_PILOT` |
| `SourceInstance` | `SNOWFLAKE_DEV` |
| `EntityId` | `DONORCOMMITMENT_TEST` |
| `TestRowsPerCombo` | `1` |

## Evidence and read-only verification

Snowflake tracking supplied by the user:

```text
TEST_KEY                       D365_GUID
DONORCOMMITMENT_TEST:3109774    2a6e2ea7-82ed-f111-84e9-7c1e5202a949
```

The user reported a post-run request count of zero. The following queries
can recheck tracking and eligibility without issuing another create:

```sql
SELECT TEST_KEY, D365_GUID, CAPTURED_AT
FROM AUDIT_DB.MONITORING.DONORCOMMITMENT_PILOT_TRACKING_DEV;

SELECT COUNT(*) AS DISPATCHABLE_ROWS
FROM INTEGRATION_DB.DYNAMICS.VW_D365_DONORCOMMITMENT_PILOT_REQUESTS_DEV;
```

Live Dynamics readback supplied by the user confirmed:

| Field | Verified value |
|---|---|
| `msnfp_donorcommitmentid` | `2a6e2ea7-82ed-f111-84e9-7c1e5202a949` |
| `mha_source` | `Raisers Edge` |
| `mha_sourceid` | `3109774` |
| `msnfp_totalamount` | `100.0000000000` |
| `_transactioncurrencyid_value` | Approved GBP GUID |
| `_msnfp_customerid_value` | Approved Account GUID |
| `statecode` / `statuscode` | `0` / `1` |

Read-only record URL:

```text
https://nasdatamig.crm11.dynamics.com/api/data/v9.2/msnfp_donorcommitments(2a6e2ea7-82ed-f111-84e9-7c1e5202a949)?$select=msnfp_donorcommitmentid,mha_source,mha_sourceid,msnfp_totalamount,_msnfp_customerid_value,_transactioncurrencyid_value,statecode,statuscode
```

ADF run ID, separate writeback audit results and UI confirmation were not
supplied. Do not equate reported ADF success alone with complete audit
reconciliation.

## Workbook mapping and questions for the business

The workbook migration/sync Y flag is not the same as a Dynamics API
required field. Populated source entries below are in the FS source
columns, not confirmed RE source mappings.

| Row | Field marked Y | What the workbook says | Business question |
|---:|---|---|---|
| 2162 | Source | No source rule populated | Confirm fixed value `Raisers Edge` for RE commitments. |
| 2163 | Source ID | No source rule populated | Is the RE Pledge/Gift ID the stable commitment identity? How should existing records be matched? |
| 2171 | Appeal | No source mapping populated | Where does the Appeal come from, and what happens if absent or ambiguous? |
| 2172 | Book Date | FS Pledge / Date; comment says Gift Date in RE | Which RE date should be used? |
| 2176 | Originating Campaign | No source mapping populated | Derive through Appeal, Gift Splits, or another approved source? |
| 2180 | Donor | FS Pledge / Constituent ID, Dynamics ID derived from Contact/Account | Confirm RE donor link and handling of missing, merged or ambiguous donors. |
| 2184 | Donor Commitment ID | GUID field; comment describes active CAF vouchers and legacies not yet pay-cash | Which gift types, statuses and historical periods are in scope? How is an outstanding commitment identified? |
| 2192 | Restriction | Lookup to designation table | Which RE source determines restriction, especially for multiple splits? Confirm the current Dynamics field. |
| 2199 | Total Amount | FS Pledge / Amount; comment also mentions legacy gifts | DEV uses pledge amount and GBP; confirm handling of adjustments and gift-only legacies. |
| 2201 | Total Amount Paid | No source mapping populated | How should paid totals be derived and reconciled, including partial payments, refunds and write-offs? |
| 2204 | Record Created On | FS Gift / Date Added | Should RE Date Added be preserved, and with what timezone rule? |
| 2211 | Status Reason | FS Gift / Gift status | DEV mapping was approved as shown above; confirm any later business changes. |

Additional decisions:

1. Confirm RE commitments are in scope despite the FS-column mappings.
   Is this limited to outstanding CAF vouchers and active legacies, or
   does it include other pledges and completed historical commitments?
2. Define what "not yet pay-cash" means. Is absence of pledge payment links
   sufficient, or must other payment sources and balances be checked?
3. Confirm Name/Identifier handling. Row 2188 is N; no name was sent in the
   pilot. Should a meaningful identifier be generated or retained?
4. Confirm fields marked N that may affect behaviour: Commitment Type
   (2179), Is Bookable (2187), Status (2210), Currency (2213), and owner
   (2205), rather than relying silently on Dynamics defaults.
5. Confirm whether loading commitments can create transactions, schedules,
   accruals or notifications, and who approves DEV/full-load controls.
6. Confirm the related Transaction-to-Commitment lookup at row 1614:
   which transactions should be linked, how to avoid double counting, and
   how historical paid totals should behave.
7. Agree duplicate resolution, pilot-row retention/correction, acceptance
   totals, exception ownership and sign-off.
8. Agree change handling until RE retirement: creates, updates, payments,
   cancellations, deletions and field ownership.

Reference logic and load gates:

- [Pledge status mapping](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_REF_PLEDGE_STATUS.sql)
  contains the mappings approved for DEV above; its existing notes still
  describe them as proposed.
- [Load gates](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_REF_LOAD_GATE.sql)
  retain open `GIFT_TYPE_SCOPE` and `PLEDGE_STATUS_TERMINATED` decisions.
  They were not changed. The separately approved fixed pilot is not a
  general release of those gates.

## Safety and remaining technical work

- Never clear tracking/state or rerun the POST to verify success.
- The capture procedure accepts a well-formed returned GUID rather than
  a fixed planned ID. It does not independently prove source identity or
  target creation; only call it for the verified successful response.
- Guards and ordinary Snowflake-table tracking are not atomic concurrency
  controls. Do not overlap writers. Reconcile uncertain POST outcomes
  against source ID, donor, amount, tracking, writeback state and audit
  before deciding on recovery.
- The request does not query live Dynamics at dispatch time. The manual
  source-ID check was point-in-time and does not detect every duplicate.
- The test key is isolated; it does not mark the real commitment identity
  as migrated in production XREF. Future loaders must nevertheless detect
  the existing Dynamics record by its real source ID and reconcile it.
- Obtain the ADF run ID and inspect the matching writeback audit/state.
- Export the deployed Snowflake definitions into the repository when
  requested, preserving owner/grant and existing-object safety.
- The separate held-first preview and request flow now exist for bounded
  DEV pledge batches. Do not remove fixed guards from this pilot to bulk load.
- Validate dates, amounts, currency, donor/reference coverage, safe reruns,
  uncertain-result recovery and bounded batches before a full DEV load.

## Suggested business update

> We have completed a one-record Donor Commitment pilot in Dynamics DEV
> using a real RE CAF voucher pledge for GBP 100. The amount, donor link,
> source identity and test Draft status were verified, and the Dynamics ID
> was captured in Snowflake. This proves the minimal create-and-capture
> process. A separate bounded pledge load has since created and tracked one
> further DEV record; broader loading remains subject to the limitations and
> outstanding mappings listed above.
