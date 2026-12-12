# Membership Category DEV pilot handover

Status: 12 December 2026 - 14 tracked DEV creates reconciled

Environment: Dynamics DEV only

## Tracked DEV batch

The user approved a sequential batch of **up to 20 Membership Categories**,
not Membership records, and explicitly chose to preserve the RE names,
including the `z` prefix. Names are trimmed as in the pilot; no renaming or
removal of the prefix is applied. Display Amount, Amount (Membership) and
Duration remain omitted pending suitable mappings. The two amount fields
must not be populated from an arbitrary Membership record's `AMOUNT`.

The existing proof for category 2113 (`Individual Life`) is reused; do not
repeat its create. Before the batch, the preview reported 14 create candidates,
11 held as `EXISTING_NAME_REQUIRES_REVIEW`, and one known identity skipped.
The 11 name matches were not automatically adopted or recreated; business
approval to reuse them remains unresolved.

### Verified batch result

The user compiled all four SQL scripts and applied the dispatcher in DEV.
The supplied reconciliation for run
`94fd04d1-f3e4-447b-832f-85852eed466f` returned **14 rows**, all with
`STATUS = CREATED`, matching Dynamics and XREF GUIDs, HTTP `201`, and blank
error codes:

| RE category code | Category name |
|---:|---|
| 2114 | zJoint Life |
| 2116 | zNAS Free Membership |
| 2117 | zNAS Free Membership2 |
| 2119 | zAnnual Individual |
| 2120 | zAnnual Individual Overseas |
| 2121 | zAnnual Couple |
| 2122 | zAnnual Couple Overseas |
| 2123 | zAnnual Corporate |
| 2124 | zAnnual Corp Overseas |
| 2125 | zAnnual Unwaged |
| 2126 | zAnnual Unwaged Couple |
| 2374 | zRE 7 Conversion |
| 3583 | zConference |
| 12074 | zNAS Invoiced Membership |

This confirms creation and ID capture for these 14 categories, in addition to
the separately verified Individual Life pilot. It does not confirm a separate
live Dynamics field readback for the 14 new records or acceptance of omitted
fields. The user did not establish the date on which the successful batch ran.

On 12 December the user reported a later batch guard failure and zero ready
requests. The guard stops the category route before its create loop when the
lookup is empty. Do not rerun the batch or clear tracking to recreate these
records. The 11 held matches are the earlier preview result, not a new
post-batch preview count.

### Implementation

- [Preview](INTEGRATION_DB/DYNAMICS/Views/VW_D365_MEMBERSHIPCATEGORY_FULL_PREVIEW_DEV.sql):
  groups Membership rows by category code, rejects missing/conflicting names,
  names over the workbook's 100-character limit and names shared across codes.
  Checks XREF uniqueness/reuse, writeback, tracking, extracted target names and
  applicable open load gates. Known valid captured identities are skipped.
  An uncertain tracked create is held. It is not a live Dynamics check.
  Commented SQL placeholders mark the source and payload insertion points.
- [Requests](INTEGRATION_DB/DYNAMICS/Views/VW_D365_MEMBERSHIPCATEGORY_FULL_REQUESTS_DEV.sql):
  deterministic IDs using `nas:dev:raisers_edge:membershipcategory:<code>`,
  existing DEV endpoint/metadata template, and tracking/target-ID exclusions.
  Sends `msnfp_name` plus the planned `msnfp_membershipcategoryid`. The same
  complete body is hashed. No parent lookups or amount/duration fields.
- [Hybrid ledger](MDM_DB/GOLD/Tables/MEMBERSHIPCATEGORY_FULL_TRACKING_DEV.sql):
  unique RE category code and target ID; stores name, run, body hash and status.
- [Start/capture procedures](MDM_DB/GOLD/Procedures/SP_MEMBERSHIPCATEGORY_FULL_TRACKING_DEV.sql):
  start rechecks the uniquely eligible request and hash. Capture requires the
  matching `STARTED` source, returned/planned GUID and run, and transactionally
  creates XREF with `MEMBERSHIPCATEGORY_FULL_DEV` before marking `CREATED`.
