# Canvasser DEV handover

## Status and scope

The original pilot and a separate one-record partial load have created real
source-backed Canvassers in DEV. The partial load's tracking and XREF IDs
match, and the user confirmed the Contact and start date in Dynamics.
These are provisional technical assignments, not a confirmed business
population or a full-volume load.

The user reports applying the subsequent email-to-User matching change and
chose not to test it yet. The changed route, Account binding, `ALL` path,
full-volume execution and incremental updates remain untested. All work and
any further testing remain in DEV.

| Item | Value |
|---|---|
| Workbook object name | Canvasser; the workbook calls the table Canvassers |
| Dynamics logical name | `mhnas_canvasser` |
| Dynamics entity set | `mhnas_canvassers` |
| RE relationship extract | `RAW.RAISERS_EDGE.VW_ODS_T_RELATIONSHIPS` |
| RE constituent extract | `RAW.RAISERS_EDGE.VW_ODS_T_CONSTITUENT` |
| Pilot pipeline ID | `D365_CANVASSER_PILOT` |
| Pilot XREF key | `CANVASSER:189986` |

The Dynamics logical name and entity set were checked against DEV metadata;
the live display label was not checked. The Snowflake views are RE extracts,
not the live RE application.

## What was done

1. Reviewed Canvasser in the local WIP workbook, **Mapping V6**, rows
   2809-2830, and checked Dynamics DEV metadata and RE source information.
2. Profiled relationship rows involving flagged canvassers and reviewed
   relationship descriptions. A canvasser flag alone does not establish that
   a relationship is a canvassing assignment.
3. Selected RE relationship `189986`, with constituent `672036` and related
   constituent `395086`. The latter is flagged as a canvasser and was
   matched to an active Dynamics System User using an identifier verified by
   the user. The Dynamics Contact was also confirmed active.
4. The user could not confirm whether this is a genuine canvassing
   assignment and explicitly approved the pair **only as a provisional DEV
   technical test**. The user also confirmed that creating it in DEV would
   not trigger external actions.
5. A Dynamics DEV search for existing Canvasser records for the Contact
   returned no rows at that time. This was a point-in-time check, not a
   general duplicate-detection mechanism.
6. Prepared fixed preview and request views. The user created them in
   Snowflake DEV and saw one `PILOT_CANDIDATE` and one POST request.
7. Added a Canvasser route, response-ID selection and XREF capture branch
   to the local dispatcher. The JSON and expressions passed static checks.
   The user operated ADF DEV and reported success; publication status and
   equivalence to the local file are not confirmed here.

### Original pilot evidence

| Layer | Result |
|---|---|
| RE relationship | `189986`: constituent `672036`, related constituent `395086` |
| Proposed canvasser | RE `395086`; Dynamics System User `9b050b25-7103-ed11-82e5-000d3a0cbb18` |
| Proposed customer | RE `672036`; Dynamics Contact `f2df31e4-9be0-f111-84ea-70a8a575b5fc` |
| Preview | `PILOT_CANDIDATE`; `PREVIEW_DISPATCH_ALLOWED = FALSE` |
| Request | One POST with key `CANVASSER:189986` |
| Create and XREF | HTTP 201 and Dynamics/XREF ID `0c57771d-c7e9-f111-84e9-7c1e5202a949` supplied |
| Dynamics readback | API readback returned HTTP 401; the two lookups were not independently verified |

The preview's `PREVIEW_DISPATCH_ALLOWED` is an informational false marker;
the separate request view uses the preview status and its own guards. It is
not itself a dispatch authorisation mechanism.

### Pilot payload

```json
{
  "mhnas_Canvasser@odata.bind": "/systemusers(9b050b25-7103-ed11-82e5-000d3a0cbb18)",
  "mhnas_Customer_contact@odata.bind": "/contacts(f2df31e4-9be0-f111-84ea-70a8a575b5fc)"
}
```

No Type, Start Date or End Date was sent. The payload is a minimal test,
not an approved complete mapping. The lookup navigation names were checked
against the supplied Dynamics metadata snapshot.

