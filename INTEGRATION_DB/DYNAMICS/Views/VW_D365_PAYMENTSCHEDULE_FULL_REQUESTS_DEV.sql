CREATE OR REPLACE VIEW INTEGRATION_DB.DYNAMICS.VW_D365_PAYMENTSCHEDULE_FULL_REQUESTS_DEV
COPY GRANTS AS

-- Live duplicate and dependency checks are required immediately before POST.
-- The separate DEV pipeline's create gate is off by default.
WITH READY AS (
    SELECT P.*,
        OBJECT_CONSTRUCT(
            'mha_source', 'Raisers Edge',
            'mha_sourceid', P.GIFT_IMPORT_ID,
            'msnfp_bookdate', TO_CHAR(P.GIFT_DATE, 'YYYY-MM-DD'),
            'msnfp_recurringamount', TRY_TO_DECIMAL(TO_VARCHAR(P.RE_AMOUNT), 18, 2),
            'msnfp_frequencyinterval', P.D365_FREQUENCY_INTERVAL,
            'msnfp_scheduletypecode', P.D365_SCHEDULE_TYPE,
            'msnfp_CustomerId_contact@odata.bind',
                '/contacts(' || P.D365_CONTACT_ID || ')',
            'msnfp_OriginatingCampaignId@odata.bind',
                '/campaigns(' || P.CAMPAIGN_D365_ID || ')',
            'msnfp_DesignationId@odata.bind',
                '/msnfp_designations(' || P.DESIGNATION_D365_ID || ')',
            'mha_paymenttypeid@odata.bind',
                '/mha_paymenttypes(' || P.D365_PAYMENT_TYPE_ID || ')',
            'statecode', P.D365_STATECODE,
            'statuscode', P.D365_STATUSCODE
            -- MAPPING STEP 4: add a confirmed, forwarded field here. For
            -- example, after exposing RE_BOOK_DATE in the preview, replace
            -- the existing msnfp_bookdate value with:
            -- TO_CHAR(P.RE_BOOK_DATE, 'YYYY-MM-DD')
        ) AS REQUEST_BODY
    FROM INTEGRATION_DB.DYNAMICS.VW_D365_PAYMENTSCHEDULE_FULL_PREVIEW_DEV P
    WHERE P.HOLD_REASONS = 'LIVE_DUPLICATE_CHECK_PENDING'
)
SELECT 'D365_PAYMENTSCHEDULE_FULL_DEV' AS PIPELINE_ID,
    M.SOURCE_INSTANCE, 'PAYMENTSCHEDULE' AS ENTITY_ID,
    'PAYMENTSCHEDULE:' || TO_VARCHAR(R.RE_REGULAR_GIVING_ID) AS GOLDEN_RECORD_ID,
    R.RE_REGULAR_GIVING_ID, R.GIFT_IMPORT_ID, R.D365_CONTACT_ID,
    R.CAMPAIGN_D365_ID, R.DESIGNATION_D365_ID, R.D365_PAYMENT_TYPE_ID,
    M.API_BASE_URL || '/msnfp_paymentschedules' AS REQUEST_URL,
    R.REQUEST_BODY, MD5(TO_VARCHAR(R.REQUEST_BODY)) AS PAYLOAD_MD5
FROM READY R
CROSS JOIN AUDIT_DB.CONFIG.PIPELINE_METADATA M
WHERE M.PIPELINE_ID = 'D365_WRITEBACK'
  AND M.SOURCE_INSTANCE = 'SNOWFLAKE_DEV'
  AND M.ENTITY_ID = 'CAMPAIGN'
  AND M.API_BASE_URL = 'https://nasdatamig.crm11.dynamics.com/api/data/v9.2'
  AND NOT EXISTS (
      SELECT 1 FROM MDM_DB.GOLD.PAYMENTSCHEDULE_FULL_TRACKING_DEV T
      WHERE T.RE_REGULAR_GIVING_ID = R.RE_REGULAR_GIVING_ID
  )
QUALIFY COUNT(*) OVER (PARTITION BY R.RE_REGULAR_GIVING_ID) = 1;

GRANT SELECT ON VIEW INTEGRATION_DB.DYNAMICS.VW_D365_PAYMENTSCHEDULE_FULL_REQUESTS_DEV
TO ROLE R_NAS_ETL_DEV;
