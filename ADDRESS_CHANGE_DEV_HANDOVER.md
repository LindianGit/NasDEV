# Address Change DEV handover

## Closure status at 15 December 2026

The user considers this object closed for the current DEV partial-load
exercise. A 10-row real-address FULL run completed: **two records were
created and both returned Dynamics IDs were captured in GOLD.XREF; eight
rows were held as possible duplicates**. An earlier one-row run held one
additional possible duplicate. These are possible matches, not confirmed
duplicates. The earlier synthetic pilot is separate from these results.

| RE constituent-address link ID | Result | Dynamics record |
|---|---|---|
| 8905 | CREATED; XREF captured | [Open](https://nasdatamig.crm11.dynamics.com/main.aspx?pagetype=entityrecord&etn=mha_addresschange&id=da081847-d6f8-f111-a2d0-7c1e5202a949) |
| 46083 | CREATED; XREF captured | [Open](https://nasdatamig.crm11.dynamics.com/main.aspx?pagetype=entityrecord&etn=mha_addresschange&id=3a2008c3-d6f8-f111-a2d0-70a8a575b916) |
| 8825, 9247, 25568, 45871, 45960, 58767, 59010, 59699 | HOLD_DUPLICATE | Not created by this run |
| 59436 | HOLD_DUPLICATE in preceding run | Not created by this run |

This proves a small DEV partial load, not a full-volume load or incremental
processing. Historical scope is a valid constituent-address `DATE_TO`
before the current date. Records are subject to unique source/address and
party resolution, privacy, field-length, existing tracking/XREF and live
Dynamics checks. The user approved real-address creation in DEV and chose
to hold possible matches.

The duplicate filter compares populated source address fields for the same
party; blank target values count as possible matches, and formatting
differences can evade an exact comparison. Country is omitted pending the
workbook's ISO-country mapping. Star-only masked values are omitted; do not
assume all possible masking formats are detected.

Use the standalone FULL pipeline with one writer, the create gate enabled
only for an approved DEV run, and at most ten selected rows. It excludes
tracked source IDs. Reconcile the entire run after a failure because
iterations may continue. Never clear or recreate the tracking ledger to
retry. Larger full loads and performance tuning are future work when
requested by the business.

The incremental pipeline is a **non-dispatching preview** that fails
explicitly: change detection, updates and incremental dispatch are not
implemented. Held duplicate review and ISO-country mapping remain future
work; they do not invalidate the accepted DEV partial-load result.

| Current local definition | Purpose |
|---|---|
| [FULL preview](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_ADDRESSCHANGE_FULL_PREVIEW_DEV.sql) | Historical scope, eligibility and holds. |
| [FULL requests](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_ADDRESSCHANGE_FULL_REQUESTS_DEV.sql) | Real-address payload, duplicate filter and fingerprint. |
| [FULL tracking table](./MDM_DB/GOLD/Tables/ADDRESSCHANGE_FULL_TRACKING_DEV.sql) | Create-once hybrid tracking ledger. |
| [FULL tracking procedures](./MDM_DB/GOLD/Procedures/SP_ADDRESSCHANGE_FULL_TRACKING_DEV.sql) | Caller-rights reservation and owner-rights transactional capture into tracking and GOLD.XREF. |
| [FULL pipeline](<./ADF Pipeline/Dynamics/PL_D365_ADDRESSCHANGE_FULL_DEV.json>) | Sequential DEV create and capture worker. |
| [Incremental preview](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_ADDRESSCHANGE_INCREMENTAL_PREVIEW_DEV.sql) | Held create/update/review routing, with no dispatch. |
| [Incremental pipeline](<./ADF Pipeline/Dynamics/PL_D365_ADDRESSCHANGE_INCREMENTAL_DEV.json>) | Explicitly fails until incremental processing is implemented. |

### Reservation and tracking notes

Reservation uses caller rights so request validation runs under the Script
activity's role. A failed request's fingerprint matched under
`R_NAS_ETL_DEV`, but not under the procedure's former `ACCOUNTADMIN` owner
role. The exact source of that role-dependent difference was not established.
The user granted the ETL role `INSERT` on the DEV ledger; this also permits
direct inserts, which must not bypass the reservation procedure.

The original unique constraint on nullable `D365_GUID` blocked a second
reservation. The user replaced it with an active unique constraint on
`(D365_GUID, GUID_UNIQUE_SCOPE)`. Procedures set the scope to the source ID
while pending and zero when captured, and validate it during capture.
Snowflake did not support changing this hybrid-table column to `NOT NULL`;
it is nullable, so direct writes can bypass the intended uniqueness
invariant. Keep writes through the procedures and use one writer.

## Earlier synthetic pilot (27 November 2026)

**One synthetic Address Change record was created and verified in Dynamics
DEV by API readback and the user's Power Apps table inspection.** Its Party
was resolved from an RE constituent-address link through Snowflake.

ADF failed after creation when its Snowflake role could not access the
isolated capture procedure. The returned ID was manually reconciled into
test-only tracking. Required permissions were subsequently granted and the
capture procedure was successfully called using the ADF role alone.

At that time this demonstrated a synthetic DEV write, not migration of real
RE address values or a fully verified automated capture/audit flow.
**Do not rerun the POST, remove the tracking row or clear guards to retry.**

| Item | Value |
|---|---|
| Workbook | [Mapping V6](<./NAS DM Source to Target Mappings Current WIP 1.xlsx>), rows 2782-2808 |
| Dynamics object / entity set | `mha_addresschange` / `mha_addresschanges` |
| Dynamics primary ID | `mha_addresschangeid` |
| RE constituent-address link ID | `8478` |
| DEV Account | `e9054cfe-3359-f111-a825-6045bd0f7c7f` |
| Created Dynamics ID | `27db1744-52ea-f111-84e9-7c1e5202a949` |
| Test identity | `ADDRESSCHANGE_TEST:8478` |
| Reserved real migration identity | `ADDRESSCHANGE:8478`; not used to capture this test |
| Tracking table | `AUDIT_DB.MONITORING.ADDRESSCHANGE_PILOT_TRACKING_DEV` |
| Pipeline / source / entity parameters | `D365_ADDRESSCHANGE_PILOT` / `SNOWFLAKE_DEV` / `ADDRESSCHANGE_TEST` |
| TestRowsPerCombo | `1` |
| Target environment URL | `https://nasdatamig.crm11.dynamics.com` |

## Source checks and pilot selection

The supplied source metadata confirmed:

- Address values in `RAW.RAISERS_EDGE.VW_ODS_T_ADDRESSES`.
- Constituent-address links in
  `RAW.RAISERS_EDGE.VW_ODS_T_CONSTITUENTADDRESSES`.
- Join: constituent-address `ADDRESS_ID` to address `ID`.

User-supplied aggregate profiling returned:

| Check | Result |
|---|---:|
| Constituent-address link rows | 2,125,713 |
| Distinct link IDs | 2,125,713 |
| Missing link IDs, constituents or address IDs | 0 each |
| Links resolving to exactly one address | 2,125,713 |
| Links to duplicate address IDs / missing addresses | 0 each |
| Links with `PREFERRED = 1` | 0 |
| Links with `PREFERRED = 0` | 724,850 |
| Links with a nonblank end date | 122,904 |

These are point-in-time extract counts, not approved migration scope.
The remaining preferred-flag values were not profiled; do not interpret
`PREFERRED` as a reliable current-address selector yet.

Candidate `8478` had a parseable end date before the selection date, one
source link and one address, one golden record, known non-suppressed privacy
status, and one matching Dynamics Account identity across golden IDs and
Dynamics XREF. At the time, the end date was only a technical selection
criterion, not a verified address-change event date. The later DEV FULL
scope is historical links with a valid `DATE_TO` before today.

The user selected synthetic address values and confirmed DEV creation was
safe from unwanted automation effects. Real address values were neither
returned in the preview nor included in the request.

## Payload and target evidence

The request contained exactly:

```json
{
  "mha_address_line1": "SYNTHETIC TEST ADDRESS 8478",
  "mha_name": "TEST-ADDRESSCHANGE-8478",
  "mha_partyid_account@odata.bind": "/accounts(e9054cfe-3359-f111-a825-6045bd0f7c7f)"
}
```

Before dispatch, the Account was active (`statecode = 0`) and a search for
the test name returned no records.

After dispatch, the user supplied API readback confirming:

| Target field | Returned value |
|---|---|
| `mha_addresschangeid` | `27db1744-52ea-f111-84e9-7c1e5202a949` |
| `mha_address_line1` | `SYNTHETIC TEST ADDRESS 8478` |
| `_mha_partyid_value` | `e9054cfe-3359-f111-a825-6045bd0f7c7f` |
| `mha_name` | `27/11/2026 11:04` |

The user subsequently located the record in Power Apps.
**Dynamics returned a timestamp instead of the submitted test name.**
The mechanism was not established. Do not rely on the name marker for
future duplicate detection. Live metadata identifies `mha_name` as text,
not a date field, despite its display label "Changed On".

Other address fields, country, dates, owner and status were not sent.
Country is a create-valid string, not a lookup, in the supplied live
metadata. All seven address strings have a maximum length of 100;
`mha_name` has a maximum length of 850. Party is create-valid and
application-required.

## ADF failure, reconciliation and permissions

The capture activity attempted:

```sql
CALL AUDIT_DB.MONITORING.SP_CAPTURE_ADDRESSCHANGE_PILOT_DEV(
    '27db1744-52ea-f111-84e9-7c1e5202a949'
);
```

It failed with:

```text
SQL compilation error:
Unknown user-defined function AUDIT_DB.MONITORING.SP_CAPTURE_ADDRESSCHANGE_PILOT_DEV.
```

Snowflake query history identified query
`01c8b098-0002-7a47-0002-472a022300c6`, user `U_NAS_ETL_DEV`,
role `R_NAS_ETL_DEV`, and status `FAILED_WITH_ERROR`.

Initial worksheet tests appeared successful with primary role
`R_NAS_ETL_DEV`, but secondary roles included `ACCOUNTADMIN`. Repeating
the checks with secondary roles disabled exposed missing access to
`AUDIT_DB.MONITORING`. This establishes a permissions problem consistent
with the ADF capture failure.

The verified Dynamics ID was manually captured under `ACCOUNTADMIN`.
The tracking row returned:

```text
ADDRESSCHANGE_TEST:8478
27db1744-52ea-f111-84e9-7c1e5202a949
2026-11-27 11:15:26.048 Z
```

The user successfully applied:

```sql
GRANT USAGE ON DATABASE AUDIT_DB TO ROLE R_NAS_ETL_DEV;
GRANT USAGE ON SCHEMA AUDIT_DB.MONITORING TO ROLE R_NAS_ETL_DEV;
GRANT SELECT ON TABLE
    AUDIT_DB.MONITORING.ADDRESSCHANGE_PILOT_TRACKING_DEV
TO ROLE R_NAS_ETL_DEV;
GRANT USAGE ON PROCEDURE
    AUDIT_DB.MONITORING.SP_CAPTURE_ADDRESSCHANGE_PILOT_DEV(VARCHAR)
TO ROLE R_NAS_ETL_DEV;
```

With `USE SECONDARY ROLES NONE`, the ADF role subsequently read one
tracking row and called the procedure with the existing matching ID,
returning `CAPTURED`. The procedure accepts that matching row without
inserting another; this return value does not mean a new row was inserted.

**Automatic capture for this synthetic pilot was not reverified after the
fix.** The user found no writeback-state row for the test identity. Audit
logging for the original synthetic run remains unresolved. The later
standalone FULL pipeline did capture two real-address records into GOLD.XREF.

## Files and safety

| File | Purpose |
|---|---|
| [Tracking setup](./AUDIT_DB/Config/ADDRESSCHANGE_PILOT_TRACKING_DEV.sql) | DEV-only table and owner-executed capture procedure; validates GUIDs and rejects conflicting or duplicate tracking rows. |
| [Preview](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_ADDRESSCHANGE_PILOT_PREVIEW_DEV.sql) | Fixed source link, privacy and Account checks; synthetic-only payload. |
| [Requests](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_ADDRESSCHANGE_PILOT_REQUESTS_DEV.sql) | Exact three-field payload, DEV URL and identity guards; uses Campaign metadata as a connection template. |
| [Dispatcher](<./ADF Pipeline/Dynamics/PL_D365_DISPATCHREQUESTS.json>) | Approved pilot wrappers for request selection, returned ID selection and isolated capture. |
| [Load gates](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_REF_LOAD_GATE.sql) | Address slot, address type and country gates remain unchanged and open. |

The generic XREF procedure's supplied `GET_DDL` and `DESCRIBE` outputs
contained a blank body. Its handling of a synthetic identity could not be
verified, so the user approved isolated tracking and local dispatcher
updates. This pilot does not write its ID into shared GOLD.XREF.

The three dispatcher wrappers passed JSON and expression delimiter checks;
removing them restored the previous expressions exactly before related
description updates. The user validated the updated pipeline in ADF.
This is not a regression test of earlier object routes.

The user confirmed that dataset `DS_Snowflake_Metadata` uses `LS_Snowflake`;
the capture activity also uses `LS_Snowflake`.

The final supplied checks showed **zero dispatchable rows, one tracking
row and no test writeback-state row**. Tracking currently blocks repeat
dispatch. The guards and tracking writes are not concurrency-safe; do not
overlap writers or use this pilot as a full-load retry design.

## Demonstrable proof: RE extract -> Snowflake -> Dynamics

### RE extract held in Snowflake

This query displays only technical IDs and counts, not real address values.
It is not direct verification inside the RE application. A result from this
specific proof query was not supplied at handover time.

```sql
SELECT CA.ID AS RE_CONSTITUENT_ADDRESS_ID,
       CA.ADDRESS_ID AS RE_ADDRESS_ID,
       COUNT(*) AS JOINED_ROWS
FROM RAW.RAISERS_EDGE.VW_ODS_T_CONSTITUENTADDRESSES CA
JOIN RAW.RAISERS_EDGE.VW_ODS_T_ADDRESSES A
    ON A.ID = CA.ADDRESS_ID
WHERE CA.ID = 8478
GROUP BY CA.ID, CA.ADDRESS_ID;
```

Expected: one joined row. The earlier candidate and fixed-preview outputs
already established the source-link and resolved-Party path.

### Snowflake tracking and repeat-dispatch guard

```sql
SELECT TEST_KEY, D365_GUID, CAPTURED_AT
FROM AUDIT_DB.MONITORING.ADDRESSCHANGE_PILOT_TRACKING_DEV
WHERE TEST_KEY = 'ADDRESSCHANGE_TEST:8478';

SELECT COUNT(*) AS DISPATCHABLE_ROWS
FROM INTEGRATION_DB.DYNAMICS.VW_D365_ADDRESSCHANGE_PILOT_REQUESTS_DEV;

SELECT ENTITY_ID, GOLDEN_RECORD_ID
FROM AUDIT_DB.MONITORING.D365_WRITEBACK_STATE
WHERE GOLDEN_RECORD_ID = 'ADDRESSCHANGE_TEST:8478';
```

Latest supplied results: one matching tracking row, zero dispatchable
requests and no writeback-state row.

### Dynamics API and UI

```text
https://nasdatamig.crm11.dynamics.com/api/data/v9.2/mha_addresschanges(27db1744-52ea-f111-84e9-7c1e5202a949)?$select=mha_addresschangeid,mha_name,mha_address_line1,_mha_partyid_value
```

[Open the record](https://nasdatamig.crm11.dynamics.com/main.aspx?pagetype=entityrecord&etn=mha_addresschange&id=27db1744-52ea-f111-84e9-7c1e5202a949).
Alternatively, select the matching environment in Power Apps, open
Tables -> Address Change -> Data, and display Line 1. Find
`SYNTHETIC TEST ADDRESS 8478`, not the submitted name marker.

Historical manager-facing wording for the synthetic pilot:

> A synthetic Address Change record was successfully created in Dynamics
> DEV using a Party resolved from RE through Snowflake. Its returned ID was
> manually reconciled into isolated tracking. Real-address mapping,
> automatic ADF capture and audit verification remain outstanding.

## Full mapping: workbook rows 2782-2808

The Y/N column is the workbook's "Required field for migration/sync".
`A` is `RAW.RAISERS_EDGE.VW_ODS_T_ADDRESSES`; `CA` is
`RAW.RAISERS_EDGE.VW_ODS_T_CONSTITUENTADDRESSES`, joined on
`CA.ADDRESS_ID = A.ID`. "Not sent" means absent from the FULL payload;
it does not assert what Dynamics ultimately stores.

| Row | Dynamics display / logical field | Workbook | Source / FULL-load treatment |
|---:|---|:---:|---|
| 2782 | Created By / `createdby` | N | Not sent; Dynamics-managed audit field. |
| 2783 | Created On / `createdon` | N | Not sent; Dynamics-managed audit field. |
| 2784 | Created By (Delegate) / `createdonbehalfby` | N | Not sent. |
| 2785 | Import Sequence Number / `importsequencenumber` | N | Not sent. |
| 2786 | City / `mha_address_city` | Y | `A.CITY`, trimmed; omitted when blank or star-only masked. |
| 2787 | Country / `mha_address_country` | Y | **Not sent.** Workbook calls for Country Description to ISO-country reference mapping; mapping is not implemented. Target is text. |
| 2788 | Line 1 / `mha_address_line1` | Y | `A.ADDRESSLINE1`, trimmed; omitted when blank or star-only masked. |
| 2789 | Line 2 / `mha_address_line2` | Y | `A.ADDRESSLINE2`, trimmed; omitted when blank or star-only masked. |
| 2790 | Line 3 / `mha_address_line3` | Y | `A.ADDRESSLINE3`, trimmed; omitted when blank or star-only masked. Workbook says line 4 is not required. |
| 2791 | Postal Code / `mha_address_postalcode` | Y | `A.POSTCODE`, trimmed; omitted when blank or star-only masked. |
| 2792 | County / `mha_address_stateorprovince` | Y | `A.COUNTYDESCRIPTION`, trimmed; omitted when blank or star-only masked. |
| 2793 | Address Change / `mha_addresschangeid` | N | Dynamics-generated ID is captured into the DEV tracking ledger and GOLD.XREF after a successful create. |
| 2794 | Changed On / `mha_name` | N | Not sent. This is a text field; the synthetic pilot returned a Dynamics timestamp rather than its submitted test name. RE `DATE_TO` is not mapped here. |
| 2795 | Party / `mha_partyid` | Y | `CA.CONSTITUENT_ID` resolves through RE and Dynamics GOLD.XREF and golden IDs. The unique Contact or Account is sent with the matching `mha_partyid_contact@odata.bind` or `mha_partyid_account@odata.bind`. |
| 2796 | Modified By / `modifiedby` | N | Not sent; Dynamics-managed audit field. |
| 2797 | Modified On / `modifiedon` | N | Not sent; Dynamics-managed audit field. |
| 2798 | Modified By (Delegate) / `modifiedonbehalfby` | N | Not sent. |
| 2799 | Record Created On / `overriddencreatedon` | N | Not sent; workbook says the RE value is not required. |
| 2800 | Owner / `ownerid` | N | Not sent; no RE owner mapping implemented. |
| 2801 | Owning Business Unit / `owningbusinessunit` | N | Not sent. |
| 2802 | Owning Team / `owningteam` | N | Not sent. |
| 2803 | Owning User / `owninguser` | N | Not sent. |
| 2804 | Status / `statecode` | N | Not sent. |
| 2805 | Status Reason / `statuscode` | N | Not sent. |
| 2806 | Time Zone Rule Version Number / `timezoneruleversionnumber` | N | Not sent. |
| 2807 | UTC Conversion Time Zone Code / `utcconversiontimezonecode` | N | Not sent. |
| 2808 | Version Number / `versionnumber` | N | Not sent. |

The six mapped address strings have a 100-character limit. Requests exceeding
the limit or with no usable mapped address value are held. Null values are
omitted from the payload rather than sent as explicit nulls.

### Source identity and selection, not target payload fields

| Source / technical field | Treatment |
|---|---|
| `CA.ID` | Source link ID used for this load; tracking and GOLD.XREF use `ADDRESSCHANGE:<CA.ID>`. |
| `CA.ADDRESS_ID` | Joins the source address; not sent to Dynamics. |
| `CA.DATE_TO` | Parsed for historical selection before today; not sent as Changed On. |
| Privacy, party IDs, existing tracking and XREF | Used as eligibility and replay guards; not address payload fields. |

Future work, when requested, includes review of held possible duplicates,
ISO-country mapping, incremental change detection and updates, and planning
and performance tuning for a full-volume load. The earlier synthetic
pilot's audit gap remains historical and is separate from the confirmed
FULL tracking and XREF capture.