The user ran with `PipelineId=D365_CANVASSER_PILOT`,
`SourceInstance=SNOWFLAKE_DEV`, `EntityId=CANVASSER`, and
`TestRowsPerCombo=1`.

## Partial-load result

| Item | Result |
|---|---|
| Canonical / reciprocal RE relationship IDs | `269159` / `269287`; verified mutual and reversed |
| RE Canvasser / customer | `30553` / `390057` |
| Contact | `b26e725a-b8e0-f111-84ea-70a8a575b5fc` |
| Start Date | `2016-03-14` |
| Status | `CREATED` |
| Dynamics ID and XREF | Both `9de5151e-e6f7-f111-a2d0-7c1e5202a949` |
| Worker run ID | `5e006e73-6bb2-47d7-aee7-b206c530dd78` |
| User confirmation | Contact and start date were present; no Canvasser name was displayed |

This create used the earlier worker, which omitted the Canvasser User lookup.
The later email-matching change does not update this existing record. Do not
recreate either the pilot or this partial-load record.

## DEV load assets and operation

| Asset | Local definition |
|---|---|
| Create-once ledger | [Canvasser tracking](./MDM_DB/GOLD/Tables/CANVASSER_FULL_TRACKING_DEV.sql) |
| Eligibility and pair preview | [Canvasser preview](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_CANVASSER_FULL_PREVIEW_DEV.sql) |
| Request payload | [Canvasser requests](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_CANVASSER_FULL_REQUESTS_DEV.sql) |
| Ledger upgrade, reserve, capture and audit | [Tracking procedures](./MDM_DB/GOLD/Procedures/SP_CANVASSER_FULL_TRACKING_DEV.sql) |
| Sequential worker | [Canvasser worker](<./ADF Pipeline/Dynamics/PL_D365_CANVASSER_FULL_DEV.json>) |
| Count-or-ALL controller | [Canvasser controller](<./ADF Pipeline/Dynamics/PL_D365_CANVASSER_FULL_CONTROLLER_DEV.json>) |

The controller defaults to one record and create-off. It accepts a positive
`RecordCount` or `ALL`, with sequential batches of up to 10. Set
`FirstRelationshipId` and `LastRelationshipId`; zero for the latter means
no upper bound. Only use one writer. `ALL` covers currently eligible records,
not held records, and has not been tested.

The preview uses the lower RE ID only for a unique, mutually referenced,
reversed pair and checks both IDs for existing XREF, writeback and ledger
rows. Other or ambiguous pairs are held. One flagged party is an approved
provisional DEV candidate rule, not proof of a business assignment.
Only uniquely resolved Contacts are enabled; Account binding remains held.

The worker checks the live Contact and holds a candidate if that customer
already has any Canvasser. This conservative rule can also hold legitimate
additional assignments. It then seeks an active Dynamics User by the RE
Canvasser's email. One matching User is added to the payload; no match or
multiple matches in a complete response leaves the lookup blank. Failed,
incomplete or inconsistent checks stop the run. The matching change is
untested, and an email match is the agreed DEV rule, not a proven business
identity rule.

The ledger retains both relationship IDs, RE parties, customer, any matched
User ID, status, run, hashes and created Dynamics ID. The procedures upgrade
the existing ledger with a nullable User ID; **never recreate, replace or
clear the ledger**. Reserve occurs before POST and capture writes the
canonical XREF and ledger transactionally. After an uncertain or failed run,
reconcile the whole last batch before retrying; do not blindly repeat POSTs.

## Implementation and limitations

- [Pilot preview](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_CANVASSER_PILOT_PREVIEW_DEV.sql)
- [Pilot request view](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_CANVASSER_PILOT_REQUESTS_DEV.sql)
- [Local dispatcher](<./ADF Pipeline/Dynamics/PL_D365_DISPATCHREQUESTS.json>)
- [Source-to-target workbook](<./NAS DM Source to Target Mappings Current WIP 1.xlsx>)
- [Connection view](./INTEGRATION_DB/DYNAMICS/Views/VW_D365_CONNECTION.sql)

