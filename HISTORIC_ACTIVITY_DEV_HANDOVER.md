# Historic Activity DEV handover

## Bounded initial-load tests: 14 December 2026

The user approved reuse of the pilot's synthetic subject, Action ID as
Source ID and midnight UTC date for the DEV load. The user also chose to
include Actions with notes while omitting note content for now, and approved
read-only use of the existing Action and Action Notes source views. Both
views reference `RAW_PROD`; the route itself reads Actions, not note text.
The existing central `HISTORIC_ACTIVITY_SCOPE` gate was not changed.

The preview for RE Action IDs 1 to 1000 returned 830 rows: 15 potential
candidates, 814 held for customer or identity issues, and the existing
pilot. Before the new tests, 12 candidates were Account-linked; Contact
support was subsequently added. These are sample counts, not full-load
population counts.

| RE Action ID | Customer | Pipeline run ID | Dynamics ID | Result |
|---:|---|---|---|---|
| `26` | Account | `d7485aec-75d6-4389-ad6b-aade6ec42985` | `cc2875b2-a8f7-f111-a2d0-7c1e5202a949` | Tracking and XREF `CREATED`/matching; user verified subject, source ID, Account and displayed date `1999-09-01` |
| `532` | Contact | `7e3dd31b-9c15-40d7-b161-e9098e93a70b` | `a0239dce-acf7-f111-a2d0-70a8a575b39d` | Tracking and XREF `CREATED`/matching; user verified subject, source ID, Contact and displayed date `1999-07-07` |

Both customer bindings have been tested with one record. Separate HTTP or
writeback-audit results for these two runs were not supplied. The user
validated the pipeline in ADF DEV; publication was not confirmed. Do not
recreate either test record or the earlier pilot `24`.

The standalone pipeline defaults its create gate to off and supports
sequential batches of 1 to 10 within a selected Action ID range. Its default
range is 1 to 1000. Use one writer; the live duplicate check searches Source
ID and cannot detect existing activities without that ID. A bounded ID range
does not guarantee that Snowflake avoids scanning more source data. After a
failed or uncertain POST, reconcile the entire batch before another run,
because later sequential iterations can still execute. Never replace or clear
the create-once tracking table.

This proves bounded DEV processing, not a full-volume load or incremental
sync. The 74 million-row source requires performance work before scaling.
The midnight UTC date was approved for DEV and the two displayed dates above
were confirmed; different time zones can display different dates.

### Full workbook mapping

The table includes all Historic Activity fields in workbook Mapping V6,
rows 392–419. `Y` means marked for migration, `N` means not marked for
migration, and `—` means blank; these flags do not establish API requirements.
`A` is `RAW.RAISERS_EDGE.VW_ODS_T_ACTIONS`; `N` is
`RAW.RAISERS_EDGE.VW_ODS_T_ACTIONNOTES`.

