# Payment Schedule DEV handover

## Bounded initial-load test: 13 December 2026

The user selected all Regular Giving statuses for the preview and approved
the existing Regular Giving and Gift source views for DEV, including their
references to `RAW_PROD`. The preview holds records outside the approved
mapping scope or with unresolved source, privacy, dependency or duplicate
checks. This is a bounded partial initial-load route, not a completed full
population load or an incremental sync.

Before the test, the request view returned 73 candidates: 20 Active,
42 Cancelled and 11 Terminated. All were annual Direct Debits, with 48 in
Campaign `43` and 25 in Campaign `142`. These are point-in-time counts.
The user approved Membership schedule type, annual interval and Direct Debit
Payment Type for these candidates, plus Gift Import ID as Source ID and Gift
Date as Book Date. The user approved DEV status mappings Active to Active,
Cancelled and Terminated to Cancelled, and Completed to Inactive; Held remains
unmapped. Other schedule types and frequencies are not approved by these
decisions.

| Item | Result |
|---|---|
| RE Regular Giving / Gift ID | `222788` |
| Gift Import ID | `07045-057-0222788` |
| Dynamics Payment Schedule ID | `f14cc52f-38f7-f111-a2d0-7c1e5202a949` |
| Standalone pipeline run ID | `89c4f604-b95d-44e7-a853-4966568d5d32` |
| Tracking and XREF | `CREATED`; both contain the same Dynamics ID |
| User's Dynamics check | Contact, recurring amount 30 and Cancelled status match |

The result proves one Cancelled record through the new path. Active and
other statuses have not been proven through it. No separate audit or HTTP
status result was supplied for this run. Do not recreate this record or the
earlier pilot `224546`.

The user instructed us to assume permission for DEV testing; external
automation isolation was not independently verified. The preview retains
the live duplicate-check hold, and the standalone ADF create parameter
defaults to false. The pipeline supports 1 to 10 sequential records and
uses its own run ID. Use one writer. Its live duplicate check matches Gift
Import ID in `mha_sourceid` and cannot detect schedules without that value.
After a failure or uncertain outcome, reconcile the entire batch before
retrying; later sequential iterations can still execute. Never replace or
clear the create-once tracking table.

The standalone pipeline is not a child of the shared dispatcher. The local
dispatcher contains 119 recursively counted activities, so adding a
conventional child route requires consolidating routing first and preserving
existing object processing. The pipeline was validated by the user in ADF
DEV; publication was not confirmed.

### Mapping table

`R` is `RAW.RAISERS_EDGE.VW_ODS_T_REGULARGIVING`; `G` is
`RAW.RAISERS_EDGE.VW_ODS_T_GIFTS`. The table covers all Payment Schedule
fields marked `Y` for migration in workbook sheet Mapping V6. That flag
does not necessarily mean a field is required by the Dynamics API.
Workbook source suggestions for outstanding fields are not confirmed
Snowflake mappings. "Sent" describes the request payload, not a separate
Dynamics readback for every field.