- [Dispatcher](<ADF Pipeline/Dynamics/PL_D365_DISPATCHREQUESTS.json>):
  isolated `D365_MEMBERSHIPCATEGORY_FULL_DEV` route, `TestRowsPerCombo` 1-20.
  Zero, values above 20, incorrect DEV/entity parameters, empty or truncated
  lookups fail before dispatch. Sequential GET checks each live name or planned
  GUID before starting tracking. POST has no retry. Capture precedes success
  audit; POST/capture failures log and explicitly fail the iteration.
  Other object routes, response-ID selection and XREF capture are preserved.

Run one writer only. A sequential ForEach may continue later iterations after
one fails, so reconcile the whole run before another batch. Never clear a
ledger/XREF entry or blindly retry an uncertain create. Known identities are
not proof that the target still exists and are not update requests.

### DEV deployment order (completed)

1. The user created the hybrid ledger **once only**; never replace/reset it.
2. The user compiled the preview and request views.
3. The user compiled the two tracking procedures and grants.
4. The user applied the updated dispatcher in ADF DEV; the tracked batch
   subsequently ran, as evidenced by the reconciliation above.

No existing pilot views, Membership view or metadata rows need changing.
Local checks passed: 21 classification cases in SQLite fixtures, source
grouping fixtures, 12 evaluated ADF batch-boundary/context cases, live-query
name escaping, JSON/dependency/expression structure and SQL delimiters.
Removing the new route, variable and wrappers reproduces the previous
dispatcher structure exactly. This is not a live regression run of other objects.

### Pre-run preview query

```sql
SELECT PREVIEW_ACTION, HOLD_REASON, COUNT(*) AS CATEGORY_COUNT
FROM INTEGRATION_DB.DYNAMICS.VW_D365_MEMBERSHIPCATEGORY_FULL_PREVIEW_DEV
GROUP BY PREVIEW_ACTION, HOLD_REASON
ORDER BY PREVIEW_ACTION, HOLD_REASON;
```

Only `CREATE_CANDIDATE` rows can become requests. The pre-run result was 14
candidates, 11 name-match holds and one known identity. No extra create is
needed to recheck the established Individual Life pilot or the batch.

### Batch parameters

| Parameter | Value |
|---|---|
| `PipelineId` | `D365_MEMBERSHIPCATEGORY_FULL_DEV` |
| `SourceInstance` | `SNOWFLAKE_DEV` |
| `EntityId` | `MEMBERSHIPCATEGORY` |
| `TestRowsPerCombo` | `20` |
| `AppealSourceId` | `0` (unused by this route) |
| `PackageSourceId` | `0` (unused by this route) |
| `AllowCampaignFullLoad` | `false` |

This selects up to 20 ready categories ordered by RE category code. It does
not enable an uncapped full load. Amount, duration, state/status and owner are
not explicitly sent; Dynamics defaults are not newly approved mapping rules.

### Post-run reconciliation

Replace `<ADF_RUN_ID>` with the actual run ID:

```sql
SELECT T.RE_CATEGORY_CODE, T.CATEGORY_NAME, T.D365_GUID, T.RUN_ID,
       T.STATUS, T.CAPTURED_AT, X.SOURCE_RECORD_ID AS XREF_D365_ID,
       X.LINKED_BY, W.LAST_HTTP_STATUS, W.LAST_ERROR_CODE
FROM MDM_DB.GOLD.MEMBERSHIPCATEGORY_FULL_TRACKING_DEV T
LEFT JOIN MDM_DB.GOLD.XREF X
    ON X.SOURCE_SYSTEM = 'DYNAMICS'
   AND X.GOLDEN_RECORD_ID = 'MEMBERSHIPCATEGORY:' || TO_VARCHAR(T.RE_CATEGORY_CODE)
LEFT JOIN AUDIT_DB.MONITORING.D365_WRITEBACK_STATE W
    ON W.ENTITY_ID = 'MEMBERSHIPCATEGORY'
   AND W.GOLDEN_RECORD_ID = 'MEMBERSHIPCATEGORY:' || TO_VARCHAR(T.RE_CATEGORY_CODE)
WHERE T.RUN_ID = '<ADF_RUN_ID>'
ORDER BY T.RE_CATEGORY_CODE;
```

