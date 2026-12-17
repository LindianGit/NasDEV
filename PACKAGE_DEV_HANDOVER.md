# Package DEV handover

## Status and scope

### Current status: agreed partial FULL complete

The user accepted the DEV partial FULL load and confirmed that records
appeared in Dynamics. The later partial run's exact count and run ID were not
supplied. This completes the agreed partial-FULL milestone, not a full
population load or a full-volume performance test.

The user reported completing the DEV application steps for the incremental
SQL and ADF pipeline below. ADF publication is not confirmed. The user
explicitly deferred incremental testing: neither incremental creates nor
existing-record updates have been demonstrated. No incremental run is
required to close this handover.

### Incremental create and update: prepared, not tested

The user confirmed that incremental processing may update **Name, Package
Code, Appeal and Campaign**. Hold a record if an approved source value or
required parent is blank or invalid; never clear Dynamics for a blank.

The user reported completing the following DEV application steps. These are
retained for reference, not instructions to recreate the journal:

1. [Package update journal](MDM_DB/GOLD/Tables/PACKAGE_UPDATE_TRACKING_DEV.sql)
   **once**. Never replace or clear this table.
2. [Updated FULL preview](INTEGRATION_DB/DYNAMICS/Views/VW_D365_PACKAGE_FULL_PREVIEW_DEV.sql),
   which adds a separate update hold reason without changing create eligibility.
3. [Incremental requests](INTEGRATION_DB/DYNAMICS/Views/VW_D365_PACKAGE_INCREMENTAL_REQUESTS_DEV.sql).
4. [Update tracking procedures](MDM_DB/GOLD/Procedures/SP_PACKAGE_UPDATE_TRACKING_DEV.sql).
5. [Incremental pipeline](<ADF Pipeline/Dynamics/PL_D365_PACKAGE_INCREMENTAL_DEV.json>)
   in ADF DEV. Both `AllowDevCreate` and `AllowDevUpdate` default to false.
   The count defaults to 10, a positive number limits completed records, and
   0 selects all currently eligible records, subject to the seven-day timeout.

Creates reuse the proven single-record dispatcher and its capture checks.
Updates are limited to records with a consistent captured FULL tracking row
and XREF. The FULL create payload fingerprint is the initial baseline; after
a confirmed update, the journal stores the new applied fingerprint. Existing
records without that baseline remain held. Source changes are detected by
comparing fingerprints; a captured ID alone is not change detection.

Updates check the live record, duplicate source identity, Appeal and Campaign
relationship. A live ETag is required for the conditional PATCH, and the
returned fields must match before the journal advances. A failed or uncertain
update remains `STARTED`: stop and reconcile the same Dynamics record, update
journal, FULL ledger and XREF before any retry. Never clear tracking. Run only
one Package writer across FULL, incremental and the original dispatcher.
This preparation is not proof of a successful incremental create or update.
The user deferred testing; a future test requires their approval.

The user confirmed that Package 80, **Inca 2009 Trek**, appeared in Dynamics
after the one-record expanded FULL test, and accepted a subsequent partial
load. The one-record controller run `a0852b85-7866-43a8-8be0-d1f9c1e2c4c5`
reported one created and captured. Package 80's ledger recorded Dynamics ID
`96efc1fb-24f5-5de5-8f87-fedbb2f44a92` and run ID
`194f485b-8e2a-4ffb-ae90-e949670aa6bd`. The exact count and run ID from the
later partial run were not supplied.

### Expanded FULL and incremental preparation

Original preparation and deployment notes:

1. The original incremental review view did not dispatch records. The
   prepared incremental design above replaces it.
2. The user ran the [expanded FULL controller](<ADF Pipeline/Dynamics/PL_D365_PACKAGE_FULL_DEV.json>)
   in ADF DEV. It calls the existing dispatcher once per eligible Package;
   no dispatcher update or replacement of existing tracking objects is
   required. `AllowDevCreate` defaults to `false`. Set it to `true` only for
   an approved DEV run. `TestRowsPerCombo` defaults to 10; a positive number
   is the maximum to create, and 0 selects all currently eligible rows.
   The sequential loop has a seven-day timeout; a timeout fails the run and
   requires reconciliation, not a claim that ALL completed.
3. For any future approved partial run, inspect its child runs and
   `SCR_RunSummary`, and confirm the captured records. Only count a Package
   after its child run's `CREATED` ledger row and unique matching XREF are
   verified. Ledger `RUN_ID` is the **child dispatcher run ID**, not the
   controller run ID. The controller's count is per-run activity output, not
   an independently persisted controller ledger.

