CREATE OR REPLACE VIEW INTEGRATION_DB.DYNAMICS.VW_D365_DONORCOMMITMENT_FULL_REQUESTS_DEV
COPY GRANTS AS

-- This pledge-only request view does not dispatch. Live donor and source-ID
-- checks are required immediately before a tracked create.
WITH READY AS (
    SELECT P.*,
        OBJECT_CONSTRUCT(
            'mha_source', 'Raisers Edge',
            'mha_sourceid', TO_VARCHAR(P.RE_PLEDGE_ID),
            'msnfp_totalamount', TRY_TO_DECIMAL(TO_VARCHAR(P.RE_PLEDGE_AMOUNT), 18, 2),
            -- MAPPING STEP 4: after confirming and exposing RE_BOOK_DATE in
            -- the preview, add it here, for example:
            -- 'msnfp_bookdate', TO_CHAR(P.RE_BOOK_DATE, 'YYYY-MM-DD'),
            'msnfp_CustomerId_' || P.DONOR_TYPE || '@odata.bind',
                '/' || P.DONOR_TYPE || 's(' || P.DONOR_D365_ID || ')',
            'transactioncurrencyid@odata.bind',
                '/transactioncurrencies(' || P.CURRENCY_D365_ID || ')',
            'statecode', P.D365_STATECODE,
            'statuscode', P.D365_STATUSCODE
        ) AS REQUEST_BODY
    FROM INTEGRATION_DB.DYNAMICS.VW_D365_DONORCOMMITMENT_FULL_PREVIEW_DEV P
    WHERE P.HOLD_REASONS = 'LIVE_DUPLICATE_CHECK_PENDING'
)
SELECT 'D365_DONORCOMMITMENT_FULL_DEV' AS PIPELINE_ID,
    M.SOURCE_INSTANCE, 'DONORCOMMITMENT' AS ENTITY_ID,
    'DONORCOMMITMENT:' || TO_VARCHAR(R.RE_PLEDGE_ID) AS GOLDEN_RECORD_ID,
    R.RE_PLEDGE_ID, R.DONOR_TYPE, R.DONOR_D365_ID,
    M.API_BASE_URL || '/msnfp_donorcommitments' AS REQUEST_URL,
    R.REQUEST_BODY, MD5(TO_VARCHAR(R.REQUEST_BODY)) AS PAYLOAD_MD5
FROM READY R
CROSS JOIN AUDIT_DB.CONFIG.PIPELINE_METADATA M
WHERE M.PIPELINE_ID = 'D365_WRITEBACK'
  AND M.SOURCE_INSTANCE = 'SNOWFLAKE_DEV'
  AND M.ENTITY_ID = 'CAMPAIGN'
  AND M.API_BASE_URL = 'https://nasdatamig.crm11.dynamics.com/api/data/v9.2'
  AND NOT EXISTS (
      SELECT 1 FROM MDM_DB.GOLD.DONORCOMMITMENT_FULL_TRACKING_DEV T
      WHERE T.RE_PLEDGE_ID = R.RE_PLEDGE_ID
  )
QUALIFY COUNT(*) OVER (PARTITION BY R.RE_PLEDGE_ID) = 1;

GRANT SELECT ON VIEW INTEGRATION_DB.DYNAMICS.VW_D365_DONORCOMMITMENT_FULL_REQUESTS_DEV
TO ROLE R_NAS_ETL_DEV;