The preview fixes the relationship and person IDs, checks source and
identity uniqueness, flags, privacy state and Contact resolution, and
constructs the minimal payload. It uses a fixed, manually verified System
User ID. The request view restricts the DEV endpoint and uses writeback
state and Dynamics XREF guards.

The pilot views are fixed to one record and are not the full-load route.
Do not remove their fixed filters and use them as a batch loader.

The existing Connection view holds relationships involving a flagged
canvasser. This is not proof that all such relationships belong in
Canvasser or should be excluded from Connection. Agree and reconcile the
two object populations before full loading.

## Workbook mapping and gaps

Mapping V6 is the scope baseline; the new workbook is a second reference.
`Y` means the workbook marks the field for migration/sync, not that Dynamics
requires it at create. The User matching change is prepared but untested.

| V6 row | Dynamics field | V6 | RE source | Snowflake field / derivation | Full-load status |
|---:|---|:---:|---|---|---|
| 2809 | Created By (`createdby`) | N | — | — | Not sent. |
| 2810 | Created On (`createdon`) | N | — | — | Not sent. |
| 2811 | Created By Delegate (`createdonbehalfby`) | N | — | — | Not sent. |
| 2812 | Import Sequence Number (`importsequencenumber`) | N | — | — | Not sent. |
| 2813 | Canvasser User (`mhnas_canvasser`) | N | Canvasser constituent `EMAIL` | `VW_ODS_T_CONSTITUENT.EMAIL` → preview `RE_CANVASSER_EMAIL`; ADF matches one active Dynamics User | Implemented, untested; otherwise omitted. |
| 2814 | Canvasser ID (`mhnas_canvasserid`) | Y | Relationship `ID` identifies the source pair, not the target ID | Preview `RE_RELATIONSHIP_ID`; ledger `D365_GUID` and XREF `SOURCE_RECORD_ID` | Dynamics generates the record ID; captured and tested. |
| 2815 | Customer (`mhnas_customer`) | Y | Relationship `CONSTITUENT_ID` / `RELATION_CONSTITUENT_ID`, selected by Canvasser flags | Preview `RE_CUSTOMER_ID` → golden record and XREF → `PROPOSED_CUSTOMER_D365_ID` | Contact tested; Accounts held. |
| 2816 | Deprecated End Date (`mhnas_enddate`) | Y | V6 suggests relationship `date_end`; extract has `DATE_TO` | Preview `RE_RELATIONSHIP_DATE_TO` | Omitted; target is deprecated and mapping unresolved. |
| 2817 | Name (`mhnas_name`) | N | — | — | Not sent; V6 says auto-string. The partial record did not show a Canvasser name. |
| 2818 | Start Date (`mhnas_startdate`) | Y | Relationship `DATE_FROM` | `VW_ODS_T_RELATIONSHIPS.DATE_FROM` → preview `PROPOSED_START_DATE` | Valid dates sent; missing or invalid omitted. Tested for the partial record. |
| 2819 | Type (`mhnas_type`) | Y | V6 suggests `Canvasser_type`; actual source unconfirmed | No confirmed source or choice mapping | Omitted. |
| 2820 | Modified By (`modifiedby`) | N | — | — | Not sent. |
| 2821 | Modified On (`modifiedon`) | N | — | — | Not sent. |
| 2822 | Modified By Delegate (`modifiedonbehalfby`) | N | — | — | Not sent. |
| 2823 | Organization (`organizationid`) | N | — | — | Not sent. |
| 2824 | Record Created On (`overriddencreatedon`) | N | — | — | Not sent. |
| 2825 | Status (`statecode`) | N | — | — | Not sent; Dynamics default applies. |
| 2826 | Status Reason (`statuscode`) | N | — | — | Not sent; Dynamics default applies. |
| 2827 | Time Zone Rule Version Number (`timezoneruleversionnumber`) | N | — | — | Not sent. |
| 2828 | UTC Conversion Time Zone Code (`utcconversiontimezonecode`) | N | — | — | Not sent. |
| 2829 | Version Number (`versionnumber`) | N | — | — | Not sent. |
| 2830 | Event (`mhnas_event`) | N | Unconfirmed | No confirmed mapping | Not sent. |