Run only one Package writer at a time, including the original single-record
route. The controller cannot enforce concurrency against other pipelines or
manual execution. Missing parents and other preview holds remain excluded;
review the preview for their reasons. The controller also excludes
non-positive Package IDs because the proven tracking procedure rejects them.
It stops at the first failure or uncertain result. Reconcile Dynamics,
tracking, XREF and the child run before restarting; never clear the ledger or
blindly retry an uncertain create. The existing successful Package 79 does
not need to be rerun. A successful small run is not evidence that the full
population or incremental updates are complete.

Both mapping workbooks were consulted. The WIP workbook maps Package Name to
Description, while the new workbook lists Package_ID; the user confirmed
**Description**, matching the proven pilot. Estimated Revenue and Number
Solicited remain omitted pending their previously identified rules/target
confirmation. The payload and existing single-record route are unchanged.

## Full Package field mapping

Source: RE extract `RAW.RAISERS_EDGE.VW_ODS_T_PACKAGES`, with parent IDs
resolved through the Appeal/Campaign views and captured identities. The
WIP workbook's RE source columns are blank; the RE fields below describe the
implemented route, not a claim that the workbook populated those columns.
`Should map` is the WIP **Required field for migration/sync** flag, not a
Dynamics API requirement. `Mapped` describes the FULL request, not whether
Dynamics supplies a default or whether every record has been verified.

| RE / Snowflake source | Dynamics field | Should map (WIP) | Mapped in FULL |
|---|---|---|---|
| No RE mapping | Created By `createdby` | N | No |
| No RE mapping | Created On `createdon` | N | No |
| No RE mapping | Created By Delegate `createdonbehalfby` | N | No |
| No agreed source | Exchange Rate `exchangerate` | N | No |
| No RE mapping | Import Sequence Number `importsequencenumber` | N | No |
| No agreed RE rule | Eligible for Gift Aid `mha_eligibleforgiftaid` | N | No |
| Static `Raisers Edge` | Source `mha_source` | Y | Yes |
| Package `ID` | Source ID `mha_sourceid` | Y | Yes |
| No agreed RE mapping | Package Revenue `mhnas_packagerevenue` | N | No |
| No RE mapping | Modified By `modifiedby` | N | No |
| No RE mapping | Modified On `modifiedon` | N | No |
| No RE mapping | Modified By Delegate `modifiedonbehalfby` | N | No |
| Package `APPEALID`, resolved to captured Dynamics Appeal | Appeal `msnfp_appealid` | Y | Yes, lookup |
| Campaign derived from the Appeal, resolved to Dynamics | Campaign `msnfp_campaignid` | Y | Yes, lookup |
| No agreed RE mapping | Transactions `msnfp_count_transactions` | N | No |
| RE `GOAL` available; source/currency rule unconfirmed | Estimated Revenue `msnfp_expectedrevenue` | Y | No |
| Package `NUMBERSOLICITED`; target availability unconfirmed | Number Solicited `mhnas_numbersolicited` | Y | No |
| Package `PACKAGEREF` | Package Code `mhnas_packagecode` | Y | Yes |
| Package `DESCRIPTION` | Name `msnfp_identifier` | Y | Yes |
| Deterministic GUID from RE Package ID; captured in XREF | Package ID `msnfp_packageid` | Y | Yes, generated |
| No agreed RE mapping | Actual Revenue `msnfp_sum_total` | N | No |
| No RE mapping | Record Created On `overriddencreatedon` | N | No |
| No agreed explicit owner mapping | Owner `ownerid` | N | No |
| No RE mapping | Owning Business Unit `owningbusinessunit` | N | No |
| No RE mapping | Owning Team `owningteam` | N | No |
| No RE mapping | Owning User `owninguser` | N | No |
| No RE status mapping | Status `statecode` | N | No |
| No RE status mapping | Status Reason `statuscode` | N | No |
| No RE mapping | Time Zone Rule Version `timezoneruleversionnumber` | N | No |
| No agreed currency mapping | Currency `transactioncurrencyid` | N | No |
| No RE mapping | UTC Conversion Time Zone Code `utcconversiontimezonecode` | N | No |
| No RE mapping | Version Number `versionnumber` | N | No |

