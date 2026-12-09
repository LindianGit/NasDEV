-- DEV preparation and read-only review, not a deployment or cleanup script.
--
-- Deployment order, after reviewing permissions and the SQL:
-- 1. CAMPAIGN_FULL_TRACKING_DEV.sql (create once, never replace).
-- 2. VW_D365_CAMPAIGN_FULL_PREVIEW_DEV.sql.
-- 3. CAMPAIGN_FULL_METADATA_DEV.sql (inserts disabled metadata).
-- 4. VW_D365_CAMPAIGN_FULL_REQUESTS_DEV.sql.
-- 5. SP_CAMPAIGN_FULL_TRACKING_DEV.sql.
-- 6. Prepare changes to the existing dispatcher locally. Review and approve
--    deployment and testing separately. Do not use the separate draft pipeline.
--    Its local Campaign guard defaults to blocking the full load. One create
--    succeeded; manual cleanup reconciliation remains untested.
--
-- This code reads RAW.RAISERS_EDGE.ODS_T_CAMPAIGNS, not the repository view
-- that points to RAW_PROD. Confirm the live source's origin and freshness.
-- Dynamics and XREF extracts can lag. Before any dispatch, reconcile against
-- live Dynamics, check the TEST ONLY operating entity, target metadata, field
-- lengths, defaults, and any automation. Dates are candidate mappings.
-- Test conditional creation and response shape separately in DEV. ADF pipeline
-- concurrency does not prevent other writers; never run overlapping writers.
--
-- The pilot completed with metadata disabled afterward. The full-load request
-- view was compiled with no Campaign restriction and an independent FALSE gate.
-- The full-load dispatcher draft adds AllowCampaignFullLoad, default FALSE;
-- it also requires TestRowsPerCombo = 0 and the DEV Campaign parameters.
-- Do not open the gates or set the flag without separate full-load approval.
-- The local dispatcher draft checks live Dynamics per candidate. One match
-- with the same source ID and code is skipped; conflicting, multiple or
-- paginated matches are held. Successful pipeline return values include
-- campaignLiveOutcomes for these skips and holds; created records are in the
-- tracking table. The decision expression was tested with live DEV responses;
-- the actual write route's skip and hold branches were not exercised.
-- The local dispatcher has a non-writing simulated decision test under
-- PipelineId D365_CAMPAIGN_PREFLIGHT_TEST_DEV. It still runs the dispatcher's
-- existing read-only request lookup; it does not exercise live Dynamics.
-- The separate D365_CAMPAIGN_LIVE_TEST_DEV mode reads the existing Campaign 4
-- from Dynamics and checks skip and conflicting-ID hold decisions without
-- invoking create or tracking. Both live decision tests succeeded in DEV.
-- No automatic retry is safe for STARTED or UNCERTAIN rows. Reconcile live
-- Dynamics, XREF and ADF output before any recovery.
-- ADF ForEach may continue other iterations after an item fails; inspect every
-- ledger row and the pipeline result. Do not assume fail-fast behavior.
-- RUN_ID is the dispatcher (child) pipeline run ID, not the parent run ID.

SELECT
    COUNT(*) AS ROWS_IN_PREVIEW,
    COUNT_IF(PREVIEW_ACTION = 'CREATE_CANDIDATE') AS CREATE_CANDIDATES,
    COUNT_IF(PREVIEW_ACTION = 'SKIP_EXISTING') AS SKIPPED,
    COUNT_IF(PREVIEW_ACTION = 'HOLD') AS HELD,
    MIN(RE_EXTRACT_TS) AS OLDEST_EXTRACT_TS,
    MAX(RE_EXTRACT_TS) AS NEWEST_EXTRACT_TS
FROM INTEGRATION_DB.DYNAMICS.VW_D365_CAMPAIGN_FULL_PREVIEW_DEV;

SELECT PREVIEW_ACTION, HOLD_REASON, COUNT(*) AS CAMPAIGN_COUNT
FROM INTEGRATION_DB.DYNAMICS.VW_D365_CAMPAIGN_FULL_PREVIEW_DEV
GROUP BY PREVIEW_ACTION, HOLD_REASON
ORDER BY PREVIEW_ACTION, HOLD_REASON;

SELECT RE_CAMPAIGN_ID, RE_CAMPAIGN_CODE, D365_ID, XREF_D365_ID,
    PREVIEW_ACTION, HOLD_REASON, WRITEBACK_ROWS, TRACKING_STATUS,
    TRACKING_D365_ID, UNMATCHED_FIELDS, DRAFT_PAYLOAD