| RE / workbook source | Snowflake / rule | Dynamics field | DEV status |
|---|---|---|---|
| Payment Method lookup | Not mapped | Direct Debit `mha_directdebitid` | Outstanding |
| Gift schedule day of month | Workbook candidate; source and choice rule unconfirmed | Payment Day `mha_paymentday` | Outstanding |
| Regular Giving Payment Method | `R.PAYMENTMETHODDESCRIPTION` = Direct Debit | Payment Type `mha_paymenttypeid` | Sent for approved candidates |
| Source system | Fixed `Raisers Edge` | Source `mha_source` | Sent |
| Gift Import ID | `G.IMPORTID` | Source ID `mha_sourceid` | Sent |
| Gift schedule starting date | Workbook candidate; source and interpretation unconfirmed | Date of 1st Payment `mhnas_dateof1stpayment` | Outstanding |
| Gift Auddis attribute | Workbook candidate; mapping unconfirmed | Direct Debit Failure Code `mhnas_directdebitfailurecode` | Outstanding |
| Regular Giving Appeal ID | No approved target lookup | Appeal `msnfp_appealid` | Outstanding |
| Gift Date | `G.GIFTDATE` | Book Date `msnfp_bookdate` | Sent for approved candidates; workbook suggests Regular Giving Date |
| Gift cancellation attribute | Workbook candidate; rule unconfirmed | Cancellation Reason `msnfp_cancelationcode` | Outstanding |
| Gift Status Date | Workbook candidate for cancelled Direct Debits | Cancelled On `msnfp_cancelledon` | Outstanding |
| Regular Giving Constituent ID | `R.CONSTITUENT_ID` through golden-record and Dynamics XREF | Donor `msnfp_customerid` | Sent for unique eligible Contacts |
| Gift DDI Source | Workbook candidate; mapping unconfirmed | Source `msnfp_dataentrysource` | Outstanding |
| Regular Giving Fund ID | `R.FUNDID` through Designation XREF | Primary Restriction `msnfp_designationid` | Sent |
| Regular Giving Date | Workbook candidate; rule unconfirmed | First Payment Date `msnfp_firstpaymentdate` | Outstanding |
| Regular Giving Frequency | Choice mapping unconfirmed | Frequency `msnfp_frequency` | Outstanding |
| Regular Giving Frequency | `R.FREQUENCY` = Annually, interval 12 | Every (Months) `msnfp_frequencyinterval` | Sent for approved candidates |
| Membership gifts | Source and target lookup unconfirmed | Primary Membership `msnfp_membershipinstanceid` | Outstanding |
| Regular Giving Next Transaction Date | `R.NEXTTRANSACTIONDATE` is previewed, not sent | Next Payment Date (Deprecated) `msnfp_nextpaymentdate` | Outstanding |
| Regular Giving Campaign ID | `R.CAMPAIGNID` through Campaign XREF | Originating Campaign `msnfp_originatingcampaignid` | Sent |
| Gift Splits Package Code | No approved target lookup | Package `msnfp_packageid` | Outstanding |
| Gift amount | `R.AMOUNT`; workbook suggests Gift amount | Recurring Amount `msnfp_recurringamount` | Sent; amount verified for test record |
| Gift recurring type | Approved Membership value `844060008` for the scoped annual Direct Debits | Schedule Type `msnfp_scheduletypecode` | Sent for approved candidates; differs from workbook's suggested Recurring Income |
| Regular Giving Amount | Not mapped | Total Amount `msnfp_totalamount` | Outstanding |
| In Memory lookup | No approved source or target lookup | Tribute or In Memory Of `msnfp_tributeid` | Outstanding |
| Gift date added | Workbook candidate; source and rule unconfirmed | Record Created On `overriddencreatedon` | Outstanding |
| Regular Giving Status | `R.STATUS` via DEV status reference and metadata | Status Reason `statuscode` | Sent; Cancelled verified for test record |
| Agreement | No approved source or target lookup | Agreement `mhnas_agreementid` | Outstanding |
| Adjustment | No approved source or target lookup | Adjustment `mhnas_amendmentid` | Outstanding |
| Third Party URN | No approved source | Third Party URN `mhnas_thirdpartyurn` | Outstanding |

The route also sends `statecode` and captures the Dynamics-generated
`msnfp_paymentscheduleid`; the workbook marks both `N` for migration.

Local initial-load definitions:

- [Preview view](INTEGRATION_DB/DYNAMICS/Views/VW_D365_PAYMENTSCHEDULE_FULL_PREVIEW_DEV.sql)
- [Request view](INTEGRATION_DB/DYNAMICS/Views/VW_D365_PAYMENTSCHEDULE_FULL_REQUESTS_DEV.sql)
- [Tracking table](MDM_DB/GOLD/Tables/PAYMENTSCHEDULE_FULL_TRACKING_DEV.sql)
- [Tracking procedures](MDM_DB/GOLD/Procedures/SP_PAYMENTSCHEDULE_FULL_TRACKING_DEV.sql)
- [Standalone ADF pipeline](<ADF Pipeline/Dynamics/PL_D365_PAYMENTSCHEDULE_FULL_DEV.json>)
- [Source-to-target workbook](<NAS DM Source to Target Mappings Current WIP 1.xlsx>)

## Historical pilot: 4 December 2026

Status: 4 December 2026  
Environment: Dynamics DEV only

## Summary

One Raiser’s Edge (RE) Regular Giving record, `224546`, was migrated as a
**partial Payment Schedule technical pilot**. Dynamics DEV returned the
created record, Snowflake XREF recorded the same Dynamics ID, and writeback
state recorded attempt 1 with HTTP 201.

This proves one partial create, not a complete Payment Schedule migration.
Do not rerun this pilot. The pilot metadata was enabled for the test; a
subsequent disable statement was provided, but its execution was not
confirmed. Check its current state using the query below.

## Pilot record and outcome

