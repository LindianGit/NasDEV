# Transaction Line DEV handover

## Status

The user wants an initial test limited to single-split Gifts. All testing is
for an isolated DEV environment only; no production use has been approved.
The aim is to prepare for eventual production, with relationships reviewed
more closely after the partial full-load work.

On 16 December, the user supplied the successful FULL run summary:

| Item | FULL result |
|---|---|
| Pipeline | `PL_D365_TRANSACTIONLINE_FULL_DEV` |
| Run ID | `32b8c4dc-8dee-4caa-9947-9f5863f605ad` |
| Requested rows | `10` |
| Created and captured rows | `10` |
| Result | `COMPLETED` |

This proves the tracked FULL route for the agreed positive, single-split
DEV scope. Completion follows identity/XREF capture and ledger completion.
The ten selected lines total GBP 425. Reuse this evidence; no repeat pilot
or additional profiling is needed to move to the next object. It does not
establish multi-split, full-population or production readiness.

The earlier Gift pilot created one Transaction and its Transaction Line in
DEV. This is not a full load and does not prove multi-split processing.

| Item | Pilot result |
|---|---|
| RE Gift / Gift Split | `50628` / `213112` |
| Amount | GBP 700 |
| Transaction ID | `4f3a5ac8-ece5-f111-84e9-002248425074` |
| Transaction Line ID | `7baec251-efe5-f111-84e9-70a8a575b5fc` |
| Identity and XREF | Captured for both; Transaction capture required manual reconciliation and line capture was automatic |

Do not recreate the pilot records. The pilot sent the split ID, amount,
parent Transaction, Designation, currency, and Gift Aid Applicable and
Eligible set to false. These Gift Aid values were for that pilot only.

Before the FULL run, the user reported 10 additional Transaction identities
with one matching Dynamics XREF each. At that stage this did not establish
their Gift Split eligibility or Designation resolution.
The user approved using the existing `RAW_PROD`-backed Gift and Gift Split
views for the DEV test. Only the user operates Snowflake and ADF.
The user compiled and ran the preview: ten rows were held for unresolved
Designation, and the pilot line was held as already recorded. The preview
also reads the `RAW_PROD`-backed Fund view through the existing Designation
view. This dependency was not identified to the user before that run; the
user subsequently approved its use for a read-only DEV diagnostic.

## Mapping and dependencies

Reviewed [Mapping V6](<./NAS DM Source to Target Mappings Current WIP 1.xlsx>),
Transaction rows 1568–1652 and Transaction Line rows 1653–1693, and the
[new workbook](<./NAS Source to Target Mappings New.xlsx>), Transaction Line
metadata. The V6 `Y` flag means required for migration/sync in that workbook;
it does not establish a Dynamics API requirement.

| Field | Workbook direction and current position |
|---|---|
| Data Entry Reference | Gift Split ID; sent in the pilot. |
| Amount | Gift Split amount; sent and read back for the single-split pilot. |
| Transaction | Gift ID resolves to a captured parent Transaction; the specific parent must exist before its line. |
| Restriction / Designation | Resolve the Gift Split Fund to the Dynamics Designation; sent in the pilot. |
| Gift Aid Applicable | V6 says a Gift Tax Claim Number means No, otherwise Yes; the new workbook says to use the parent Transaction's value. The Tax Claim Number source is unknown. The V6 Transaction row separately refers to Gift Aid Qualification Status and says already-claimed gifts should be No. Neither source has been established in the current Gift extract; do not infer that a missing extract field means an unclaimed Gift. The parent route does not currently send this field. |
| Income Type | Both workbooks say use the parent Transaction's Income Type. The current Transaction request does not send it; the V6 Transaction mapping says coding mapping is needed. |
| Data Entry Source | V6 says use RE; the target choice value has not been confirmed. |
| Record Created On | V6 names Gift Date Added. The FULL request uses the first ten characters of `DATEADDED` as an ISO date, omits blanks and excludes invalid populated dates. The ten-line create run succeeded; field-level business validation remains deferred. |
| Status Reason | V6 specifies static value `1`; included in the successful FULL route, not sent in the earlier pilot. |

The new workbook lists Gift Aid Applicable's default as Yes. The live
default and automation effects are unverified. Missing values or workbook
instructions must not be substituted with pilot-specific values without an
approved mapping. Unresolved fields can be omitted from a bounded test only
with the relevant DEV decision; omission does not make the result
production-ready.