| Row | Workbook source / notes | Snowflake / DEV treatment | Dynamics field | Flag |
|---:|---|---|---|:---:|
| 392 | Review whether creator can be retained | Not identified; not sent | `createdby` | — |
| 393 | — | Not sent | `createdon` | N |
| 394 | — | Not identified; not sent | `createdonbehalfby` | — |
| 395 | Check whether needed | Not sent | `importsequencenumber` | N |
| 396 | FS: Action Date | `A.DATE` → midnight UTC; sent, displayed dates verified for two tests | `mha_activitydate` | Y |
| 397 | — | Communication type/channel candidates; choice mapping unconfirmed, not sent | `mha_activitytype` | Y |
| 398 | Campaign mapping requires discussion | `A.CAMPAIGNCODE` is a candidate; not sent | `mha_campaignid` | — |
| 399 | FS: constituent ID; Contact or Account | `A.CONSTITUENTID` → XREF; both bindings tested | `mha_customerid` | Y |
| 400 | Description approach requires discussion | `N.ACTUALNOTES` / `N.DESCRIPTION` are candidates, but no approved mapping, multi-note or privacy rule; **not sent** | `mha_description` | — |
| 401 | — | Dynamics-generated ID captured in tracking and XREF | `mha_historicactivityid` | N |
| 402 | — | Mapping not confirmed; not sent | `mha_identifier` | N |
| 403 | — | Fixed `Raisers Edge`; sent | `mha_source` | Y |
| 404 | RE: Action Import ID | Import ID not in Action extract; `A.ID` sent provisionally | `mha_sourceid` | Y |
| 405 | RE: Action Subject | Original subject not in Action extract; synthetic `RE Action <ID>` sent | `mha_subject` | Y |
| 406 | RE: Action Notepad Title | `N.TITLE` is a candidate; multi-note rule and target field availability unconfirmed, not sent | `mhnas_title` | Y |
| 407 | — | Not identified; not sent | `modifiedby` | N |
| 408 | — | Not sent | `modifiedon` | N |
| 409 | — | Not identified; not sent | `modifiedonbehalfby` | N |
| 410 | RE: Action Created On | Not in Action extract; not sent | `overriddencreatedon` | Y |
| 411 | — | Target default needs verification; not sent | `ownerid` | N |
| 412 | Requirement awaiting confirmation | Mapping not confirmed; not sent | `owningbusinessunit` | — |
| 413 | — | Mapping not confirmed; not sent | `owningteam` | — |
| 414 | Text-field approach requires discussion | Mapping not confirmed; not sent | `owninguser` | — |
| 415 | — | Not sent; target default not verified | `statecode` | N |
| 416 | RE: Action Status; status codes needed | `A.STATUSCODE` / `A.STATUSDESCRIPTION` are candidates; mapping unconfirmed, not sent | `statuscode` | Y |
| 417 | — | Not sent | `timezoneruleversionnumber` | N |
| 418 | — | Not sent | `utcconversiontimezonecode` | N |
| 419 | — | Not sent | `versionnumber` | N |

The user chose omission for this DEV route, not a conclusion that notes are
unavailable or unnecessary. Action notes may contain sensitive text; do not
include them in shared diagnostics.

Local initial-load definitions:

- [Preview](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_HISTORICACTIVITY_FULL_PREVIEW_DEV.sql)
- [Requests](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_HISTORICACTIVITY_FULL_REQUESTS_DEV.sql)
- [Tracking table](./MDM_DB/GOLD/Tables/HISTORICACTIVITY_FULL_TRACKING_DEV.sql)
- [Tracking procedures](./MDM_DB/GOLD/Procedures/SP_HISTORICACTIVITY_FULL_TRACKING_DEV.sql)
- [Standalone ADF pipeline](<./ADF Pipeline/Dynamics/PL_D365_HISTORICACTIVITY_FULL_DEV.json>)
- [Source-to-target workbook](<./NAS DM Source to Target Mappings Current WIP 1.xlsx>)

## Historical technical pilot

## Status and scope

One Raiser’s Edge (RE) Action was prepared as a notes-free technical pilot
for Dynamics DEV. A later check returned HTTP 201 and Dynamics XREF ID
`d8d2f130-03ea-f111-84e9-70a8a575b39d`; the user confirmed the subject,
source ID, Account and displayed date matched. Do not rerun the pilot.

The objective is a full DEV load where feasible; otherwise, the strongest
practical pilot. This pilot is not a full load or an ongoing update process.
All work remains DEV-only.

| Item | Value |
|---|---|
| Workbook | [Source-to-target workbook](<./NAS DM Source to Target Mappings Current WIP 1.xlsx>), Mapping V6, rows 392-419 |
| Dynamics object | `mha_historicactivity`, entity set `mha_historicactivities` |
| RE source extracts | `RAW.RAISERS_EDGE.VW_ODS_T_ACTIONS` and `VW_ODS_T_ACTIONNOTES` |
| Pilot RE Action | `24` |
| Pilot XREF key | `HISTORICACTIVITY:24` |
| Pipeline ID | `D365_HISTORICACTIVITY_PILOT` |

## What we did and why

1. Reviewed the workbook, the supplied RE extract columns and live Dynamics
   metadata. Dynamics reports `mha_subject` as application-required and
   create-valid. The supplied Action columns do not include the workbook's
   Action Subject, Import ID or Created On fields.
2. Profiled the RE extracts without returning activity or note text. At that
   point there were **73,969,858 Action rows**, the same number of distinct
   Action IDs, no missing constituent IDs, and a parseable date in the first
   ten characters of every Action date. **69,998,490 Action rows** had at
   least one related note. These are point-in-time extract counts, not an
   approved migration scope.