FROM INTEGRATION_DB.DYNAMICS.VW_D365_CAMPAIGN_FULL_PREVIEW_DEV
ORDER BY RE_CAMPAIGN_ID;

-- Zero is expected while metadata is disabled or the full-load view gate is shut.
SELECT COUNT(*) AS READY_REQUESTS
FROM INTEGRATION_DB.DYNAMICS.VW_D365_CAMPAIGN_FULL_REQUESTS_DEV;

-- CREATED identifies confirmed creates by this load. STARTED and UNCERTAIN
-- are not proof of ownership and must be reconciled, not automatically deleted.
-- The intended cleanup is a separately approved, run-based removal of verified
-- creates, performed manually in Dynamics. The cleanup process and the draft
-- reconciliation procedure are not yet tested. Stop other Campaign and XREF
-- writers, verify each record and its dependencies in live Dynamics, and
-- approve the list before deleting. STARTED and UNCERTAIN must not be deleted
-- based on tracking alone. After independently confirming a specific record
-- is absent, the draft reconciliation procedure removes only its matching
-- load-owned XREF and retains the tracking row as DELETED. It cannot verify
-- Dynamics itself. DELETED rows remain held for separate reconciliation.
SELECT RUN_ID, RE_CAMPAIGN_ID, D365_GUID, STATUS, STARTED_AT, CAPTURED_AT
FROM AUDIT_DB.MONITORING.CAMPAIGN_FULL_TRACKING_DEV
ORDER BY STARTED_AT, RE_CAMPAIGN_ID;

-- Replace <RUN_ID> with the run being reviewed. This does not authorise or
-- perform deletion: check live Dynamics, dependencies and side effects first.
WITH RUN_XREF AS (
    SELECT
        T.RUN_ID,
        T.RE_CAMPAIGN_ID,
        T.D365_GUID,
        T.STATUS,
        T.STARTED_AT,
        T.CAPTURED_AT,
        COALESCE(COUNT_IF(
            X.GOLDEN_RECORD_ID = 'CAMPAIGN:' || TO_VARCHAR(T.RE_CAMPAIGN_ID)
        ), 0) AS SOURCE_XREF_ROWS,
        COALESCE(COUNT_IF(
            LOWER(TRIM(X.SOURCE_RECORD_ID)) = LOWER(TRIM(T.D365_GUID))
        ), 0) AS GUID_XREF_ROWS,
        COALESCE(COUNT_IF(
            X.GOLDEN_RECORD_ID = 'CAMPAIGN:' || TO_VARCHAR(T.RE_CAMPAIGN_ID)
            AND LOWER(TRIM(X.SOURCE_RECORD_ID)) = LOWER(TRIM(T.D365_GUID))
            AND X.LINKED_BY = 'CAMPAIGN_FULL_DEV'
        ), 0) AS OWNED_XREF_ROWS
    FROM AUDIT_DB.MONITORING.CAMPAIGN_FULL_TRACKING_DEV T
    LEFT JOIN MDM_DB.GOLD.XREF X
      ON X.SOURCE_SYSTEM = 'DYNAMICS'
     AND (
         X.GOLDEN_RECORD_ID = 'CAMPAIGN:' || TO_VARCHAR(T.RE_CAMPAIGN_ID)
         OR LOWER(TRIM(X.SOURCE_RECORD_ID)) = LOWER(TRIM(T.D365_GUID))
     )
    WHERE T.RUN_ID = '<RUN_ID>'
    GROUP BY T.RUN_ID, T.RE_CAMPAIGN_ID, T.D365_GUID, T.STATUS,
        T.STARTED_AT, T.CAPTURED_AT
)
SELECT
    RUN_ID, RE_CAMPAIGN_ID, D365_GUID, STATUS, STARTED_AT, CAPTURED_AT,
    SOURCE_XREF_ROWS, GUID_XREF_ROWS, OWNED_XREF_ROWS,
    CASE
        WHEN STATUS <> 'CREATED' THEN 'RECONCILE_STATUS'
        WHEN SOURCE_XREF_ROWS <> 1 OR GUID_XREF_ROWS <> 1 OR OWNED_XREF_ROWS <> 1
            THEN 'RECONCILE_XREF'
        ELSE 'REVIEW_IN_DYNAMICS'
    END AS CLEANUP_REVIEW
FROM RUN_XREF
ORDER BY RE_CAMPAIGN_ID;
