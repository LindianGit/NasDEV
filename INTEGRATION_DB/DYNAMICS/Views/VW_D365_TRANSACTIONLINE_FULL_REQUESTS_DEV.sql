CREATE OR REPLACE VIEW INTEGRATION_DB.DYNAMICS.VW_D365_TRANSACTIONLINE_FULL_REQUESTS_DEV AS

-- Separate bounded DEV route; shared Gift holds and the existing pilot remain
-- unchanged. A live duplicate check and reservation are required before create.
WITH SOURCE_GIFTS AS (
    SELECT ID, COUNT(*) AS SOURCE_ROWS, MIN(DATEADDED) AS DATE_ADDED
    FROM RAW.RAISERS_EDGE.VW_ODS_T_GIFTS
    GROUP BY ID
),
MAPPED AS (
    SELECT P.RE_SPLIT_ID, P.RE_GIFT_ID,
        TRY_TO_DECIMAL(TO_VARCHAR(P.RE_SPLIT_AMOUNT), 38, 2) AS SPLIT_AMOUNT,
        LOWER(TRIM(P.TRANSACTION_D365_ID)) AS TRANSACTION_D365_ID,
        LOWER(TRIM(P.DESIGNATION_D365_ID)) AS DESIGNATION_D365_ID,
        TO_CHAR(
            TRY_TO_DATE(LEFT(TRIM(G.DATE_ADDED), 10), 'YYYY-MM-DD'),
            'YYYY-MM-DD'
        ) AS RECORD_CREATED_DATE,
        M.API_BASE_URL
    FROM INTEGRATION_DB.DYNAMICS.VW_D365_TRANSACTIONLINE_FULL_PREVIEW_DEV P
    INNER JOIN SOURCE_GIFTS G
        ON G.ID = P.RE_GIFT_ID AND G.SOURCE_ROWS = 1
    CROSS JOIN AUDIT_DB.CONFIG.PIPELINE_METADATA M
    WHERE P.PREVIEW_STATUS = 'POTENTIAL_CANDIDATE'
      AND M.PIPELINE_ID = 'D365_WRITEBACK'
      AND M.SOURCE_INSTANCE = 'SNOWFLAKE_DEV'
      AND M.ENTITY_ID = 'CAMPAIGN'
      AND M.API_BASE_URL = 'https://nasdatamig.crm11.dynamics.com/api/data/v9.2'
      AND (NULLIF(TRIM(G.DATE_ADDED), '') IS NULL
          OR TRY_TO_DATE(LEFT(TRIM(G.DATE_ADDED), 10), 'YYYY-MM-DD') IS NOT NULL)
    QUALIFY COUNT(*) OVER (PARTITION BY P.RE_SPLIT_ID) = 1
),
KEYED AS (
    SELECT *,
        TO_VARCHAR(RE_SPLIT_ID) AS SOURCE_RECORD_ID,
        'DESIGNATEDCREDIT:' || TO_VARCHAR(RE_SPLIT_ID) AS GOLDEN_RECORD_ID,
        -- Reuse the shared Gift namespace; do not change this identity format.
        LOWER(UUID_STRING(
            '6ba7b810-9dad-11d1-80b4-00c04fd430c8',
            'nas:raisers_edge:designatedcredit:' || TO_VARCHAR(RE_SPLIT_ID)
        )) AS TARGET_GUID
    FROM MAPPED
),
PAYLOADS AS (
    SELECT *,
        API_BASE_URL || '/msnfp_designatedcredits(' || TARGET_GUID || ')' AS REQUEST_URL,
        OBJECT_CONSTRUCT(
            'msnfp_dataentryreference', SOURCE_RECORD_ID,
            'msnfp_amount', SPLIT_AMOUNT,
            'msnfp_transactionid@odata.bind',
                '/msnfp_transactions(' || TRANSACTION_D365_ID || ')',
            'msnfp_designatiedcredit_designationId@odata.bind',
                '/msnfp_designations(' || DESIGNATION_D365_ID || ')',
            'overriddencreatedon', RECORD_CREATED_DATE,
            'statuscode', 1
            -- MAPPING: Gift Aid Applicable needs the confirmed Gift Tax Claim
            -- Number/qualification source; Income Type needs the parent's
            -- approved mapping, and Data Entry Source needs a choice value.
            -- Add confirmed sources in MAPPED, forward them here and include
            -- them in REQUEST_MD5 below. Example only:
            -- 'confirmed_target_field', CONFIRMED_SOURCE_VALUE.
            -- Do not copy the pilot's Gift Aid false values or currency GUID.
        ) AS REQUEST_BODY
    FROM KEYED
),
READY AS (
    SELECT P.*
    FROM PAYLOADS P
    WHERE NOT EXISTS (
        SELECT 1
        FROM MDM_DB.GOLD.TRANSACTIONLINE_FULL_TRACKING_DEV L
        WHERE L.SOURCE_RECORD_ID = P.SOURCE_RECORD_ID
           OR L.TARGET_GUID = P.TARGET_GUID
    )
      AND NOT EXISTS (
        SELECT 1
        FROM MDM_DB.GOLD.GIFT_D365_IDENTITY I
        WHERE I.ENTITY_ID = 'DESIGNATEDCREDIT'
          AND (I.SOURCE_RECORD_ID = P.SOURCE_RECORD_ID
              OR LOWER(TRIM(I.D365_GUID)) = P.TARGET_GUID)
    )
      AND NOT EXISTS (
        SELECT 1
        FROM MDM_DB.GOLD.XREF X
        WHERE X.SOURCE_SYSTEM = 'DYNAMICS'
          AND (X.GOLDEN_RECORD_ID = P.GOLDEN_RECORD_ID
              OR (X.GOLDEN_RECORD_ID LIKE 'DESIGNATEDCREDIT:%'
                  AND LOWER(TRIM(X.SOURCE_RECORD_ID)) = P.TARGET_GUID))
    )
      AND NOT EXISTS (
        SELECT 1
        FROM AUDIT_DB.MONITORING.D365_WRITEBACK_STATE W
        WHERE W.ENTITY_ID = 'DESIGNATEDCREDIT'
          AND W.GOLDEN_RECORD_ID = P.GOLDEN_RECORD_ID
    )
)
SELECT SOURCE_RECORD_ID, RE_GIFT_ID, GOLDEN_RECORD_ID, TARGET_GUID,
    TRANSACTION_D365_ID, DESIGNATION_D365_ID, SPLIT_AMOUNT,
    REQUEST_URL, REQUEST_BODY, MD5(TO_VARCHAR(REQUEST_BODY)) AS PAYLOAD_MD5,
    -- Scalar inputs avoid depending on OBJECT key order across caller roles.
    MD5(TO_VARCHAR(ARRAY_CONSTRUCT(
        SOURCE_RECORD_ID, TO_VARCHAR(RE_GIFT_ID), TARGET_GUID, REQUEST_URL,
        TRANSACTION_D365_ID, DESIGNATION_D365_ID,
        TO_VARCHAR(SPLIT_AMOUNT), RECORD_CREATED_DATE, '1'
    ))) AS REQUEST_MD5
FROM READY;

GRANT SELECT ON VIEW INTEGRATION_DB.DYNAMICS.VW_D365_TRANSACTIONLINE_FULL_REQUESTS_DEV
TO ROLE R_NAS_ETL_DEV;
