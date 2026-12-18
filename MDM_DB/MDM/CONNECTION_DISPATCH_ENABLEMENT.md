# CONNECTION picked up by DispatchRequests

> Historical shared-dispatcher notes: do not run the enablement script below
> while the Connection FULL ledger is in use. See the current FULL section.

## Objective
Make `CONNECTION` rows flow into `PL_D365_DispatchRequests` the same way `CONTACT` and `ACCOUNT` already do.

## Plain-English flow
1. `PL_D365_Writeback` reads enabled entities from `AUDIT_DB.CONFIG.PIPELINE_METADATA`.
2. For each entity, it calls `PL_D365_DispatchRequests`.
3. The child pipeline only sends rows returned by `INTEGRATION_DB.DYNAMICS.VW_D365_REQUESTS`.
4. Therefore, for `CONNECTION` to be sent, two things must exist:
   - `CONNECTION` row in metadata (`PIPELINE_METADATA`)
   - `CONNECTION` rows emitted by `VW_D365_REQUESTS`

## What was changed

### 1) Request view now emits CONNECTION requests
Updated [INTEGRATION_DB/DYNAMICS/Views/VW_D365_REQUESTS.sql](INTEGRATION_DB/DYNAMICS/Views/VW_D365_REQUESTS.sql):
- Added `CONNECTION_CTE`
- Added `UNION ALL SELECT * FROM CONNECTION_CTE`
- Uses endpoint `/connections`
- Emits only actionable rows (`LOAD_ACTION='CREATE'` and no hold reason)
- Uses stable key `CONNECTION:<RE_RELATIONSHIP_ID>` for writeback-state tracking

### 2) Dispatch pipeline now reads CONNECTION ID on POST response
Updated [ADF Pipeline/Dynamics/PL_D365_DISPATCHREQUESTS.txt](ADF%20Pipeline/Dynamics/PL_D365_DISPATCHREQUESTS.txt):
- POST `?$select=` expression now handles:
  - `CONTACT -> contactid`
  - `ACCOUNT -> accountid`
  - `CONNECTION -> connectionid`
- XREF capture expression reads `connectionid` when entity is `CONNECTION`

### 3) Metadata upsert script provided
Created [INTEGRATION_DB/DYNAMICS/Views/Mycode/ENABLE_CONNECTION_DISPATCH.sql](INTEGRATION_DB/DYNAMICS/Views/Mycode/ENABLE_CONNECTION_DISPATCH.sql):
- Upserts metadata row for:
  - `PIPELINE_ID = D365_WRITEBACK`
  - `SOURCE_INSTANCE = SNOWFLAKE_DEV`
  - `ENTITY_ID = CONNECTION`
  - `ENABLED = TRUE`
- Includes verification queries and optional rollback

## Runbook (minimal)
1. Deploy view changes.
2. Run [INTEGRATION_DB/DYNAMICS/Views/Mycode/ENABLE_CONNECTION_DISPATCH.sql](INTEGRATION_DB/DYNAMICS/Views/Mycode/ENABLE_CONNECTION_DISPATCH.sql).
3. Confirm `VW_D365_REQUESTS` returns `ENTITY_ID='CONNECTION'` rows.
4. Debug `PL_D365_Writeback` with small `TestRowsPerCombo`.
5. In monitor, confirm child `LKP_GetRequests` count > 0 for `CONNECTION`.

## Success criteria
- `FE_ProcessEntities` includes entity `CONNECTION`.
- Child `LKP_GetRequests` returns non-zero rows for `CONNECTION`.
- POSTs execute against Dataverse `/connections` endpoint.
- Response logging rows appear for `ENTITY_ID='CONNECTION'`.

## Connection FULL DEV

The user approved the existing DEV one-row-per-unordered-RE-pair rule: select
the row with the most roles, then the earliest start date, then the lowest RE
relationship ID. This can omit other relationship types for the same pair.
The existing Connection payload and its Contact/Account bindings are reused;
the existing mapper currently holds all Account-involved rows. The reported
2,000 Connections have not been independently reconciled against the detailed
pilot evidence.

