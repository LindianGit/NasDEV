# Membership DEV handover

## Next steps

- Continue preparing full-load processes using bounded DEV loads; do not
  repeat established checks or the proven Membership pilot unnecessarily.
- The first sequential Membership batch of 10 has been reconciled. Further
  eligible records can be loaded in batches of up to 10 when requested; this
  is not an uncapped full-population load.
- Recurring or ad hoc loads are a separate future workstream. They will need
  object-specific create/update rules and a suitable orchestrator; the
  business should confirm the requirements and schedule.

## Tracked DEV batch: 13 December 2026

The user confirmed that the request view and tracking procedures compiled in
DEV and that both the dispatcher and `PL_D365_MembershipFull_DEV` validated
in ADF DEV. The request view returned 51 ready requests before the batch.

The user ran a sequential batch of 10 through the updated dispatcher. The
supplied reconciliation for dispatcher run
`883ea106-2f9c-4e01-b2b3-4a9b200b8fc7` showed 10 `CREATED` rows, each with
matching Dynamics and XREF GUIDs, HTTP 201 and no error code:

| RE Membership ID | Dynamics and XREF ID |
|---:|---|
| 3089 | `01a06304-0a19-55a0-a09f-3b79c3ffb7a8` |
| 3757 | `c2f18d34-ca13-5c5a-b802-bd8079e238d4` |
| 13888 | `39d1e7d6-d76c-59f5-85f1-02f4166c3520` |
| 18732 | `97ab8b87-9365-5872-88d1-f606b6f9ed10` |
| 19273 | `f58ace56-1c77-5929-96bb-a06cd8a9604b` |
| 20475 | `1f21439b-3312-50fe-81dc-a4327345d8cc` |
| 24126 | `12f226b6-d7de-5139-852a-04fe3c1b2424` |
| 39711 | `f566ff17-67ba-5cd8-aab9-950c5d4eb42c` |
| 48987 | `4d752425-bb53-53a5-8f95-f7863663a5a5` |
| 58213 | `d7a2d485-128a-593d-bee7-f4e35375a2fb` |

This confirms 10 tracked creates, not an independent Dynamics field
readback or full-population completion. Approximately 41 of the previous 51
requests may remain, assuming no other changes; this has not been rechecked.
The earlier run `179ac3ae-c2e1-4e42-8912-de6368d28740` used a dispatcher
without the Membership update and did not establish a Membership load.
Do not rerun these 10 creates or clear the ledger.

## Proven pilot

RE Membership `80287` was previously created in Dynamics DEV as
`2b20d3f5-17c0-5cb8-bff1-d8651a272602`. The user supplied XREF and HTTP 201
evidence on 12 December 2026. The pilot used user-defined member ID `70577`
as the Dynamics name and included the Volunteer subcategory. Do not rerun it.

## Partial-load preparation

The user chose the internal RE Membership ID as the name for future records,
which differs from the pilot, and a sequential DEV cap of 10. The shared
Membership view and its central scope gate remain unchanged.

The user compiled the preview and reported 51 `CREATE_CANDIDATE` records and
one `SKIP_KNOWN_IDENTITY`; other records remain on hold. Each candidate must
still pass the live checks when dispatched.

Local preparation consists of the
[one-time ledger](MDM_DB/GOLD/Tables/MEMBERSHIP_FULL_TRACKING_DEV.sql),
[preview](INTEGRATION_DB/DYNAMICS/Views/VW_D365_MEMBERSHIP_FULL_PREVIEW_DEV.sql),
[request view](INTEGRATION_DB/DYNAMICS/Views/VW_D365_MEMBERSHIP_FULL_REQUESTS_DEV.sql),
[tracking procedures](MDM_DB/GOLD/Procedures/SP_MEMBERSHIP_FULL_TRACKING_DEV.sql),
and a separate Membership child pipeline called by the dispatcher.
The user compiled the preview, its ledger dependency, the request view and
procedures in DEV, validated the pipelines, and ran the batch documented
above. The preview does not dispatch. Never replace or clear the ledger.

The local dispatcher delegates only `D365_MEMBERSHIP_FULL_DEV` to
`PL_D365_MembershipFull_DEV`. The child is limited to one concurrent run and
returns its attempted row count to the dispatcher. It receives the dispatcher
run ID explicitly for tracking and audit. The existing dispatcher routes
remain in place. Local recursive counts are 113 dispatcher activities and 17
child activities; the user reported both pipelines validated in ADF DEV.

The user's pasted ADF dispatcher differs from the committed local baseline in
ADF-generated `userProperties`, `retryIntervalInSeconds`, and four SetVariable
policies. Preserve the ADF settings when applying the Membership changes;
do not assume the complete local JSON is identical to the existing ADF JSON.

The dedicated preview uses the existing view's resolved Customer, active
Category, dates and status, and removes unconfirmed Gifter, Additional
Member, Sub Category, original creation date and Months Until Expiry fields.
The general Membership scope and safety flags are bypassed **only for this
dedicated DEV design**, not removed from the shared view or central gate.
The batch must pass live checks before each create.

| RE source | Snowflake mapping | Dynamics field | Workbook guidance |
|---|---|---|---|
| Membership `ID` | Internal ID as text | `msnfp_name` | Membership ID; required for migration. User chose internal ID for this DEV load. |
| Membership `ID` | Stable UUID using the existing pilot namespace | `msnfp_membershipid` | Record GUID; required for migration. |
| `CONSTITUENTID` | Resolve one eligible Contact or Account | `msnfp_customer` | Constituent ID; required for migration. |
| `MEMBERSHIPCATEGORYDESCRIPTION` | Match one active Dynamics category in the extract; recheck it live | `msnfp_MembershipCategoryId` | Membership Category lookup; required for migration. |
| `DATESTART`, `DATEFINISH` | Convert to dates | `msnfp_startdate`, `msnfp_enddate` | Date joined and expiry date; required for migration. |
| `STANDING` | Match one Dynamics status option | `statuscode` | Membership standing; required for migration. |

Other workbook-required fields remain omitted pending suitable mappings. The
pilot's specific Volunteer subcategory is not a general mapping.

For duplicate protection the user chose to check the planned GUID and both
the internal and user-defined names, and hold matches. This cannot identify
an existing record renamed or created under another ID. XREFs, audit history
and tracking are also checked; a live check is needed because extracts lag.
Start records the payload and user-defined-ID hashes before the no-retry POST;
capture requires the planned returned ID and writes XREF and ledger together.
Use one writer. After any failure, reconcile the entire batch before another
run; later sequential ForEach iterations can still execute. Do not blindly
retry an uncertain create or clear tracking.

The verified batch demonstrates bounded DEV creates and capture, not
incremental updates or a full-scale performance test.