The new workbook also lists the fields below, which have **no corresponding
WIP Package migration flag**. Its `Custom Attribute` True/False values are not
migration Y/N flags. None is sent in the FULL request.

| RE / Snowflake source | Dynamics field | Should map (WIP) | Mapped in FULL |
|---|---|---|---|
| No RE mapping | `createdbyname` | No flag | No |
| No RE mapping | `createdbyyominame` | No flag | No |
| No RE mapping | `createdonbehalfbyname` | No flag | No |
| No RE mapping | `createdonbehalfbyyominame` | No flag | No |
| No RE mapping | `mha_eligibleforgiftaidname` | No flag | No |
| No RE mapping | `mhnas_packagerevenue_base` | No flag | No |
| No RE mapping | `mhnas_packagerevenue_date` | No flag | No |
| No RE mapping | `mhnas_packagerevenue_state` | No flag | No |
| No RE mapping | `modifiedbyname` | No flag | No |
| No RE mapping | `modifiedbyyominame` | No flag | No |
| No RE mapping | `modifiedonbehalfbyname` | No flag | No |
| No RE mapping | `modifiedonbehalfbyyominame` | No flag | No |
| No RE mapping | `msnfp_appealidname` | No flag | No |
| No RE mapping | `msnfp_campaignidname` | No flag | No |
| No RE mapping | `msnfp_expectedrevenue_base` | No flag | No |
| No RE mapping | `msnfp_sum_total_base` | No flag | No |
| No RE mapping | `owneridname` | No flag | No |
| No RE mapping | `owneridtype` | No flag | No |
| No RE mapping | `owneridyominame` | No flag | No |
| No RE mapping | `owningbusinessunitname` | No flag | No |
| No RE mapping | `statecodename` | No flag | No |
| No RE mapping | `statuscodename` | No flag | No |
| No RE mapping | `transactioncurrencyidname` | No flag | No |

The WIP lists `mhnas_packagecode` and `mhnas_numbersolicited`; neither
appears in the newer Package metadata list. This does not establish that the
live fields are absent. Package Code was sent successfully in the pilot;
Number Solicited remains omitted. For Name, the WIP lists Description and
the new workbook lists Package_ID; the user confirmed **Description**.
Estimated Revenue and Number Solicited remain accepted omissions for the
partial load.

The incremental update payload contains Name, Package Code, Appeal and
Campaign only. It has not been tested; the source and Package GUID are
identity fields and are not rewritten on updates.

### Full-load preparation: 11 December 2026

The local [Package full-load preview](INTEGRATION_DB/DYNAMICS/Views/VW_D365_PACKAGE_FULL_PREVIEW_DEV.sql)
reuses the verified Package pilot fields without changing the existing pilot
or general Package view. The user compiled the preview in DEV and reported
3,503 missing-Appeal holds, three missing-Campaign holds and one known Package
identity skipped. Package 79 has since been created and reconciled through
the tracked route, after loading only its required parent Appeal.

Parent Appeal IDs are resolved from the Dynamics extract, XREF and the new
Appeal tracking ledger, including captured creates not yet in the extract.
Identity duplicates, invalid IDs, reused target IDs, conflicting captures and
uncertain tracked Appeals are held. Campaign IDs come through the Appeal
view's existing validated fallback. Known Package identities are skipped;
this is not a live check that those Dynamics records still exist.
Repeated Package codes across Appeals are not treated as unique identities.

Estimated Revenue and Number Solicited remain omitted from the draft, as in
the pilot; the source values are shown separately for review. In particular,
RE `NUMBERSOLICITED` is available, so its omission reflects unresolved target
availability, not a missing source. The user accepted these omissions for
the partial load; they do not need to be reconfirmed for the same scope.
Future mapping insertion points and an illustrative example are documented
inside the preview.

### Targeted tracked Package route

The user chose not to run the full Appeal population. A read-only join found
Package 79, `Jordan 2009 Trek`, requiring Appeal 1513, `Own Place Trek 2009`,
and Campaign 33. The targeted Appeal dispatcher run succeeded. The subsequent
Package preview returned `CREATE_CANDIDATE`, no hold reason, and Appeal ID
`bea19b1b-782d-5ea6-95dd-d1872e4f95d1`. This resolves the parent dependency
without requiring a full Appeal run.