| Item | Result |
|---|---|
| RE Regular Giving and Gift ID | `224546` |
| RE constituent ID | `45786` on both source records |
| Gift Import ID used as source ID | `07045-057-0224546` |
| Source status and frequency | Active, Annually |
| Source next transaction date at preview | 2 December 2027; not sent in the payload |
| Dynamics Payment Schedule ID | `b5fd268d-e8ef-f111-84e9-70a8a575b39d` |
| Snowflake XREF key | `PAYMENTSCHEDULE:224546` |
| Writeback state | Attempt 1, HTTP 201, no error code |
| Dynamics readback | Amount `26`, interval `12`, schedule type `844060008`, expected Contact |
| Dynamics state and status | `statecode = 0`, `statuscode = 862940001`; workbook labels that status Draft, but live metadata label was not checked |
| Request payload MD5 | `df08d48d8b2f310b9695f1a7889990a3` |

The RE values above came from the RE extract in Snowflake, not an
independent read of the live RE application. Readbacks are point-in-time
evidence; they do not prove all related fields were populated.

## What was sent

The user selected Membership schedule type `844060008` and a 12-month
interval for this pilot only. The Gift Import ID and Gift date were used
provisionally for source ID and book date. The Direct Debit Payment Type
was a candidate based on the source description; its full-load business
mapping remains to be confirmed.

```json
{
  "mha_source": "Raisers Edge",
  "mha_sourceid": "07045-057-0224546",
  "msnfp_bookdate": "2003-09-11",
  "msnfp_recurringamount": 26,
  "msnfp_frequencyinterval": 12,
  "msnfp_scheduletypecode": 844060008,
  "msnfp_CustomerId_contact@odata.bind": "/contacts(eaf1ddc5-a8e1-f111-84ea-70a8a575b5fc)",
  "msnfp_OriginatingCampaignId@odata.bind": "/campaigns(419c8fde-3fef-f111-84e9-70a8a575b916)",
  "msnfp_DesignationId@odata.bind": "/msnfp_designations(836b5659-deef-f111-84e9-70a8a575b39d)",
  "mha_paymenttypeid@odata.bind": "/mha_paymenttypes(79ea99da-e9c9-f011-8543-6045bd12ecec)"
}
```

The response verified the Contact, amount, interval, schedule type and
source ID. The Campaign, Designation, Payment Type and book date were in
the request, but were not included in the reported post-create readback.
State and status were not sent; the readback showed the resulting values.
The workbook labels status `862940001` as Draft; confirm the current DEV
metadata label before treating that workbook value as authoritative.

The payload omitted Income Type, Recurring Gift Agreement, Payment Method,
Payment Processor, next transaction date, source status, frequency picklist
and Appeal. Some omitted lookups are marked `ApplicationRequired` in
Dynamics metadata; this successful API create does not establish that they
are optional for business use or other automation.

The Payment Method created during the separate Direct Debit technical test
was **made up** and was not linked to this schedule. It must not be assumed
to represent the supporter’s real bank account.
See [Direct Debit DEV handover](DIRECT_DEBIT_DEV_HANDOVER.md).

## Dependency preparation

- Campaign `142`, `MEMSP` / Membership Income, was created and verified in
  DEV with ID `419c8fde-3fef-f111-84e9-70a8a575b916`; XREF key
  `CAMPAIGN:142` matched.
- Designation for Fund `528`, `MEM00` / Unrestricted Membership, was created
  and verified in DEV with ID `836b5659-deef-f111-84e9-70a8a575b39d`; XREF
  key `DESIGNATION:528` matched.
- The first Designation attempt failed because the older ADF dispatcher used
  an invalid `accountid` response selection. A narrowly guarded, separately
  approved recovery succeeded on attempt 2 with HTTP 201. The earlier failure
  remains in the audit history; do not clear it or repeat either dependency
  pilot.

## Run history and safeguards

1. The source preview showed one matching Regular Giving and Gift row with
   matching constituent IDs. The request view also checks the fixed source
   values, identity and privacy, Campaign and Designation XREFs, metadata,
   writeback state and existing Payment Schedule XREF.
2. The user deployed the pilot SQL in DEV and validated the ADF DEV draft.
   The metadata row was initially disabled. It was later enabled for the
   reviewed request preview.
3. The first debug run returned success but its lookup returned zero rows:
   `EntityId` contained a leading tab before `PAYMENTSCHEDULE`. No request
   was sent by that run. ADF pipeline success alone is not proof of dispatch.
4. After a fresh live duplicate check and one-row payload/hash check, the
   user approved one corrected non-overlapping debug run. The resulting
   Dynamics record, XREF and HTTP 201 state were verified.

