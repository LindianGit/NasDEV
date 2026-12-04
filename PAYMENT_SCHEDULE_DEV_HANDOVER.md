# Payment Schedule DEV pilot handover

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

## Remaining work before a wider migration

1. Confirm the current pilot metadata is disabled; if it is still enabled,
   disable it without rerunning the pilot.
2. Review the created record, including the current status label and
   relationships not included in the reported readback.
3. Agree the business mappings for Income Type, Payment Processor,
   Agreement grain, Payment Method and real bank-data source. Do not default
   the processor or reuse the made-up Payment Method.
4. Agree schedule type, status, frequency, next-date, Appeal and active
   schedule handling for the wider population. The chosen values and
   provisional Gift date/source ID mapping are pilot-specific.
5. Build and validate a generalized DEV load with source and target
   reconciliation, duplicate protection, explicit holds and a safe retry
   strategy. Do not extend the fixed one-record pilot as a batch loader.
