CREATE OR REPLACE VIEW INTEGRATION_DB.DYNAMICS.VW_D365_ENQUIRY_FULL_REQUESTS_DEV
COPY GRANTS AS

-- Bounded DEV test only: all appeal classifications and default Dynamics status.
-- Live customer and source-ID duplicate checks are required before POST.
WITH READY AS (
    SELECT P.RE_PROPOSAL_ID, P.CUSTOMER_TYPE, P.CUSTOMER_D365_ID,
        OBJECT_CONSTRUCT(
            'name', P.PROPOSED_D365_NAME,
            'mha_source', 'Raisers Edge',
            'mha_sourceid', TO_VARCHAR(P.RE_PROPOSAL_ID),
            'customerid_account@odata.bind',
                IFF(P.CUSTOMER_TYPE = 'account', '/accounts(' || P.CUSTOMER_D365_ID || ')', NULL),
            'customerid_contact@odata.bind',
                IFF(P.CUSTOMER_TYPE = 'contact', '/contacts(' || P.CUSTOMER_D365_ID || ')', NULL),
            'transactioncurrencyid@odata.bind',
                '/transactioncurrencies(' || P.PROPOSED_CURRENCY_D365_ID || ')'
            -- MAPPING STEP 4: add an approved and forwarded field here,
            -- for example, 'confirmed_target_field', P.RE_AMOUNT_ASKED.
        ) AS REQUEST_BODY
    FROM INTEGRATION_DB.DYNAMICS.VW_D365_ENQUIRY_FULL_PREVIEW_DEV P
    WHERE P.HOLD_REASONS = 'LIVE_DUPLICATE_CHECK_PENDING'
      AND P.CUSTOMER_TYPE IN ('account', 'contact')
)
SELECT 'D365_ENQUIRY_FULL_DEV' AS PIPELINE_ID,
    M.SOURCE_INSTANCE, 'ENQUIRY' AS ENTITY_ID,
    'ENQUIRY:' || TO_VARCHAR(R.RE_PROPOSAL_ID) AS GOLDEN_RECORD_ID,
    R.RE_PROPOSAL_ID, R.CUSTOMER_TYPE, R.CUSTOMER_D365_ID,
    M.API_BASE_URL || '/opportunities' AS REQUEST_URL,
    R.REQUEST_BODY, MD5(TO_VARCHAR(R.REQUEST_BODY)) AS PAYLOAD_MD5
FROM READY R
CROSS JOIN AUDIT_DB.CONFIG.PIPELINE_METADATA M
WHERE M.PIPELINE_ID = 'D365_WRITEBACK'
  AND M.SOURCE_INSTANCE = 'SNOWFLAKE_DEV'
  AND M.ENTITY_ID = 'CAMPAIGN'
  AND M.API_BASE_URL = 'https://nasdatamig.crm11.dynamics.com/api/data/v9.2'
  AND NOT EXISTS (
      SELECT 1 FROM MDM_DB.GOLD.ENQUIRY_FULL_TRACKING_DEV T
      WHERE T.RE_PROPOSAL_ID = R.RE_PROPOSAL_ID
  )
QUALIFY COUNT(*) OVER (PARTITION BY R.RE_PROPOSAL_ID) = 1;

GRANT SELECT ON VIEW INTEGRATION_DB.DYNAMICS.VW_D365_ENQUIRY_FULL_REQUESTS_DEV
TO ROLE R_NAS_ETL_DEV;
