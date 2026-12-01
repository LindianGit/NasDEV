# Direct Debit DEV handover

## Status at 30 November 2026

**A one-record DEV technical test succeeded after linking a made-up Payment
Method to the Direct Debit. This is not a complete Raiser’s Edge (RE) Direct
Debit migration.** The Direct Debit reference and Payment Method were
made up; no real reference or bank details were sent.

The user reported that all activities in the successful ADF debug run
succeeded. Dynamics readback confirmed the Direct Debit, its Draft status,
Contact and Payment Method. Snowflake returned one matching captured ID,
zero further dispatchable link-test requests and two earlier non-retryable
failure states.

Do not rerun these one-off tests, clear the earlier failed states, or
manually capture an ID to force progress. A new real-data pilot needs its
own agreed mapping, safety checks and duplicate/reconciliation plan.

## What happened

1. The original DEV Direct Debit POST used RE recurring gift ID `224546`,
   an existing Dynamics Contact, Draft status and the made-up reference
   `TEST-DD-224546`. It did not include a Payment Method.
2. Dynamics rejected it with `0x80040265`: **“Cannot find record to be
   updated.”** The original failed state was non-retryable.
3. A separate recovery test used the same reference, Contact and Draft
   status, with a fixed Direct Debit ID. It failed with the same error.
   The recovery failure was logged and its state was also non-retryable.
4. An active real-time Dynamics workflow,
   `nonprofit: Payment Method - Set Customer`, runs after Direct Debit
   creation. It checks the related Payment Method's customer and, if that
   customer is empty, attempts to update the related Payment Method from
   the payer. The failed requests did not supply that relationship.
5. A separate made-up Payment Method was created in DEV for the same
   Contact. A new Draft Direct Debit test linked to it succeeded.

**Likely cause, not proven:** the missing Payment Method relationship is
a strong lead. No trace identified the exact failing step, and the
successful test also used a different fixed Direct Debit ID. The error
did not establish that the Contact was missing, that the made-up reference
was invalid, or that an existing Direct Debit needed to be matched.

Plugin tracing was temporarily set to Exception; no relevant trace was
found. The user confirmed that tracing was restored to its prior **Off**
setting.

## Runs and identities

| Item | Value |
|---|---|
| RE recurring gift source ID | `224546` |
| Dynamics DEV Contact | `eaf1ddc5-a8e1-f111-84ea-70a8a575b5fc` |
| Original failed ADF run | `63d3c14d-1ce6-40ef-8f77-aebcec0eecfe` |
| Recovery failed ADF run | `1d1b2c49-9b06-45bb-a041-67df53a82146` |
| Recovery planned Direct Debit ID | `6b82b5eb-1415-4023-9f2b-2d54fc547c7c` |
| Made-up Payment Method ADF debug run | `33b2ca7f-3b2c-41f8-ae2d-56d39c61fb3f` |
| Made-up Payment Method ID | `6a0b5868-835a-4b84-ac27-baa64b7a809a` |
| Linked Direct Debit ADF debug run | `a7132c19-4559-4dc5-9b43-00be91319f79` |
| Linked Direct Debit ID | `f7751797-a8ac-4d3e-9d7e-909d02181711` |
| Made-up Direct Debit reference | `TEST-DD-224546` |
| Direct Debit test state | `statuscode = 1`, Draft |
| Payment Method test type | `msnfp_type = 844060001`, Bank Account |

The successful Direct Debit and Payment Method IDs are recorded in
**isolated test tracking**, not a production migration XREF. The test
Payment Method must not be treated as the supporter’s real bank account.
The user confirmed safety for the specific made-up DEV payloads; that
confirmation does not cover future payloads or environments.

## RE, Snowflake and Dynamics evidence

### RE extract in Snowflake

The user ran this read-only query:

```sql
SELECT g.ID, g.GIFTTYPEDESCRIPTION, g.PAYMENTMETHODDESCRIPTION, r.STATUS
FROM RAW.RAISERS_EDGE.VW_ODS_T_GIFTS g
JOIN RAW.RAISERS_EDGE.VW_ODS_T_REGULARGIVING r ON r.ID = g.ID
WHERE g.ID = 224546;
```

It returned `224546 / Recurring Gift / Direct Debit / Active`. This is
evidence from the RE extract in Snowflake, not an independently verified
read of the live RE application. The preview also rechecks source
uniqueness, privacy and the selected Dynamics Contact. Because it is a
live view, a later result can differ if source data changes.

### Snowflake and ADF

- The Payment Method tracking row contained the expected ID; no further
  Payment Method request was dispatchable.
- The Direct Debit link-test check returned `CAPTURED_MATCHES = 1`,
  `DISPATCHABLE_ROWS = 0` and `EARLIER_FAILED_STATES = 2`.
- The user reported all activities in both successful debug runs succeeded.
  The individual activity output and an independent audit-table extract
  were not provided.
- Pipeline-level success alone is not proof of dispatch: a lookup can
  return zero rows. The Dynamics and tracking checks above provide the
  additional evidence for these tests.

To recheck isolated tracking without changing it:

```sql
SELECT TEST_KEY, D365_GUID, CAPTURED_AT
FROM AUDIT_DB.MONITORING.PAYMENTMETHOD_PILOT_TRACKING_DEV
WHERE TEST_KEY = 'PAYMENTMETHOD_TEST:224546';

SELECT TEST_KEY, D365_GUID, CAPTURED_AT
FROM AUDIT_DB.MONITORING.DIRECTDEBIT_LINKTEST_TRACKING_DEV
WHERE TEST_KEY = 'DIRECTDEBIT_LINKTEST:224546';
```