The local `D365_PACKAGE_FULL_DEV` route now requires an explicit positive
`PackageSourceId`, `TestRowsPerCombo=1`, DEV/PACKAGE parameters and exactly
one eligible request. The default Package ID of zero does not select a row.
It checks the live Campaign, live Appeal and the Appeal's Campaign lookup,
then searches live Packages by RE source ID or planned Dynamics ID. Only
after these checks does it start tracking, POST without retries, capture the
returned ID and log success. Existing object routes and capture are preserved.

The new hybrid ledger enforces unique source and Dynamics IDs. Start rechecks
the current request and payload hash; capture requires the same source, run
and planned/returned ID, and transactionally writes XREF and `CREATED`.
The preview now includes Package tracking, holding uncertain creates and
requiring the correct capture XREF for completed tracked creates. Never clear
tracking or retry an uncertain create; reconcile it first. Run one writer only.
Estimated Revenue and Number Solicited remain omitted, as in the draft/pilot.

The user compiled all four SQL scripts below in **DEV**, validated the updated
dispatcher in ADF and reported a successful one-record run. The deployment
order is retained for reference, not as instructions to recreate these objects:

1. [Package tracking table](MDM_DB/GOLD/Tables/PACKAGE_FULL_TRACKING_DEV.sql):
   create once only; never replace or rerun after creation.
2. [Updated Package preview](INTEGRATION_DB/DYNAMICS/Views/VW_D365_PACKAGE_FULL_PREVIEW_DEV.sql).
3. [Package requests](INTEGRATION_DB/DYNAMICS/Views/VW_D365_PACKAGE_FULL_REQUESTS_DEV.sql).
4. [Package tracking procedures](MDM_DB/GOLD/Procedures/SP_PACKAGE_FULL_TRACKING_DEV.sql):
   create once; do not recreate Appeal objects.
5. Apply and validate the [local dispatcher](<ADF Pipeline/Dynamics/PL_D365_DISPATCHREQUESTS.json>)
   in ADF DEV. Only the user applies ADF changes.

Pre-create request query (historical; do not rerun the create):

```sql
SELECT RE_PACKAGE_ID, RE_APPEAL_ID, APPEAL_D365_ID, CAMPAIGN_D365_ID,
       TARGET_GUID, REQUEST_BODY
FROM INTEGRATION_DB.DYNAMICS.VW_D365_PACKAGE_FULL_REQUESTS_DEV
WHERE RE_PACKAGE_ID = 79;
```

Parameters used for the successful one-record DEV test:

| Parameter | Value |
|---|---|
| `PipelineId` | `D365_PACKAGE_FULL_DEV` |
| `SourceInstance` | `SNOWFLAKE_DEV` |
| `EntityId` | `PACKAGE` |
| `TestRowsPerCombo` | `1` |
| `PackageSourceId` | `79` |
| `AppealSourceId` | `0` (unused by this route) |
| `AllowCampaignFullLoad` | `false` |

Reconciliation query:

```sql
SELECT T.RE_PACKAGE_ID, T.D365_GUID, T.RUN_ID, T.STATUS, T.CAPTURED_AT,
       X.SOURCE_RECORD_ID AS XREF_D365_ID, X.LINKED_BY,
       W.LAST_HTTP_STATUS, W.LAST_ERROR_CODE
FROM MDM_DB.GOLD.PACKAGE_FULL_TRACKING_DEV T
LEFT JOIN MDM_DB.GOLD.XREF X
    ON X.SOURCE_SYSTEM = 'DYNAMICS'
   AND X.GOLDEN_RECORD_ID = 'PACKAGE:' || TO_VARCHAR(T.RE_PACKAGE_ID)
LEFT JOIN AUDIT_DB.MONITORING.D365_WRITEBACK_STATE W
    ON W.ENTITY_ID = 'PACKAGE'
   AND W.GOLDEN_RECORD_ID = 'PACKAGE:' || TO_VARCHAR(T.RE_PACKAGE_ID)
WHERE T.RE_PACKAGE_ID = 79;
```

The user supplied the following reconciliation:

| Evidence | Result |
|---|---|
| RE Package | 79, `Jordan 2009 Trek` |
| Dynamics ID and matching XREF ID | `0fa4f8f1-5c76-55a0-ad65-6ed2edf8aad5` |
| Run ID | `1c171421-6f7d-4a46-8087-5c8ed75e0499` |
| Tracking status | `CREATED` |
| Last HTTP status | `201` |
| Last error code | NULL (blank in supplied result) |