Expected for each successful create: `CREATED`, matching ledger/XREF GUID,
`MEMBERSHIPCATEGORY_FULL_DEV` capture owner, HTTP 201 and no error code.
Also compare the number of reconciled rows with the batch lookup count.

## Historical pilot - 24 November 2026

## Summary

One Raiser’s Edge Membership Category was migrated end to end as a DEV pilot:
**Individual Life**, RE category code `2113`.

The pilot created the Dynamics record with its name only. The Snowflake
Dynamics ID was captured in XREF and the live Dynamics record was read back.
This proves one pilot, not a full Membership Category load and not a
Membership record migration.

Membership Category (`msnfp_membershipcategory`) is a separate Dynamics
object from Membership Sub Category (`mhnas_membershipsubcategory`).

## Pilot result

| Layer | Evidence |
|---|---|
| RE source extract in Snowflake | Category `2113`, `Individual Life`; 669 membership records. The record-level `AMOUNT` varies and was not used as a category price. |
| Snowflake request preview | Exactly one POST to the DEV `msnfp_membershipcategories` endpoint. Payload contains only `msnfp_name = Individual Life`. |
| ADF DEV | `PL_D365_DispatchRequests` validated and debug-ran successfully with the pilot parameters below. |
| XREF | `MEMBERSHIPCATEGORY:2113` maps to Dynamics ID `ee5c5851-4fe8-f111-84e9-70a8a575b39d`. |
| Dynamics DEV readback | Confirmed name `Individual Life`, matching ID, and null amount and duration fields. |

### RE source evidence

This query reads the Raiser’s Edge extract in Snowflake; it does not query the
live Raiser’s Edge application.

```sql
SELECT
    MEMBERSHIPCATEGORYCODE,
    TRIM(MEMBERSHIPCATEGORYDESCRIPTION) AS CATEGORY_NAME,
    COUNT(DISTINCT ID) AS RE_MEMBERSHIPS,
    COUNT(DISTINCT AMOUNT) AS DISTINCT_MEMBERSHIP_AMOUNTS,
    MIN(AMOUNT) AS MIN_MEMBERSHIP_AMOUNT,
    MAX(AMOUNT) AS MAX_MEMBERSHIP_AMOUNT
FROM RAW.RAISERS_EDGE.VW_ODS_T_MEMBERSHIP
WHERE MEMBERSHIPCATEGORYCODE = 2113
  AND UPPER(TRIM(MEMBERSHIPCATEGORYDESCRIPTION)) = 'INDIVIDUAL LIFE'
GROUP BY MEMBERSHIPCATEGORYCODE, TRIM(MEMBERSHIPCATEGORYDESCRIPTION);
```

The source analysis found 26 distinct membership `AMOUNT` values for Individual
Life, ranging from 0 to 1,000. These are amounts on Membership records, not an
approved value for either Membership Category amount field.

### Snowflake XREF evidence

```sql
SELECT GOLDEN_RECORD_ID, SOURCE_SYSTEM, SOURCE_RECORD_ID
FROM MDM_DB.GOLD.XREF
WHERE SOURCE_SYSTEM = 'DYNAMICS'
  AND GOLDEN_RECORD_ID = 'MEMBERSHIPCATEGORY:2113';
```

Verified result:

```text
MEMBERSHIPCATEGORY:2113 | DYNAMICS | ee5c5851-4fe8-f111-84e9-70a8a575b39d
```

### Dynamics DEV readback

```text
GET https://nasdatamig.crm11.dynamics.com/api/data/v9.2/msnfp_membershipcategories(ee5c5851-4fe8-f111-84e9-70a8a575b39d)?$select=msnfp_membershipcategoryid,msnfp_name,msnfp_amount,msnfp_amount_membership,msnfp_membershipduration
```

The response confirmed:

- `msnfp_name`: `Individual Life`
- `msnfp_membershipcategoryid`: `ee5c5851-4fe8-f111-84e9-70a8a575b39d`
- `msnfp_amount`, `msnfp_amount_membership`, `msnfp_membershipduration`: `null`

## Code and ADF changes

- Added the fixed pilot request view:
  [VW_D365_MEMBERSHIPCATEGORY_PILOT_REQUESTS_DEV.sql](INTEGRATION_DB/DYNAMICS/Views/VW_D365_MEMBERSHIPCATEGORY_PILOT_REQUESTS_DEV.sql).
  It emits a request only when RE category code `2113` still has the expected
  description. The body contains only `msnfp_name`. It also checks for existing
  writeback state and the expected Dynamics XREF key.
