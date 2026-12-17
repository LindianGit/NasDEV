CREATE OR REPLACE VIEW INTEGRATION_DB.DYNAMICS.VW_D365_CONSENT_FULL_REQUESTS_DEV AS

-- Dedicated approved DEV slice; shared Consent rules/gates and pilot stay held.
-- No target extract is assumed available: ADF also checks live Party/type and
-- existing consents for this Contact/type before reserving any new record.
WITH LEGACY_ATTEMPTS AS (
    SELECT DISTINCT TRIM(A.CONSTITUENT_ID) AS RE_CONSTITUENT_ID
    FROM RAW.RAISERS_EDGE.VW_ODS_T_CONSTITUENTATTRIBUTES A
    INNER JOIN AUDIT_DB.MONITORING.D365_WRITEBACK_STATE W
        ON W.GOLDEN_RECORD_ID IN (
            'CONSENT:' || TO_VARCHAR(A.ID), 'CONSENT_TEST:' || TO_VARCHAR(A.ID)
        )
    WHERE W.ENTITY_ID IN ('CONSENT', 'CONSENT_TEST')
),
LEGACY_IDENTITIES AS (
    SELECT DISTINCT TRIM(A.CONSTITUENT_ID) AS RE_CONSTITUENT_ID
    FROM RAW.RAISERS_EDGE.VW_ODS_T_CONSTITUENTATTRIBUTES A
    INNER JOIN MDM_DB.GOLD.XREF X
        ON X.GOLDEN_RECORD_ID IN (
            'CONSENT:' || TO_VARCHAR(A.ID), 'CONSENT_TEST:' || TO_VARCHAR(A.ID)
        )
    WHERE X.SOURCE_SYSTEM = 'DYNAMICS'
),
KEYED AS (
    SELECT P.*, M.API_BASE_URL,
        'RE Donations opt-out ' || P.D365_CONTACT_ID AS CONSENT_NAME,
        LOWER(UUID_STRING(
            '6ba7b810-9dad-11d1-80b4-00c04fd430c8',
            'nas:dev:raisers_edge:consent:donations:' || P.D365_CONTACT_ID
        )) AS TARGET_GUID
    FROM INTEGRATION_DB.DYNAMICS.VW_D365_CONSENT_FULL_PREVIEW_DEV P
    CROSS JOIN AUDIT_DB.CONFIG.PIPELINE_METADATA M
    WHERE P.PREVIEW_STATUS = 'POTENTIAL_CANDIDATE'
      AND M.PIPELINE_ID = 'D365_WRITEBACK'
      AND M.SOURCE_INSTANCE = 'SNOWFLAKE_DEV'
      AND M.ENTITY_ID = 'CAMPAIGN'
      AND M.API_BASE_URL = 'https://nasdatamig.crm11.dynamics.com/api/data/v9.2'
      AND NOT EXISTS (
          SELECT 1 FROM LEGACY_ATTEMPTS A
          WHERE A.RE_CONSTITUENT_ID = P.RE_CONSTITUENT_ID
      )
      AND NOT EXISTS (
          SELECT 1 FROM LEGACY_IDENTITIES X
          WHERE X.RE_CONSTITUENT_ID = P.RE_CONSTITUENT_ID
      )
    QUALIFY COUNT(*) OVER (PARTITION BY P.SOURCE_RECORD_ID) = 1
),
PAYLOADS AS (
    SELECT K.*,
        API_BASE_URL || '/mha_consents(' || TARGET_GUID || ')' AS REQUEST_URL,
        OBJECT_CONSTRUCT(
            'mha_name', CONSENT_NAME,
            'mha_consentfor_contact@odata.bind', '/contacts(' || D365_CONTACT_ID || ')',
            'mha_consenttypeid@odata.bind',
                '/mha_consenttypes(' || D365_CONSENT_TYPE_ID || ')',
            'mha_email', 862940001, 'mha_post', 862940001,
            'mha_sms', 862940001, 'mha_telephone', 862940001
            -- MAPPING: Consent Source/Source Note and custom For/By in both
            -- workbooks differ from supplied live metadata. Confirm actual
            -- target fields and approved sources before adding them to the
            -- preview, forwarding them here and updating REQUEST_MD5.
            -- Example only: 'confirmed_source_note_field', APPROVED_SOURCE_NOTE.
            -- Do not copy free-text comments, infer declared-by, substitute
            -- similarly named fields or invent effective/original dates.
        ) AS REQUEST_BODY
    FROM KEYED K
),
READY AS (
    SELECT P.*
    FROM PAYLOADS P
    WHERE NOT EXISTS (
        SELECT 1 FROM MDM_DB.GOLD.CONSENT_FULL_TRACKING_DEV L
        WHERE L.SOURCE_RECORD_ID = P.SOURCE_RECORD_ID
           OR L.TARGET_GUID = P.TARGET_GUID
           OR (L.D365_CONTACT_ID = P.D365_CONTACT_ID
               AND L.D365_CONSENT_TYPE_ID = P.D365_CONSENT_TYPE_ID)
    )
      AND NOT EXISTS (
        SELECT 1 FROM MDM_DB.GOLD.XREF X
        WHERE X.SOURCE_SYSTEM = 'DYNAMICS'
          AND (X.GOLDEN_RECORD_ID = P.GOLDEN_RECORD_ID
               OR (X.GOLDEN_RECORD_ID LIKE 'CONSENT%'
                   AND LOWER(TRIM(X.SOURCE_RECORD_ID)) = P.TARGET_GUID))
    )
      AND NOT EXISTS (
        SELECT 1 FROM AUDIT_DB.MONITORING.D365_WRITEBACK_STATE W
        WHERE W.GOLDEN_RECORD_ID = P.GOLDEN_RECORD_ID
          AND W.ENTITY_ID IN ('CONSENT', 'CONSENT_TEST')
    )
)
SELECT SOURCE_RECORD_ID, RE_CONSTITUENT_ID, PARTY_GOLDEN_RECORD_ID,
    D365_CONTACT_ID, D365_CONSENT_TYPE_ID, GOLDEN_RECORD_ID, TARGET_GUID,
    SOURCE_HISTORY_MD5, REQUEST_URL, REQUEST_BODY,
    MD5(TO_VARCHAR(REQUEST_BODY)) AS PAYLOAD_MD5,
    MD5(TO_VARCHAR(ARRAY_CONSTRUCT(
        'CONSENT_DONATIONS_FULL_V1', SOURCE_RECORD_ID, RE_CONSTITUENT_ID,
        PARTY_GOLDEN_RECORD_ID, D365_CONTACT_ID, D365_CONSENT_TYPE_ID,
        TARGET_GUID, SOURCE_HISTORY_MD5, REQUEST_URL, CONSENT_NAME,
        '862940001', '862940001', '862940001', '862940001'
    ))) AS REQUEST_MD5
FROM READY;

GRANT SELECT ON VIEW INTEGRATION_DB.DYNAMICS.VW_D365_CONSENT_FULL_REQUESTS_DEV
TO ROLE R_NAS_ETL_DEV;