Tax Declarations record constituent and declaration details; the local
[declaration extract](./RAW/RAISERS_EDGE/Views/VW_ODS_T_TAXDECLARATIONS.sql)
does not identify a Gift Tax Claim Number. A declaration alone therefore
does not establish that a specific Gift was claimed.

The existing [Gift extract](./RAW/RAISERS_EDGE/Views/VW_ODS_T_GIFTS.sql)
has a generic `REFERENCE_NUMBER`, and the
[Gift Attributes extract](./RAW/RAISERS_EDGE/Views/VW_ODS_T_GIFTATTRIBUTES.sql)
has category/value fields. Neither has been established as the Tax Claim
Number source. Both the Gift and Gift Split source views read `RAW_PROD`;
DEV destination does not change the source environment.

## Prepared preview and remaining work

### Fund 57 dependency

All ten new preview rows were held for Designation resolution. The user
reported that `GENERAL` does not exist in Dynamics DEV. The supplied
Designation view result maps Fund `57` to `General Unrestricted Funds`,
code `GENERAL`, group `Unrestricted`, end date `2017-12-27`, inactive
state `1` and status `2`, with no hold. Preserve that source status.
The successful FULL run subsequently created ten historical lines using
the recovered Fund 57 Designation.

The local [dependency request view](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_TRANSACTIONLINE_DEPENDENCY_REQUESTS_DEV.sql)
is restricted to that one mapped Fund, DEV endpoint, and absence of an XREF
or any writeback state. It reuses Campaign metadata solely as a connection
template, as the existing Gift pilot does. It does not enable that metadata
or change the shared dispatcher. The user compiled the view and returned
one `DESIGNATION:57` request. The user supplied a cloned ADF pipeline named
`PL_D365_TRANSACTIONLINE_DEPENDENCY_DEV`; the proposed lookup, returned-ID
selection and XREF capture changes were checked against that supplied JSON.
The shared dispatcher must remain unchanged.

The user ran the dependency create. Dynamics returned `0x80048408`:
status `2` was invalid for Active state, naming ID
`4abfe0c1-44f9-f111-a2d0-70a8a575b39d`. The error does not establish that
this ID was persisted or explain why the inactive payload was processed as
Active. Browser API checks failed with HTTP 401; the user subsequently
reported no Restriction with code `GENERAL` in the UI.

The user supplied extracted metadata confirming state `0` defaults to
status `1`, and state `1` defaults to status `2`. The original pair was
consistent with that extract. The user approved preparing a DEV-only
two-stage recovery: create Active, capture the ID, then deactivate the same
record before any line test.
The user supplied the recorded failure: attempt `1`, NULL HTTP status,
`WEB_ACTIVITY_FAILED`, payload MD5 `776b62046bb5b755ab14685d077eb51a`,
and retryable `FALSE`, with the exact Dynamics message above.

The separate [recovery view](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_TRANSACTIONLINE_DEPENDENCY_RECOVERY_DEV.sql)
permits only that exact recorded failure and unchanged source payload, with
no captured XREF. It changes only state/status in the create body to `0`/`1`.
The original request view is unchanged and still excludes recorded attempts.
The user subsequently reported that the ADF recovery pipeline completed
successfully. Under the supplied pipeline, success follows ID capture and
verification of the returned inactive state/status `1`/`2`. The new
Dynamics GUID has not yet been supplied separately.
Do not clear writeback state or broadly enable retries.

Before any recovery run, the user's cloned ADF pipeline must select the
recovery view, retain the correct Designation response ID and capture, then
PATCH the returned ID with `If-Match: *` to state/status `1`/`2`. Verify the
PATCH representation's ID and inactive pair before success logging.
No ADF recovery changes have been applied or run by the assistant.
At the user's request, a complete standalone replacement for the cloned
dependency pipeline was prepared in chat. It removes inherited unrelated
object branches, requires an explicit `AllowDevCreate` gate, validates one
recovery request, checks live duplicates, and has explicit failure logging
and Fail activities for create, capture, deactivation and verification.
Its JSON, activity references and dependency graph were checked locally
in memory. The user updated ADF, corrected the DEV parameters and deployed
the recovery view/grant after an initial missing-object/permission error,
then reported successful ADF execution. No local pipeline JSON was written.
Use one writer; disable automatic create retries. If interrupted after
creation, a record can exist before capture or final logging. Do not retry
the POST without reconciliation. If capture succeeds but deactivation fails,
use that captured ID to finish deactivation; never create a replacement.