This verifies one created, captured and success-logged Package through the
reusable tracked route. No additional checks are required for that outcome.
It is not full-population completion, field-by-field acceptance or evidence
of a multi-record batch. No separate live field readback was supplied for
Package 79. Do not repeat its create or recreate the tracking ledger.

### Historical pilot

One Raiser’s Edge (RE) Package was created and verified in Dynamics DEV,
together with its parent Appeal and Campaign. The three IDs were captured
in Snowflake XREF, and Dynamics readback confirmed the Package's Appeal and
Campaign links.

This is a **one-record pilot**, not a full load or an ongoing update process.
Some workbook fields were omitted and business decisions remain open. All
further work and testing remain DEV-only.

| Item | Value |
|---|---|
| Workbook | [Source-to-target workbook](<./NAS DM Source to Target Mappings Current WIP 1.xlsx>), Mapping V6, rows 705-736 |
| Dynamics object | Package, logical name `msnfp_package`, entity set `msnfp_packages` |
| RE Package extract | `RAW.RAISERS_EDGE.VW_ODS_T_PACKAGES` |
| RE parent extracts | `RAW.RAISERS_EDGE.VW_ODS_T_APPEALS` and `RAW.RAISERS_EDGE.VW_ODS_T_CAMPAIGNS` |
| Pilot pipeline ID | `D365_PACKAGE_CHAIN_PILOT` |

The Snowflake views above are extracts of RE data, not the live RE
application. The workbook's populated Package source entries are in its
**FS source columns**, while the RE source columns are blank. The RE
Package mapping used here is a candidate that needs business confirmation.

## What we did and why

1. Reviewed the Package workbook mapping and the existing candidate view.
   At that point all **3,507** rows returned by the view were held with
   `PARENT_MISSING:msnfp_appeal`. This was a point-in-time DEV result; it
   did not prove every parent Appeal was absent from live Dynamics.
2. Searched for available parent Appeals and Campaigns. No appropriate
   existing parent was found in the candidate checks. A proposed earlier
   Package had no RE Campaign, while Dynamics metadata reported the
   Appeal's Campaign lookup as `ApplicationRequired`.
3. The user chose to create the actual RE Campaign, Appeal and Package
   chain for the DEV pilot instead of testing an Appeal without a Campaign.
   The user confirmed that creating the three object types in DEV was safe.
4. Selected RE Campaign **6**, Appeal **1359** and Package **71**. The
   source relates the Appeal to the Campaign and the Package to the Appeal.
5. Prepared a fixed, read-only preview and a separate one-chain request
   view. The disabled Campaign metadata row was used only as a DEV
   connection template, with the user's approval; the general Campaign
   metadata row was **not enabled**.
6. With the user's permission, updated the local dispatcher to select the
   pilot request view and capture the correct returned ID for each of the
   three entities. The user compiled the Snowflake views and operated ADF
   DEV; publication status is not confirmed.
7. Performed the creates sequentially: Campaign, then Appeal, then Package.
   Before each child, the parent XREF and live Dynamics record were
   verified. The user reported successful ADF runs and supplied XREF and
   Dynamics readback for all three records.

Live duplicate searches found no match at the time using the selected source
IDs, names and/or codes. They were point-in-time checks, not proof that no
duplicate could exist under another identifier.

## Verified pilot chain

| Object | RE ID | Name / code | XREF key | Dynamics DEV ID |
|---|---:|---|---|---|
| Campaign | 6 | Events Fundraising / `EVENTS` | `CAMPAIGN:6` | `5c2f0f59-e3e9-f111-84e9-70a8a575b39d` |
| Appeal | 1359 | Stars Shine for Autism 09 | `APPEAL:1359` | `1c6e4185-e8e9-f111-84e9-70a8a575b39d` |
| Package | 71 | Stars Shine 2009 Donations / `Stars Shine Donation` | `PACKAGE:71` | `c22c0f0d-efe9-f111-84e9-70a8a575b39d` |

Dynamics readback showed:

- The Campaign had source ID `6`, code `EVENTS`, active state `0`,
  status reason `3`, and the approved DEV `TEST ONLY` operating entity.
- The Appeal had source ID `1359` and linked to the Campaign ID above.
- The Package had source ID `71`, the name and code above, and linked to
  both the Appeal and Campaign IDs above.
- All three had `mha_eligibleforgiftaid = true` on readback. This was a
  Dynamics default, **not an approved business rule**.