3. Prepared a read-only candidate view that excludes Actions with notes and
   checks constituent XREF, known non-suppressed privacy status and a unique
   Dynamics Contact or Account identity. It returned candidate Action `24`
   with an Account. The user approved a synthetic subject and Action ID as
   provisional pilot mappings, omitting notes, type and original created date.
4. The user confirmed DEV creation would not trigger unwanted external
   actions. Live metadata confirmed the Account navigation property and
   entity set. Activity Date is displayed as DateOnly but has UserLocal
   behaviour; the user approved midnight UTC for this pilot, with later API
   and UI date verification. This was subsequently approved for the bounded
   DEV route, not as a general time-zone rule.
5. The fixed preview found Action `24`, date `1999-09-01`, and Account
   `199c60cd-02e1-f111-84ea-70a8a575b5fc`. A live Dynamics search found
   no matching source ID or synthetic subject, and the Account was active.
   The search was a point-in-time check, not a complete duplicate strategy.
6. With the user's permission, added a fixed one-record request and local
   shared-dispatcher routing. The compiled request view returned one POST
   with the five approved fields. The user reported ADF success; later XREF,
   HTTP 201 and Dynamics checks are recorded above.

## Pilot payload and limitations

| Field | Pilot treatment |
|---|---|
| `mha_subject` | Synthetic `RE Action 24`; not the original Action Subject |
| `mha_source` | `Raisers Edge` |
| `mha_sourceid` | RE Action ID `24`; not a verified Action Import ID |
| `mha_activitydate` | `1999-09-01T00:00:00Z`; verify API and UI date |
| `mha_CustomerId_account@odata.bind` | Verified DEV Account binding |
| Notes, title and description | Omitted; selected source Action has no note rows |
| Activity type, original created date and source status | Omitted; mappings remain open |

The pilot does not establish that the synthetic subject or RE Action ID is
the correct business mapping for a full load. It does not prove that the
Activity Date appears as the intended date in every user's time zone.
Dynamics state, status, owner and other defaults must be checked on readback;
the pilot did not send them.

The workbook's Action Date and constituent ID entries are in its FS source
columns. Its RE source column names Action Import ID, Subject, Notepad Title,
Created On and Status. The supplied live target attribute list did not
include the workbook's `mhnas_title`; investigate before mapping it.

## Code and safety

| File | Change or role |
|---|---|
| [Candidate view](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_HISTORICACTIVITY_PILOT_CANDIDATES_DEV.sql) | Read-only privacy and identity screening; excludes Actions with notes. |
| [Pilot preview](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_HISTORICACTIVITY_PILOT_PREVIEW_DEV.sql) | Fixed Action `24`, source-uniqueness check and provisional five-field payload. |
| [Pilot requests](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_HISTORICACTIVITY_PILOT_REQUESTS_DEV.sql) | Fixed DEV POST, exact payload and customer checks, plus state and XREF exclusion guards. Uses the Campaign metadata row as a DEV connection template. |
| [Dispatcher JSON](<./ADF Pipeline/Dynamics/PL_D365_DISPATCHREQUESTS.json>) | Added the pilot request-view route, returned `mha_historicactivityid` selection and XREF capture branch. |
| [Load gates](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_REF_LOAD_GATE.sql) | `HISTORIC_ACTIVITY_SCOPE` remains open; it was not changed for this pilot. |

The preview's `PREVIEW_DISPATCH_ALLOWED = FALSE` is informational; the
separate request view applies its own guards. After a successful capture or
writeback-state entry, a candidate or request may no longer be returned.
That alone does not prove creation.

The dispatcher JSON parsed and its changed expressions passed static quote
and delimiter checks. Removing the three Historic Activity wrappers restored
the previous expressions exactly. This is not a live regression test of
earlier objects. The generic XREF procedure has worked for other pilots, but
its local export has an empty body; the Historic Activity pilot's XREF was
subsequently verified as recorded above.

