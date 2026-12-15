CREATE OR REPLACE VIEW INTEGRATION_DB.DYNAMICS.VW_D365_ADDRESSCHANGE_FULL_REQUESTS_DEV
COPY GRANTS AS

-- Requests contain real address data. This view does not authorise a create.
-- The caller must check live Dynamics for possible party/address matches,
-- hold matches, and reserve the request before creating. Use one writer.
-- Duplicate comparisons use the populated source fields; a blank target
-- field is treated as a possible match. Differently formatted values can
-- still evade an exact comparison.
WITH ADDRESS_FIELDS AS (
    SELECT P.RE_CONSTITUENT_ADDRESS_ID, P.PARTY_TYPE, P.PARTY_D365_ID,
        IFF(P.HAS_LINE1 = 1, TRIM(A.ADDRESSLINE1), NULL) AS LINE1,
        IFF(P.HAS_LINE2 = 1, TRIM(A.ADDRESSLINE2), NULL) AS LINE2,
        IFF(P.HAS_LINE3 = 1, TRIM(A.ADDRESSLINE3), NULL) AS LINE3,
        IFF(P.HAS_CITY = 1, TRIM(A.CITY), NULL) AS CITY,
        IFF(P.HAS_COUNTY = 1, TRIM(A.COUNTYDESCRIPTION), NULL) AS COUNTY,
        IFF(P.HAS_POSTCODE = 1, TRIM(A.POSTCODE), NULL) AS POSTCODE
        -- Country needs the workbook's ISO-code mapping. Once confirmed,
        -- select its source here and forward it into the payload below.
    FROM INTEGRATION_DB.DYNAMICS.VW_D365_ADDRESSCHANGE_FULL_PREVIEW_DEV P
    INNER JOIN RAW.RAISERS_EDGE.VW_ODS_T_ADDRESSES A ON A.ID = P.ADDRESS_ID
    WHERE P.HOLD_REASONS = 'LIVE_PARTY_AND_ADDRESS_DUPLICATE_CHECK_PENDING'
      AND P.PARTY_TYPE IN ('contact', 'account')
    QUALIFY COUNT(*) OVER (PARTITION BY P.RE_CONSTITUENT_ADDRESS_ID) = 1
),
PAYLOADS AS (
    SELECT F.RE_CONSTITUENT_ADDRESS_ID, F.PARTY_TYPE, F.PARTY_D365_ID,
        '_mha_partyid_value eq ' || F.PARTY_D365_ID || ' and (' ||
        ARRAY_TO_STRING(ARRAY_CONSTRUCT_COMPACT(
            IFF(F.LINE1 IS NOT NULL,
                '(mha_address_line1 eq null or mha_address_line1 eq ' || CHR(39) || CHR(39) ||
                ' or mha_address_line1 eq ' || CHR(39) ||
                REPLACE(F.LINE1, CHR(39), CHR(39) || CHR(39)) || CHR(39) || ')', NULL),
            IFF(F.LINE2 IS NOT NULL,
                '(mha_address_line2 eq null or mha_address_line2 eq ' || CHR(39) || CHR(39) ||
                ' or mha_address_line2 eq ' || CHR(39) ||
                REPLACE(F.LINE2, CHR(39), CHR(39) || CHR(39)) || CHR(39) || ')', NULL),
            IFF(F.LINE3 IS NOT NULL,
                '(mha_address_line3 eq null or mha_address_line3 eq ' || CHR(39) || CHR(39) ||
                ' or mha_address_line3 eq ' || CHR(39) ||
                REPLACE(F.LINE3, CHR(39), CHR(39) || CHR(39)) || CHR(39) || ')', NULL),
            IFF(F.CITY IS NOT NULL,
                '(mha_address_city eq null or mha_address_city eq ' || CHR(39) || CHR(39) ||
                ' or mha_address_city eq ' || CHR(39) ||
                REPLACE(F.CITY, CHR(39), CHR(39) || CHR(39)) || CHR(39) || ')', NULL),
            IFF(F.COUNTY IS NOT NULL,
                '(mha_address_stateorprovince eq null or mha_address_stateorprovince eq ' ||
                CHR(39) || CHR(39) || ' or mha_address_stateorprovince eq ' || CHR(39) ||
                REPLACE(F.COUNTY, CHR(39), CHR(39) || CHR(39)) || CHR(39) || ')', NULL),
            IFF(F.POSTCODE IS NOT NULL,
                '(mha_address_postalcode eq null or mha_address_postalcode eq ' ||
                CHR(39) || CHR(39) || ' or mha_address_postalcode eq ' || CHR(39) ||
                REPLACE(F.POSTCODE, CHR(39), CHR(39) || CHR(39)) || CHR(39) || ')', NULL)
        ), ' and ') || ')' AS DUPLICATE_FILTER,
        OBJECT_CONSTRUCT(
            'mha_address_line1', F.LINE1,
            'mha_address_line2', F.LINE2,
            'mha_address_line3', F.LINE3,
            'mha_address_city', F.CITY,
            'mha_address_stateorprovince', F.COUNTY,
            'mha_address_postalcode', F.POSTCODE,
            'mha_partyid_account@odata.bind',
                IFF(F.PARTY_TYPE = 'account', '/accounts(' || F.PARTY_D365_ID || ')', NULL),
            'mha_partyid_contact@odata.bind',
                IFF(F.PARTY_TYPE = 'contact', '/contacts(' || F.PARTY_D365_ID || ')', NULL)
            -- For an agreed new mapping, expose its source above and add
            -- the confirmed Dynamics field here; for example:
            -- 'mha_address_country', F.CONFIRMED_ISO_COUNTRY_CODE.
            -- Also include any new payload field in the fingerprint below.
        ) AS REQUEST_BODY
    FROM ADDRESS_FIELDS F
    WHERE COALESCE(LENGTH(F.LINE1), 0) <= 100
      AND COALESCE(LENGTH(F.LINE2), 0) <= 100
      AND COALESCE(LENGTH(F.LINE3), 0) <= 100
      AND COALESCE(LENGTH(F.CITY), 0) <= 100
      AND COALESCE(LENGTH(F.COUNTY), 0) <= 100
      AND COALESCE(LENGTH(F.POSTCODE), 0) <= 100
      AND COALESCE(F.LINE1, F.LINE2, F.LINE3, F.CITY,
          F.COUNTY, F.POSTCODE) IS NOT NULL
)
SELECT 'D365_ADDRESSCHANGE_FULL_DEV' AS PIPELINE_ID,
    M.SOURCE_INSTANCE, 'ADDRESSCHANGE' AS ENTITY_ID,
    'ADDRESSCHANGE:' || TO_VARCHAR(P.RE_CONSTITUENT_ADDRESS_ID) AS GOLDEN_RECORD_ID,
    P.RE_CONSTITUENT_ADDRESS_ID, P.PARTY_TYPE, P.PARTY_D365_ID,
    M.API_BASE_URL || '/mha_addresschanges' AS REQUEST_URL, P.REQUEST_BODY, P.DUPLICATE_FILTER,
    MD5(TO_VARCHAR(ARRAY_CONSTRUCT(
        TO_VARCHAR(P.RE_CONSTITUENT_ADDRESS_ID), P.PARTY_TYPE, P.PARTY_D365_ID,
        M.API_BASE_URL || '/mha_addresschanges',
        P.REQUEST_BODY:"mha_address_line1"::VARCHAR,
        P.REQUEST_BODY:"mha_address_line2"::VARCHAR,
        P.REQUEST_BODY:"mha_address_line3"::VARCHAR,
        P.REQUEST_BODY:"mha_address_city"::VARCHAR,
        P.REQUEST_BODY:"mha_address_stateorprovince"::VARCHAR,
        P.REQUEST_BODY:"mha_address_postalcode"::VARCHAR,
        P.REQUEST_BODY:"mha_partyid_account@odata.bind"::VARCHAR,
        P.REQUEST_BODY:"mha_partyid_contact@odata.bind"::VARCHAR,
        P.DUPLICATE_FILTER
    ))) AS REQUEST_MD5
FROM PAYLOADS P
CROSS JOIN AUDIT_DB.CONFIG.PIPELINE_METADATA M
WHERE M.PIPELINE_ID = 'D365_WRITEBACK'
  AND M.SOURCE_INSTANCE = 'SNOWFLAKE_DEV'
  AND M.ENTITY_ID = 'CAMPAIGN'
  AND M.API_BASE_URL = 'https://nasdatamig.crm11.dynamics.com/api/data/v9.2'
  AND NOT EXISTS (
      SELECT 1 FROM MDM_DB.GOLD.ADDRESSCHANGE_FULL_TRACKING_DEV T
      WHERE T.RE_CONSTITUENT_ADDRESS_ID = P.RE_CONSTITUENT_ADDRESS_ID
  )
QUALIFY COUNT(*) OVER (PARTITION BY P.RE_CONSTITUENT_ADDRESS_ID) = 1;

GRANT SELECT ON VIEW INTEGRATION_DB.DYNAMICS.VW_D365_ADDRESSCHANGE_FULL_REQUESTS_DEV
TO ROLE R_NAS_ETL_DEV;