The XREF and live readbacks verify the three creates and the returned IDs.
Separate HTTP-status or writeback-audit results were not supplied.

## Pilot payload and limitations

- **Campaign:** sent source ID, source, code, name, description,
  state/status and the DEV `TEST ONLY` operating entity. The source preview
  included expected revenue of `895000`, but this was **not sent** because
  its currency was not confirmed. The `TEST ONLY` binding was approved for
  this pilot, not as the full-load operating-entity rule.
- **Appeal:** sent source ID, source, name and Campaign binding.
- **Package:** sent source ID, source, code, name, Appeal binding and
  Campaign binding. Expected Revenue and Number Solicited were not sent.

Successful API creation does not approve the omitted fields, defaults or
business mappings. The workbook migration/sync flag is not the same as
Dataverse create-required metadata.

## Code and configuration

| File | Change or role |
|---|---|
| [Pilot preview](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_PACKAGE_PILOT_PREVIEW_DEV.sql) | New read-only, fixed-chain preview. Its `PREVIEW_DISPATCH_ALLOWED = FALSE` is informational; the separate request view applies its own guards. |
| [Pilot requests](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_PACKAGE_CHAIN_PILOT_REQUESTS_DEV.sql) | New fixed-chain DEV POST requests. Child requests require exactly one syntactically valid parent XREF; state, XREF and extract guards restrict creation. |
| [Dispatcher JSON](<./ADF Pipeline/Dynamics/PL_D365_DISPATCHREQUESTS.json>) | Added the pilot request-view route and entity-specific response-ID and XREF capture handling. |
| [Existing Package view](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_MSNFP_PACKAGE.sql) | Existing candidate source and mapping; not changed for this pilot. |
| [Existing Appeal view](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_MSNFP_APPEAL.sql) and [Campaign view](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_CAMPAIGN.sql) | Existing parent mappings and source previews; not changed for this pilot. |

The dispatcher JSON parsed and its three modified expressions passed
static delimiter checks. Removing the pilot wrappers restored the previous
expressions exactly; this is **not** a live regression test of every
previous object. The three pilot runs were reported successful and their
records were read back, but the live ADF version and publication status
have not been independently established.

The pilot views contain fixed DEV IDs, names and endpoint restrictions.
The request view uses XREF to resolve parent IDs but does not check the
live parent at dispatch time. Its state/XREF/extract guards are not an
atomic concurrency control, and Snowflake's Dynamics extracts can lag.
Do not run overlapping creates, blindly retry an uncertain POST, or remove
the fixed filters to make a full loader. Reconcile live Dynamics, XREF and
writeback state first.

## Workbook fields marked Y

| Row | Dynamics field | Pilot / outstanding work |
|---:|---|---|
| 711 | Source `mha_source` | Sent `Raisers Edge` for the Package. |
| 712 | Source ID `mha_sourceid` | Sent RE Package ID `71`; confirm the identity rule for all records. |
| 717 | Appeal `msnfp_appealid` | Linked to the verified Appeal. Parent coverage and missing-parent rules remain open. |
| 718 | Campaign `msnfp_campaignid` | Linked to the verified Campaign associated with the Appeal; confirm the derivation rule for all records. |
| 720 | Estimated Revenue `msnfp_expectedrevenue` | Not sent; source, currency and handling of blanks need agreement. |
| 721 | Number Solicited `mhnas_numbersolicited` | Not sent. The existing view uses a null placeholder; verify the target field and the RE source before mapping. |
| 722 | Package Code `mhnas_packagecode` | Sent RE `PACKAGEREF`; the live record returned the expected value. |
| 723 | Name `msnfp_identifier` | Sent RE `DESCRIPTION`; the live record returned the expected value. Workbook states a 150-character limit; verify current metadata and overflow handling. |
| 724 | Package ID `msnfp_packageid` | Dynamics generated the pilot ID and XREF captured it. |

Review the authoritative workbook and all other fields and defaults as
well. A field marked N may still have business, automation or target
implications.

## Business questions for a full load

These are historical questions for a future full-population decision. The
user has since confirmed Description for Package Name, the four incremental
update fields, and holding blank values. The accepted partial-FULL milestone
does not depend on reopening these questions.

1. **Scope and source:** Are RE Packages in scope despite the workbook
   listing FS rather than RE source fields? Which historical, active and
   ended Packages should be included?