### Dynamics DEV

The user’s readback showed the Payment Method was active, had Bank Account
type and belonged to the expected Contact. The Direct Debit readback showed
the expected ID, made-up reference, Draft status, payer and Payment Method.

Read-only URLs for later reconciliation:

```text
https://nasdatamig.crm11.dynamics.com/api/data/v9.2/msnfp_paymentmethods(6a0b5868-835a-4b84-ac27-baa64b7a809a)?$select=msnfp_paymentmethodid,msnfp_type,statecode,_msnfp_customerid_value
```

```text
https://nasdatamig.crm11.dynamics.com/api/data/v9.2/mha_directdebits(f7751797-a8ac-4d3e-9d7e-909d02181711)?$select=mha_directdebitid,mha_reference,statuscode,_mha_payerid_value,_mha_paymentmethodid_value
```

These are point-in-time checks. Do not copy bank details or personal data
into shared diagnostics.

## DEV implementation

The following are existing test assets, not instructions to rerun them:

| Asset | Purpose |
|---|---|
| [Payment Method tracking](<./AUDIT_DB/Config/PAYMENTMETHOD_PILOT_TRACKING_DEV.sql>) | Isolated test capture and ETL grants |
| [Payment Method preview](<./INTEGRATION_DB/DYNAMICS/Views/VW_D365_PAYMENTMETHOD_PILOT_PREVIEW_DEV.sql>) and [requests](<./INTEGRATION_DB/DYNAMICS/Views/VW_D365_PAYMENTMETHOD_PILOT_REQUESTS_DEV.sql>) | One made-up Payment Method request, with no bank fields |
| [Direct Debit link-test tracking](<./AUDIT_DB/Config/DIRECTDEBIT_LINKTEST_TRACKING_DEV.sql>) | Isolated capture of the exact planned Direct Debit ID |
| [Direct Debit link-test preview](<./INTEGRATION_DB/DYNAMICS/Views/VW_D365_DIRECTDEBIT_LINKTEST_PREVIEW_DEV.sql>) and [requests](<./INTEGRATION_DB/DYNAMICS/Views/VW_D365_DIRECTDEBIT_LINKTEST_REQUESTS_DEV.sql>) | One Draft test linked to the made-up Payment Method |
| [Direct Debit recovery preview](<./INTEGRATION_DB/DYNAMICS/Views/VW_D365_DIRECTDEBIT_RECOVERY_PREVIEW_DEV.sql>) | Reused source, privacy and Contact checks |
| [Shared dispatcher](<./ADF Pipeline/Dynamics/PL_D365_DISPATCHREQUESTS.json>) | DEV request routing, POST, isolated capture and logging |
| [Problem diagram](<./DIRECT_DEBIT_DEV_PROBLEM_DIAGRAM.txt>) | Plain-English troubleshooting history |

The successful debug requests used `SNOWFLAKE_DEV` and
`TestRowsPerCombo = 1`. The Payment Method route used
`D365_PAYMENTMETHOD_PILOT / PAYMENTMETHOD_TEST`; the linked Direct Debit
route used `D365_DIRECTDEBIT_LINKTEST / DIRECTDEBIT_LINKTEST`. These
parameters describe completed tests, not authorisation to repeat them.

The user validated the changed dispatcher in ADF DEV and ran Debug tests.
Publication of the latest draft was not independently confirmed. Local
comparison showed the earlier dispatcher routes were preserved, but they
were not all rerun. Compare and back up the current DEV definition before
any future shared-dispatcher replacement.

The request views restrict their payloads, require the earlier failure
states and check tracking/XREF duplicates. The Direct Debit link test also
requires the matching Payment Method capture. The views cannot check the
live Dynamics records or financial side effects; those checks are manual
and point-in-time. Guards are not atomic: do not run overlapping writers.

## Financial-data and next-step decisions

- On 1 December 2026 the user confirmed a full DEV load was safe and
  permitted, selected real bank details under approved controls, identified
  Mapping V6 in the workbook as approved, and confirmed approval of the
  Payment Method name exposure in DEV. These confirmations do not establish
  physical source joins, complete status mapping or approval for other
  environments.
- Confirm the approved RE-to-Dynamics mappings, real mandate/reference
  semantics, status and source identity for both Direct Debit and Payment
  Method. The Draft test status does not establish the real mandate status.
- Identify the authorised source and handling for any real bank details.
  The user has stated they have permission to access sensitive data; this
  does not establish the approved mapping, storage, access or retention
  design. Do not send real bank details merely to repeat this test.
- The Payment Method `nonprofit: Payment Method - Set Name` workflow
  constructs the name using bank name and account number when both exist.
  Review that exposure with the data owner before any real-data load.
- A Bank Account business rule marks bank name, account number, routing
  number and account-holder name required on the form. That alone does not
  prove enforcement through the Web API.
- Agree financial safety for the **exact** next payload, including
  collections, bank instructions, external synchronisation and other
  side effects. Then recheck the Contact, target IDs and possible duplicates.
- Design the real dependency creation, durable source-to-target XREF,
  failure recovery and reconciliation before a source-backed pilot. Do not
  use the isolated test captures as production XREFs.