- Modified the existing dispatcher:
  [PL_D365_DISPATCHREQUESTS.json](<ADF Pipeline/Dynamics/PL_D365_DISPATCHREQUESTS.json>).
  It routes `D365_MEMBERSHIPCATEGORY_PILOT` to the new view and selects
  `msnfp_membershipcategoryid` from the POST response so XREF capture can use
  the returned GUID.
- The user ran the view in Snowflake DEV, validated the updated child pipeline
  in ADF DEV, and debug-ran the pilot successfully.
- These are pilot-specific changes. The view is fixed to one category; it is
  not a batch loader.

ADF debug parameters used:

```text
PipelineId       = D365_MEMBERSHIPCATEGORY_PILOT
SourceInstance   = SNOWFLAKE_DEV
EntityId         = MEMBERSHIPCATEGORY
TestRowsPerCombo = 1
```

## Current category comparison

The Snowflake comparison found 26 distinct RE Membership Categories: 11 matched
Dynamics category names in the extract and 15 had no exact match at that time.
Individual Life was one of those 15 and has now been created in DEV. The 14
remaining unmatched names all begin with `z`:

- `zAnnual Individual`
- `zAnnual Couple`
- `zNAS Free Membership`
- `zAnnual Unwaged`
- `zRE 7 Conversion`
- `zAnnual Corporate`
- `zJoint Life`
- `zAnnual Individual Overseas`
- `zAnnual Couple Overseas`
- `zAnnual Corp Overseas`
- `zAnnual Unwaged Couple`
- `zNAS Free Membership2`
- `zNAS Invoiced Membership`
- `zConference`

The earlier name comparison used the Snowflake Dynamics extract. Refresh and
reconcile that extract before treating its matches or missing values as the
current live Dynamics position.

## Business decisions recorded at the pilot

For the current DEV batch, retaining the `z` names and omitting the two amount
fields and Duration have since been agreed, as recorded above. The other
business decisions below are not silently resolved by this technical route.

1. For each of the 14 remaining `z` categories, should it be kept under its
   current name, renamed, mapped to another category, or excluded?
2. Are the 11 categories that matched by name in the Dynamics extract valid
   equivalents to the corresponding RE categories, and should they be reused?
3. What do Dynamics **Display Amount** (`msnfp_amount`) and **Amount
   (Membership)** (`msnfp_amount_membership`) represent for a category? What
   are the correct category-level source values? The RE membership `AMOUNT`
   varies within categories and must not be assumed to be the category price.
4. How should each RE category map to Dynamics **Duration**
   (`msnfp_membershipduration`)? The workbook notes that conversion is needed;
   no direct source mapping has been agreed.
5. The workbook marks the two amount fields and Duration as required for
   migration, while Dynamics metadata showed them as optional. Can these fields
   be left blank, or must values be supplied before loading?
6. Should newly created categories be active? How should obsolete or
   discontinued categories be represented?

Other workbook fields without a confirmed source mapping include Tax Amount,
Good Will Date, Renewal Date and Type. Confirm whether any of these need values
for the migration or can remain blank.

## Remaining work recorded at the pilot

The tracked DEV preparation above supersedes the earlier requirement to
leave the remaining `z` names untouched until a naming decision. The list
below is historical context, not instructions to repeat every check.

1. Obtain the business decisions above; do not extend the fixed pilot view to
   load the remaining categories as-is.
2. Refresh the Dynamics category extract and reconcile all 26 RE category
   names against live DEV records, including duplicate and inactive matches.
3. Build a generalized request preview and load path for only the approved
   categories, with deterministic source keys, duplicate guards and XREF
   capture.
4. Validate the preview and holds before any wider writeback. Reconcile any
   uncertain POST before retrying.
5. Refresh the Dynamics extract after approved writes and verify that the
   Membership mapping resolves the new category IDs.
6. Only then consider the separate full Membership migration, which has its
   own outstanding mapping and dispatch-safety decisions.

Do not rerun the Individual Life pilot as a way to load other categories.