Reuse the successful Gift pilot and ten-line FULL evidence; do not repeat
the pilot or broad profiling.

The local [FULL preview](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_TRANSACTIONLINE_FULL_PREVIEW_DEV.sql)
is a non-dispatching draft for captured parents and single-split pilot-style
eligibility. The user compiled and ran it in DEV, with the result above. A
potential candidate still needs a live duplicate check and an approved DEV
payload.
Following the successful dependency recovery, the local preview was revised
to accept a single valid `DESIGNATION:57` XREF before the Dynamics extract
refreshes. Duplicate XREFs, duplicate `GENERAL` extract rows or conflicting
IDs remain held. Other Funds retain their existing resolution.
The user compiled the revised preview and returned ten
`POTENTIAL_CANDIDATE` rows plus one held existing pilot. Those ten candidates
were subsequently processed by the successful FULL run.

### Proven line create route

Run local definitions in this order, only in DEV:

1. [Create-once tracking ledger](./MDM_DB/GOLD/Tables/TRANSACTIONLINE_FULL_TRACKING_DEV.sql).
   Never recreate or clear it.
2. [Line request view](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_TRANSACTIONLINE_FULL_REQUESTS_DEV.sql).
3. [Reservation and completion procedures](./MDM_DB/GOLD/Procedures/SP_TRANSACTIONLINE_FULL_TRACKING_DEV.sql).

The user queried the request view and supplied Split `37` / Gift `39` /
GBP 25 with its existing parent Transaction and Fund 57 Designation binds.
That query alone confirmed request-view compilation and the request payload.
The later successful run summary confirms execution of the route, including
its reservation and completion procedures. The SQL definitions reuse the
existing Gift identity capture procedure for entity `DESIGNATEDCREDIT`,
with Gift Split ID as the source key, and the shared deterministic GUID
namespace for conditional create-only requests. The reservation fingerprint
uses explicit scalar payload inputs rather than serialized OBJECT key order.
The existing pilot, captured identities, writeback attempts and all ledger
rows are excluded. Use one writer across every Gift/line route.

The request sends Split ID, split amount, captured parent Transaction,
resolved Designation, optional Gift Date Added as Record Created On and
status `1`. Gift Aid, Income Type, Data Entry Source and currency remain
omitted rather than invented; the pilot's false Gift Aid flags and currency
GUID are not generalized. Dynamics defaults may therefore produce values
that are not business-correct; this is isolated DEV testing, not approval of
those defaults for production.

The complete standalone [FULL pipeline](./ADF%20Pipeline/Dynamics/PL_D365_TRANSACTIONLINE_FULL_DEV.json)
is now saved locally from the user's supplied ADF JSON, with the variable
corrections included. Both `Done` and `Failed` use type `Boolean` and literal
`false` defaults, matching the user's ADF editor. Both failure assignments
also use literal `true`, not the string `"true"`.

The pipeline defaults to ten rows, accepts a positive count or `0 = ALL`
eligible rows, and uses `FirstSourceId` / `LastSourceId` as Split ID bounds
(`1` / `0` defaults; zero last ID means no upper bound). It reads one
eligible request per loop to avoid Lookup row limits, with no BATCH pipeline.
Reservations remove attempted lines from subsequent selections. It checks
live duplicates, reserves before conditional create, verifies the returned
ID, captures identity/XREF and finishes the ledger before incrementing its
completed count. Lookup/request failures stop further iterations and
surface as pipeline failures. Automatic activity retries remain disabled.
An uncertain create/capture leaves STARTED; reconcile that target before retry.

The user applied the corrected definition in ADF and supplied the successful
`SCR_RunSummary` recorded above. The FULL milestone is complete for this
agreed DEV scope; do not rerun it merely to reconfirm success. For future
authorised runs, use one writer and explicitly enable `AllowDevCreate`;
the local default remains false.

### Deferred work

- Separate Transaction Line incremental processing is not yet prepared or
  tested. Financial change detection and update rules remain unresolved.
- The user selected parent Transaction, not Transaction Line, for a minimal
  incremental approval draft. See [the approach](./FULL_LOAD_APPROACH.md).
  That local, disabled draft has no approved PATCH baseline and has not run.
- Unresolved mappings, multi-split scenarios, broader relationships and
  full-volume performance remain deferred; FULL success is not a claim of
  mapping completeness or production approval.
