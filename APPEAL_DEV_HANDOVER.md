# Appeal DEV full-load handover

Status: tracked DEV partial load verified (Appeal 48 plus a 10-record batch).
Uncapped full loading remains disabled.

## Proposed mapping baseline

The source-to-target workbook provides the following Appeal mappings:

| Dynamics field | Source / rule | Status |
|---|---|---|
| `mha_source` | Static `Raisers Edge` | Prepared |
| `mha_sourceid` | RE Appeal ID | Prepared |
| `msnfp_campaignid` | RE Campaign code resolved to Campaign ID | Prepared |
| `msnfp_identifier` | RE Appeal `CAMPAIGNDESCRIPTION` | Prepared |
| `msnfp_estimatedrevenue` | RE Appeal `OVERALLGOAL` | Omit from the DEV partial load for now |
| `statecode` | `0` (Active) | Prepared |
| `statuscode` | `1` (Active) | Prepared |
| `msnfp_appealid` | Dynamics generated GUID | Prepared |

The [Appeal view](INTEGRATION_DB/DYNAMICS/Views/VW_D365_MSNFP_APPEAL.sql)
contains proposed workbook mappings. The user compiled it in DEV; the
duplicate-check, business-mapping and dispatch-safety placeholders remain
held pending implementation and approval.

The local view now uses the Event view's Campaign full-load tracking and
XREF validation as a fallback when the Dynamics extract has no Campaign ID.
Conflicting captured and extracted IDs remain held. After compilation,
the user reported 2,845 Appeals held only by the general placeholders, 267
with missing Campaigns, and 165 without a Campaign.

The local [full-load preview](INTEGRATION_DB/DYNAMICS/Views/VW_D365_APPEAL_FULL_PREVIEW_DEV.sql)
classifies potential candidates and removes Estimated Revenue from its
draft payload, as agreed for the DEV partial load.
It does not create requests or check live duplicates.

The user compiled the preview in DEV and reported 2,845 create candidates,
266 missing-parent holds, 164 no-Campaign holds, two XREF reconciliation
holds and one existing Appeal. Estimated Revenue remains omitted.

The temporary dispatcher read-only check for Appeal source ID 48 returned
HTTP 200 and an empty value array. This establishes no live match for that
source ID at the time of the check, not permission to retry future uncertain
creates. The temporary branch has been removed from the local dispatcher;
the user reports applying that removal in ADF. No Appeal was created by the test.

The local [Appeal tracking ledger](MDM_DB/GOLD/Tables/APPEAL_FULL_TRACKING_DEV.sql)
follows the existing hybrid-table load pattern, with enforced unique source
and Dynamics IDs. The user reports creating it in DEV.

The local [request view](INTEGRATION_DB/DYNAMICS/Views/VW_D365_APPEAL_FULL_REQUESTS_DEV.sql)
now includes eligible candidates beyond Appeal 48. It adds a deterministic
Dynamics ID and excludes existing tracking, XREF and extracted target IDs.
It uses the established DEV Campaign metadata row as a connection template.

The local [tracking procedures](MDM_DB/GOLD/Procedures/SP_APPEAL_FULL_TRACKING_DEV.sql)
start tracking only for a uniquely ready request with the expected payload
hash. Capture transactionally writes XREF and marks the matching run as
created.
The user compiled the request view and procedures and supplied one request:
Appeal 48, `TRS:UNSOLICITED`, with planned Dynamics ID
`e8e30d15-5b33-55c6-9685-fedd2dc20410` and Campaign ID
`8206358b-4928-5bae-b947-b373064d2a5e`.

The user validated and ran the one-record route. Appeal 48 was captured as
`CREATED` for run `023fd401-5c06-40ad-a55e-5445788d5efd` at
`2026-12-11 13:02:11.310`, and the user confirmed HTTP 201 in writeback state.
No separate live readback of its fields has been supplied.