The duplicate, state and XREF checks are not atomic, and Snowflake extracts
can lag. ADF lookup output can expose the Account GUID and Activity Date.
Do not run concurrent creates or blindly retry an uncertain POST; reconcile
ADF activity results, live Dynamics, XREF and writeback state first.

## Read-only proof: RE, Snowflake, Dynamics

The RE query below reads an **extract in Snowflake**, not the live RE
application. Current source data is not an immutable record of what was
sent. Keep personal activity and note text out of shared evidence.

### 1. RE source extract

```sql
SELECT ID, DATE
FROM RAW.RAISERS_EDGE.VW_ODS_T_ACTIONS
WHERE ID = 24;

SELECT COUNT(*) AS NOTE_ROWS
FROM RAW.RAISERS_EDGE.VW_ODS_T_ACTIONNOTES
WHERE ACTIONID = 24;
```

### 2. Snowflake

```sql
SELECT GOLDEN_RECORD_ID, SOURCE_RECORD_ID AS DYNAMICS_ID
FROM MDM_DB.GOLD.XREF
WHERE SOURCE_SYSTEM = 'DYNAMICS'
  AND GOLDEN_RECORD_ID = 'HISTORICACTIVITY:24';

SELECT LAST_HTTP_STATUS, IS_RETRYABLE, ATTEMPT_NO,
       LAST_ATTEMPTED_AT, LAST_ERROR_CODE
FROM AUDIT_DB.MONITORING.D365_WRITEBACK_STATE
WHERE ENTITY_ID = 'HISTORICACTIVITY'
  AND GOLDEN_RECORD_ID = 'HISTORICACTIVITY:24';
```

Confirm exactly one valid Dynamics ID in XREF and inspect the ADF POST,
capture and audit results. A successful pipeline can also represent zero
dispatched rows.

### 3. Dynamics DEV

```text
GET https://nasdatamig.crm11.dynamics.com/api/data/v9.2/mha_historicactivities?$select=mha_historicactivityid,mha_source,mha_sourceid,mha_subject,mha_activitydate,_mha_customerid_value,statecode,statuscode&$filter=mha_sourceid%20eq%20%2724%27%20or%20mha_subject%20eq%20%27RE%20Action%2024%27
```

Confirm exactly one matching pilot record, its ID matches XREF, its Account
matches the pilot, and source, subject and API date match the payload.
Verify the displayed date in Dynamics UI as well. If a result is missing,
duplicated or inconsistent, reconcile before deciding whether to retry.

## Business questions for a full load

1. **Scope and retention:** Which Actions and historical periods are in
   scope? Should all 73.9 million profiled rows be considered, and what
   retention or exclusion rules apply?
2. **Privacy and notes:** Which Action subjects, note titles and note
   contents may be migrated to Dynamics? What access controls, retention and
   treatment of suppressed or unresolved constituents are required?
3. **Identity and duplicates:** Is RE Action ID or Action Import ID the
   stable source identity? Where is Import ID extracted, and how should
   existing Dynamics activities and duplicates be matched?
4. **Subject and description:** Where is the original Action Subject?
   How should missing subjects, multiple notes, titles and descriptions be
   represented? Is `mhnas_title` available in the target?
5. **Customer and relationships:** Confirm Contact/Account resolution and
   the rules for missing or ambiguous customers, Campaigns and other links.
6. **Type and status:** How do RE communication type, channel, completed
   flag and status map to Dynamics Activity Type and Status Reason? What
   should happen for unknown or unmapped values?
7. **Dates and ownership:** Where is the original created date? How should
   Action dates, timestamps, time zones, owners and target defaults be
   handled, including dates missing or invalid at load time?
8. **Automation and acceptance:** Which Dynamics automations may run during
   migration? Who approves scope, mappings, privacy controls, exceptions
   and reconciliation before a full load?
9. **Transition:** Which RE changes should create or update activities
   until retirement, and how should deletes and conflicts be handled?

## Work before a full load

1. Continue bounded DEV batches when requested and reconcile each batch;
   investigate identity and customer holds without repeating pilot checks.
2. Resolve remaining mappings and privacy rules, including how to handle
   multiple notes and whether the target title field exists.
3. Address duplicate detection for existing activities without the chosen
   Source ID, and investigate scaling and performance before a full run.
4. Separately design and test the incremental update path.