2. **Parent relationships:** Must every Package have an Appeal and every
   Appeal a Campaign? How should missing, ambiguous or unavailable parents
   be handled, and should parents be migrated first?
3. **Campaign derivation:** Should the Package Campaign always come from
   its Appeal? What should happen where the relationships disagree or the
   Campaign is missing?
4. **Identification and duplicates:** Is RE Package ID the agreed stable
   identity? How should existing Dynamics records, duplicate source IDs,
   repeated Package codes and possible duplicate names be matched and
   reconciled?
5. **Fields and defaults:** Confirm the source and treatment of every
   migration/sync field, especially Expected Revenue, its currency, Number
   Solicited, Package Code and Name. What should happen to missing or
   over-length values, and are any exceptions approved?
6. **Gift Aid:** What should Gift Aid eligibility be for Campaigns, Appeals
   and Packages? Is the default Yes appropriate, and should the three DEV
   pilot records be corrected?
7. **Operating entity and automation:** What operating entity and owner
   should migrated records use? Which Dynamics automations, notifications,
   financial effects and defaults are permitted during migration?
8. **Dates and status:** Should source dates, active/inactive status or
   other historical Package fields be migrated? How should blanks,
   conflicting dates and ended Packages be represented?
9. **Transition changes:** After the initial load, which RE changes should
   create or update Dynamics records, how should deletions and conflicts be
   handled, and which system owns each field? When should the RE flow stop?
10. **Acceptance:** Who approves the mapping, exceptions and reconciliation,
    and what source, target and sample checks are needed before a full load
    is accepted?

## Future work when requested

- When the business requests a full-population load, agree scope and
  performance planning; reuse the current generalized, held-first FULL route
  and existing evidence. The 3,507-row preview is historical, not a current
  count. Resolve only actual outstanding blockers.
- Revisit omitted fields, Gift Aid, defaults and other business questions
  when requested. Do not recreate pilot records or clear their tracking.
- Incremental create/update code is prepared; the user deferred its test.
  A future approved DEV test must distinguish creates from updates and
  reconcile any uncertain write before retrying.

## Read-only proof

```sql
SELECT
    C.ID AS RE_CAMPAIGN_ID,
    C.CAMPAIGNCODE,
    C.CAMPAIGNDESCRIPTION AS CAMPAIGN_NAME,
    A.ID AS RE_APPEAL_ID,
    A.CAMPAIGNDESCRIPTION AS APPEAL_NAME,
    P.ID AS RE_PACKAGE_ID,
    P.PACKAGEREF AS PACKAGE_CODE,
    P.DESCRIPTION AS PACKAGE_NAME
FROM RAW.RAISERS_EDGE.VW_ODS_T_PACKAGES P
JOIN RAW.RAISERS_EDGE.VW_ODS_T_APPEALS A ON P.APPEALID = A.ID
JOIN RAW.RAISERS_EDGE.VW_ODS_T_CAMPAIGNS C ON A.CAMPAIGNCODE = C.ID
WHERE P.ID = 71;
```

```sql
SELECT GOLDEN_RECORD_ID, SOURCE_SYSTEM, SOURCE_RECORD_ID AS DYNAMICS_ID
FROM MDM_DB.GOLD.XREF
WHERE SOURCE_SYSTEM = 'DYNAMICS'
  AND GOLDEN_RECORD_ID IN ('CAMPAIGN:6', 'APPEAL:1359', 'PACKAGE:71')
ORDER BY GOLDEN_RECORD_ID;
```

```text
GET https://nasdatamig.crm11.dynamics.com/api/data/v9.2/campaigns(5c2f0f59-e3e9-f111-84e9-70a8a575b39d)?$select=campaignid,mha_sourceid,codename,name,statecode,statuscode,mha_eligibleforgiftaid,_mha_operatingentityid_value
GET https://nasdatamig.crm11.dynamics.com/api/data/v9.2/msnfp_appeals(1c6e4185-e8e9-f111-84e9-70a8a575b39d)?$select=msnfp_appealid,mha_sourceid,msnfp_identifier,_msnfp_campaignid_value,mha_eligibleforgiftaid
GET https://nasdatamig.crm11.dynamics.com/api/data/v9.2/msnfp_packages(c22c0f0d-efe9-f111-84e9-70a8a575b39d)?$select=msnfp_packageid,mha_sourceid,msnfp_identifier,mhnas_packagecode,_msnfp_appealid_value,_msnfp_campaignid_value,mha_eligibleforgiftaid
```