The local dispatcher now includes a bounded `D365_APPEAL_FULL_DEV` batch,
restricted to DEV/APPEAL with `TestRowsPerCombo` from 1 to 10. Zero and larger
values are rejected; an empty or truncated lookup is rejected too.
It requires no live
source-ID or planned-ID match, and the live Campaign parent before starting
tracking and creating. Capture precedes success logging; HTTP and capture
failures are logged and explicitly fail the iteration. The sequential
ForEach may continue later iterations after one fails; reconcile the whole
batch before another run and do not overlap writers.
The batch changes passed local structural and preservation checks. The user
subsequently confirmed ADF validation, successful batch execution, and
visibility of the Appeal records in Dynamics DEV. Supplied reconciliation
for run `bb105144-41b8-4add-84a6-4d67809730d3` returned 10 `CREATED`
and 10 `LOGGED_SUCCESS` (HTTP 201 with no error code). Together with Appeal
48, this verifies 11 tracked creates through the new route. This is not
field-by-field acceptance of every record or evidence of elapsed runtime.
Existing routes remain unchanged.

### Targeting one parent Appeal for a Package

The local dispatcher adds optional integer parameter `AppealSourceId`, default
`0` (existing bounded-batch selection). A positive value filters the Appeal
request lookup before counting and limiting rows. Targeted mode requires
`TestRowsPerCombo=1` and exactly one eligible request; negative IDs, missing
requests and duplicate requests fail validation before dispatch. Existing live
parent/duplicate checks, tracking, capture and other object routes are unchanged.
The user applied the change and reported a successful targeted run.

The user supplied Package 79, `Jordan 2009 Trek`, linked to eligible Appeal
1513, `Own Place Trek 2009`, and resolved Campaign 33. To target only this
parent in DEV, use:

| Parameter | Value |
|---|---|
| `PipelineId` | `D365_APPEAL_FULL_DEV` |
| `SourceInstance` | `SNOWFLAKE_DEV` |
| `EntityId` | `APPEAL` |
| `TestRowsPerCombo` | `1` |
| `AppealSourceId` | `1513` |
| `AllowCampaignFullLoad` | `false` |

This prepares a one-parent load, not a full Appeal population run or a Package
create. After the successful targeted run, the user supplied Package preview
evidence resolving Appeal 1513 to
`bea19b1b-782d-5ea6-95dd-d1872e4f95d1`, with Package 79 now a create candidate
and no hold reason. This is not a full Appeal population run. Reset
`AppealSourceId` to `0` for subsequent ordinary bounded Appeal batches.

Failed or uncertain creates remain tracked and must be reconciled, not retried
by clearing the ledger. This is a bounded partial-load batch, not an
uncapped Appeal full load. Estimated Revenue remains omitted.

## Existing proof

Appeal 1359 was created as part of the verified Package pilot chain:

- RE Campaign 6: Dynamics Campaign ID
  `5c2f0f59-e3e9-f111-84e9-70a8a575b39d`
- RE Appeal 1359: Dynamics Appeal ID
  `1c6e4185-e8e9-f111-84e9-70a8a575b39d`
- RE Package 71: Dynamics Package ID
  `c22c0f0d-efe9-f111-84e9-70a8a575b39d`

This proves one minimal Appeal create and capture. It does not prove a
general Appeal load or the omitted fields.

## Minimum DEV work before a partial load

1. Profile source IDs, names, campaign links, overall-goal values and duplicate
   source IDs without repeating unrelated object checks.
2. Resolve source and target duplicate conflicts; hold them visibly.
3. Confirm one campaign is required by every dispatched Appeal.
4. Select one bounded partial-load candidate and run exactly one writer.
5. Capture returned IDs and reconcile the candidate across Snowflake, XREF,
   writeback audit and Dynamics.
6. Review the payload and live readback before expanding the batch.

Do not enable a general Appeal route, retry an uncertain POST, or remove
holds for this object without reconciliation.