### Reported DEV run: 18 December 2026

The user reported completing the SQL and ADF setup. The first debug stopped
at `LEGACY_WRITER_ENABLED` before any create. The user then disabled the DEV
shared Connection metadata row and reported one row updated. Following the
rerun and guidance to inspect `MDM_DB.GOLD.CONNECTION_FULL_TRACKING_DEV`, the
user reported "done". The run ID, outcome details, created count and tracking
rows were not supplied, so a successful captured load is not yet evidenced here.
ADF publication status was not stated.

The draft is separate from the shared dispatcher. The existing shared
Connection route can POST again after a payload change and does not consult the
new FULL ledger. **Keep the shared Connection writer disabled before, during
and after these FULL runs** until that route is made compatible with the ledger;
otherwise it can recreate previously loaded pairs even in a later run. This
applies to Connection only, not the other shared-dispatcher entities. Ensure no
earlier Connection dispatch is still running and no other Connection writer
operates while this route is in use. The draft checks the metadata enablement
and requires explicit single-writer confirmation, but cannot stop a writer
that already fetched requests or an unrelated external writer.

Compile in DEV, in this order:

1. [CONNECTION_FULL_TRACKING_DEV.sql](../GOLD/Tables/CONNECTION_FULL_TRACKING_DEV.sql)
   creates the create-once ledger. Never replace or clear an existing ledger.
2. [VW_D365_CONNECTION_FULL_PREVIEW_DEV.sql](../../INTEGRATION_DB/DYNAMICS/Views/VW_D365_CONNECTION_FULL_PREVIEW_DEV.sql)
   classifies existing mapper rows; its preview is not dispatchable.
3. [VW_D365_CONNECTION_FULL_REQUESTS_DEV.sql](../../INTEGRATION_DB/DYNAMICS/Views/VW_D365_CONNECTION_FULL_REQUESTS_DEV.sql)
   supplies the create-only request.
4. [SP_CONNECTION_FULL_TRACKING_DEV.sql](../GOLD/Procedures/SP_CONNECTION_FULL_TRACKING_DEV.sql)
   creates the reserve and capture procedures.
5. The user copies and validates
   [PL_D365_CONNECTION_FULL_DEV.json](../../ADF%20Pipeline/Dynamics/PL_D365_CONNECTION_FULL_DEV.json)
   in ADF. The user alone makes Snowflake and ADF changes.

Before any run, confirm Connection creation cannot trigger unsafe DEV
automation or synchronisation, the managed identity can see all relevant
Connections, and the shared Connection writer is disabled with no run already
in flight. The pipeline defaults to 10 records, accepts any positive count or
`0` for all eligible, and has `AllowDevCreate`, `ConfirmDevConnectionSafety`
and `ConfirmSingleConnectionWriter` set to false by default. Change these
parameters only after the actual conditions are satisfied. Start with a small
partial DEV run. The one-day timeout and sequential API calls can limit a
large run; an interrupted run must be reconciled, not treated as complete.

The preview holds unknown privacy, ambiguous party or role identities, invalid
nonblank dates, unknown canvasser flags and existing-rule holds. It also
holds a pair if any currently known source relationship for that pair has
prior Connection writeback or XREF evidence. A live Dynamics check looks for
the planned ID or either direction of the target party pair, regardless of
state or role. A duplicate causes `HOLD_DUPLICATE` and stops the run. The
ledger reserves the pair and target pair before the create; a failed or
uncertain write remains reserved and must be reconciled against Dynamics and
XREF. Never clear a reservation merely to retry.

The payload deliberately preserves the existing mapper: `description` uses
role 1, and any populated end date results in inactive status, including a
future end date. Direction and reciprocal creation have not been proven by
the available detailed Connection evidence. The pipeline verifies
the returned party IDs, role IDs and status before it captures the returned
`connectionid`. Dataverse can create a reciprocal
row; the captured XREF identifies the requested row, not a separately
verified reciprocal. Owner remains unmapped. No incremental route is
implemented or tested here.