The view’s safeguards are not an atomic create lock, and XREF is not a live
Dynamics duplicate check. Do not run overlapping pilots or blindly retry
an uncertain POST; reconcile Dynamics, XREF, state and logs first.

## Read-only evidence

```sql
SELECT GOLDEN_RECORD_ID, ATTEMPT_NO, LAST_HTTP_STATUS,
       LAST_ERROR_CODE, LAST_PAYLOAD_MD5
FROM AUDIT_DB.MONITORING.D365_WRITEBACK_STATE
WHERE ENTITY_ID = 'PAYMENTSCHEDULE'
  AND GOLDEN_RECORD_ID = 'PAYMENTSCHEDULE:224546';

SELECT GOLDEN_RECORD_ID, SOURCE_SYSTEM, SOURCE_RECORD_ID
FROM MDM_DB.GOLD.XREF
WHERE SOURCE_SYSTEM = 'DYNAMICS'
  AND GOLDEN_RECORD_ID = 'PAYMENTSCHEDULE:224546';

SELECT PIPELINE_ID, SOURCE_INSTANCE, ENTITY_ID, ENABLED
FROM AUDIT_DB.CONFIG.PIPELINE_METADATA
WHERE PIPELINE_ID = 'D365_PAYMENTSCHEDULE_PILOT'
  AND SOURCE_INSTANCE = 'SNOWFLAKE_DEV'
  AND ENTITY_ID = 'PAYMENTSCHEDULE';
```

The first two queries should be compared to the recorded HTTP 201 and
Dynamics ID above. The third checks current pilot metadata; do not assume
it is disabled until verified.

Read-only Dynamics DEV URL:

```text
https://nasdatamig.crm11.dynamics.com/api/data/v9.2/msnfp_paymentschedules(b5fd268d-e8ef-f111-84e9-70a8a575b39d)?$select=msnfp_paymentscheduleid,mha_sourceid,msnfp_recurringamount,msnfp_frequencyinterval,msnfp_scheduletypecode,statecode,statuscode,_msnfp_customerid_value
```

## Implementation assets

| Asset | Purpose |
|---|---|
| [Payment Schedule pilot request view](INTEGRATION_DB/DYNAMICS/Views/VW_D365_PAYMENT_SCHEDULE_PILOT_REQUESTS_DEV.sql) | Fixed, guarded request for RE `224546`; not a general loader |
| [Payment Schedule pilot metadata](AUDIT_DB/Config/PAYMENT_SCHEDULE_PILOT_METADATA_DEV.sql) | Isolated DEV metadata, initially disabled |
| [Payment Schedule pilot capture procedure](MDM_DB/GOLD/Procedures/SP_CAPTURE_PAYMENTSCHEDULE_PILOT_DEV.sql) | Captures the returned Dynamics ID against the pilot XREF key |
| [Dependency request view](INTEGRATION_DB/DYNAMICS/Views/VW_D365_PAYMENT_SCHEDULE_DEPENDENCIES_PILOT_REQUESTS_DEV.sql) | Fixed Campaign and Designation dependency requests and narrow recovery guard |
| [Dependency metadata](AUDIT_DB/Config/PAYMENT_SCHEDULE_DEPENDENCIES_PILOT_METADATA_DEV.sql) | Isolated DEV metadata for the dependencies |
| [Central request view](INTEGRATION_DB/DYNAMICS/Views/VW_D365_REQUESTS.sql) | Includes the dependency pilot and caps requests by pipeline and entity |
| [ADF dispatcher](<ADF Pipeline/Dynamics/PL_D365_DISPATCHREQUESTS.json>) | Routes the pilot, selects the returned Schedule ID and invokes capture |

The user validated the changed dispatcher draft in ADF DEV; publication was
not independently confirmed. Further edits to the shared dispatcher or
additional pilot dispatches require explicit approval.

Corrected ADF debug parameters:

```text
PipelineId       = D365_PAYMENTSCHEDULE_PILOT
SourceInstance   = SNOWFLAKE_DEV
EntityId         = PAYMENTSCHEDULE
TestRowsPerCombo = 1
```

## Remaining work

1. Continue bounded DEV tests as needed; reconcile each batch, and prove
   Active status separately before considering it verified.
2. Resolve additional mappings and scope only when required. Missing
   mappings remain omitted rather than blocking eligible bounded loads.
3. Address held records and dependencies, reconcile existing schedules
   without a Source ID, and agree full-scale execution when requested.
4. The earlier pilot metadata's current enabled state was not confirmed;
   do not rerun it. Its historical relationships and Draft status label
   were not all independently read back.
