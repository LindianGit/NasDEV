CREATE OR REPLACE VIEW INTEGRATION_DB.DYNAMICS.VW_D365_PACKAGE_FULL_REQUESTS_DEV COPY GRANTS AS

-- DEV candidates only. The dispatcher requires one explicit Package ID and
-- checks live identities and both parents before tracking and creating.
--
-- New mappings: use the commented STEP 1 and STEP 2 SQL placeholders inside
-- VW_D365_PACKAGE_FULL_PREVIEW_DEV.sql in this folder, not this request view.
-- Its DRAFT_PAYLOAD feeds both REQUEST_BODY and PAYLOAD_MD5 below.
WITH CANDIDATES AS (
    SELECT
        P.*,
        LOWER(UUID_STRING(
            '6ba7b810-9dad-11d1-80b4-00c04fd430c8',
            'nas:dev:raisers_edge:package:' || TO_VARCHAR(P.RE_PACKAGE_ID)
        )) AS PLANNED_D365_GUID
    FROM INTEGRATION_DB.DYNAMICS.VW_D365_PACKAGE_FULL_PREVIEW_DEV P
    WHERE P.PREVIEW_ACTION = 'CREATE_CANDIDATE'
)
SELECT
    'D365_PACKAGE_FULL_DEV' AS PIPELINE_ID,
    M.SOURCE_INSTANCE,
    'PACKAGE' AS ENTITY_ID,
    C.GOLDEN_RECORD_ID,
    C.PLANNED_D365_GUID AS TARGET_GUID,
    'POST' AS HTTP_METHOD,
    M.API_BASE_URL || '/msnfp_packages' AS REQUEST_URL,
    -- Use the preview's commented SQL placeholders for new business fields.
    -- This adds only the planned primary ID to the complete preview payload.
    OBJECT_INSERT(
        C.DRAFT_PAYLOAD, 'msnfp_packageid', C.PLANNED_D365_GUID, TRUE
    ) AS REQUEST_BODY,
    M.AUTH_METHOD,
    M.AUTH_CONFIG,
    -- Hash the same complete payload and primary ID used by REQUEST_BODY.
    MD5(TO_VARCHAR(OBJECT_INSERT(
        C.DRAFT_PAYLOAD, 'msnfp_packageid', C.PLANNED_D365_GUID, TRUE
    ))) AS PAYLOAD_MD5,
    C.RE_PACKAGE_ID,
    C.RE_APPEAL_ID,
    C.RE_CAMPAIGN_ID,
    C.APPEAL_D365_ID,
    C.CAMPAIGN_D365_ID
FROM CANDIDATES C
CROSS JOIN AUDIT_DB.CONFIG.PIPELINE_METADATA M
WHERE M.PIPELINE_ID = 'D365_WRITEBACK'
  AND M.SOURCE_INSTANCE = 'SNOWFLAKE_DEV'
  AND M.ENTITY_ID = 'CAMPAIGN'
  AND M.API_BASE_URL = 'https://nasdatamig.crm11.dynamics.com/api/data/v9.2'
  AND NOT EXISTS (
      SELECT 1
      FROM MDM_DB.GOLD.PACKAGE_FULL_TRACKING_DEV T
      WHERE T.RE_PACKAGE_ID = C.RE_PACKAGE_ID
         OR LOWER(TRIM(T.D365_GUID)) = C.PLANNED_D365_GUID
  )
  AND NOT EXISTS (
      SELECT 1
      FROM MDM_DB.GOLD.XREF X
      WHERE X.SOURCE_SYSTEM = 'DYNAMICS'
        AND X.GOLDEN_RECORD_ID LIKE 'PACKAGE:%'
        AND LOWER(TRIM(X.SOURCE_RECORD_ID)) = C.PLANNED_D365_GUID
  )
  AND NOT EXISTS (
      SELECT 1
      FROM RAW.DYNAMICS.VW_ODS_MSNFP_PACKAGES D
      WHERE LOWER(TRIM(D.MSNFP_PACKAGEID)) = C.PLANNED_D365_GUID
  )
QUALIFY COUNT(*) OVER (PARTITION BY C.RE_PACKAGE_ID) = 1;
