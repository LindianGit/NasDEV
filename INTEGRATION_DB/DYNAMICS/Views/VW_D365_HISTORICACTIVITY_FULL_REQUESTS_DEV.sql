CREATE OR REPLACE VIEW INTEGRATION_DB.DYNAMICS.VW_D365_HISTORICACTIVITY_FULL_REQUESTS_DEV
COPY GRANTS AS

-- Account and Contact navigation properties are confirmed in DEV metadata.
-- Both Account and Contact bindings passed one-record DEV tests.
-- Live customer and source-ID duplicate checks are required before POST.
WITH READY AS (
    SELECT P.RE_ACTION_ID, P.CUSTOMER_TYPE, P.CUSTOMER_D365_ID,
        OBJECT_CONSTRUCT(
            'mha_subject', 'RE Action ' || TO_VARCHAR(P.RE_ACTION_ID),
            'mha_source', 'Raisers Edge',
            'mha_sourceid', TO_VARCHAR(P.RE_ACTION_ID),
            'mha_activitydate', TO_CHAR(P.ACTIVITY_DATE, 'YYYY-MM-DD') || 'T00:00:00Z',
            'mha_CustomerId_account@odata.bind',
                IFF(P.CUSTOMER_TYPE = 'account', '/accounts(' || P.CUSTOMER_D365_ID || ')', NULL),
            'mha_CustomerId_contact@odata.bind',
                IFF(P.CUSTOMER_TYPE = 'contact', '/contacts(' || P.CUSTOMER_D365_ID || ')', NULL)
            -- MAPPING STEP 4: add an approved and forwarded field here,
            -- for example, 'confirmed_target_field', P.RE_ACTIVITY_CHANNEL.
        ) AS REQUEST_BODY
    FROM INTEGRATION_DB.DYNAMICS.VW_D365_HISTORICACTIVITY_FULL_PREVIEW_DEV P
    WHERE P.HOLD_REASONS = 'LIVE_DUPLICATE_CHECK_PENDING'
      AND P.CUSTOMER_TYPE IN ('account', 'contact')
)
SELECT 'D365_HISTORICACTIVITY_FULL_DEV' AS PIPELINE_ID,
    M.SOURCE_INSTANCE, 'HISTORICACTIVITY' AS ENTITY_ID,
    'HISTORICACTIVITY:' || TO_VARCHAR(R.RE_ACTION_ID) AS GOLDEN_RECORD_ID,
    R.RE_ACTION_ID, R.CUSTOMER_TYPE, R.CUSTOMER_D365_ID,
    M.API_BASE_URL || '/mha_historicactivities' AS REQUEST_URL,
    R.REQUEST_BODY, MD5(TO_VARCHAR(R.REQUEST_BODY)) AS PAYLOAD_MD5
FROM READY R
CROSS JOIN AUDIT_DB.CONFIG.PIPELINE_METADATA M
WHERE M.PIPELINE_ID = 'D365_WRITEBACK'
  AND M.SOURCE_INSTANCE = 'SNOWFLAKE_DEV'
  AND M.ENTITY_ID = 'CAMPAIGN'
  AND M.API_BASE_URL = 'https://nasdatamig.crm11.dynamics.com/api/data/v9.2'
  AND NOT EXISTS (
      SELECT 1 FROM MDM_DB.GOLD.HISTORICACTIVITY_FULL_TRACKING_DEV T
      WHERE T.RE_ACTION_ID = R.RE_ACTION_ID
  )
QUALIFY COUNT(*) OVER (PARTITION BY R.RE_ACTION_ID) = 1;

GRANT SELECT ON VIEW INTEGRATION_DB.DYNAMICS.VW_D365_HISTORICACTIVITY_FULL_REQUESTS_DEV
TO ROLE R_NAS_ETL_DEV;