The new workbook also lists a separate date-only End Date
`mhnas_cvenddate`, marked “Mapping needed?”. Its relationship to the
deprecated V6 field is unconfirmed; neither receives `DATE_TO`. It also
lists Event and lookup/display helper fields, without establishing their
source mappings. The V6 note at row 2814 mentions finding a User ID but
is attached to the Canvasser record's primary ID, not the separate User
lookup at row 2813.

## Point-in-time profiling

The earlier relationship profile found 1,099 rows with only the related
side flagged as canvasser, 910 with only the constituent side flagged,
384 with the constituent side flagged and the related flag unknown, and
193 with both sides flagged. These are relationship-row counts, not counts
of distinct relationships or confirmed assignments. Re-run the diagnostics
against current DEV data before sizing a full load.

Relationship descriptions included ordinary relationships such as Contact,
Friend, Employer and Supported By, as well as blanks. This reinforces the
need for an approved assignment rule; the flag does not by itself establish
which rows belong in Dynamics Canvasser.

## Business questions for a full load

Record answers, approvers and any exceptions against the authoritative
mapping before implementation.

1. **Purpose and scope:** What does a Canvasser record mean in Dynamics?
   Which RE records represent real canvassing assignments? Are historical,
   ended and inactive assignments included, and is there a date cutoff?
2. **Identifying assignments:** Which RE relationship types and
   relationship/reciprocal descriptions qualify? Are there other source
   fields or authoritative lists? How should blank or ambiguous descriptions
   be handled? Is the pilot pair `189986` a real assignment, and should it
   be retained, corrected or removed in DEV?
3. **Direction:** Which party is the canvasser and which is the customer
   for each relationship direction? What should happen when both parties
   are flagged, a flag is unknown, or neither is flagged?
4. **Connection overlap:** Should qualifying relationships be represented as
   Canvassers, Connections, both, or neither? How should non-canvassing
   relationships involving a canvasser-flagged person be handled?
5. **Dynamics user:** Must every canvasser be a Dynamics System User? How
   should RE canvassers be matched reliably to users, including former staff,
   disabled users, missing users and multiple possible matches? May an
   assignment be loaded without a user, despite the lookup being optional
   in API metadata?
6. **Customer:** Can the customer be a Contact, an Account, or either?
   What is the approved action for a missing, inactive, ambiguous or
   suppressed customer, or a customer not yet migrated?
7. **Type:** What do the Dynamics Canvasser Type choices mean and which
   RE fields determine them? How should blank, unknown or unmapped types
   be handled? Is an approved default permitted?
8. **Dates and status:** Do `DATE_FROM` and `DATE_TO` represent the
   assignment's start and end? What happens when dates are absent,
   inconsistent or in the future? Given the workbook's deprecated End
   Date, where should historical end dates and active/inactive status go?
9. **Identity and duplicates:** Is one RE relationship one Dynamics
   assignment? How should reciprocal rows, repeated assignments for the
   same user and customer, overlapping dates and existing Dynamics records
   be matched, merged, retained or held?
10. **Remaining fields and privacy:** For every workbook field, what is the
    source or derivation, acceptable missing value, default and exception?
    Are there privacy or retention restrictions on either party or on
    historical assignments?
11. **Transition updates:** Which system owns each field while RE remains
    operational? Which RE creations, corrections, endings and deletions
    should update Dynamics, how often, and how should conflicting changes
    and records created directly in Dynamics be handled? Is any reverse
    update to RE or synchronisation with HubSpot required for this object?
12. **Acceptance and retirement:** Who approves the mapping, exceptions,
    counts and representative samples? What retained RE snapshot and
    identity history are required for reconciliation after RE retirement,
    and when may the RE-to-Dynamics flow be stopped?

## Remaining work

- Test the changed email-to-User path when requested, including a unique
  match and no match. The user chose to defer testing.
- Confirm business scope, relationship direction and overlap with Connection;
  revisit Type, End Date and Account binding without blocking the completed
  DEV partial test.
- Prove `ALL` and full-volume operation when requested. Develop and test
  incremental updates separately; this create-only route does not update
  records already in Dynamics.
