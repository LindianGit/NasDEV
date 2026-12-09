CREATE OR REPLACE VIEW INTEGRATION_DB.DYNAMICS.VW_D365_CAMPAIGN_FULL_PREVIEW_DEV AS

-- Review only: the extract and XREF can lag live Dynamics. This view does not
-- authorise dispatch or establish that a create can safely be retried.
WITH SOURCE_ROWS AS (
    SELECT
        C.*,
        NULLIF(TRIM(C.CAMPAIGNCODE), '') AS CODE_VALUE,
        UPPER(NULLIF(TRIM(C.CAMPAIGNCODE), '')) AS CODE_KEY,
        NULLIF(TRIM(C.CAMPAIGNDESCRIPTION), '') AS NAME_VALUE,
--check for duplicate records here id, campaigncode
        COUNT(*) OVER (PARTITION BY C.ID, UPPER(NULLIF(TRIM(C.CAMPAIGNCODE), ''))) AS SOURCE_ID_CODE_ROWS,
        COUNT(*) OVER (PARTITION BY C.ID) AS SOURCE_ID_ROWS,
        COUNT(*) OVER (
            PARTITION BY UPPER(NULLIF(TRIM(C.CAMPAIGNCODE), ''))
        ) AS SOURCE_CODE_ROWS
    FROM RAW.RAISERS_EDGE.ODS_T_CAMPAIGNS C
    WHERE C.IS_DELETED = FALSE OR C.IS_DELETED IS NULL
),
DYNAMICS_MATCHES AS (
/*
 Check Dynamics data by 
 Join records from RE source with RAW.DYNAMICS.VW_ODS_CAMPAIGNS & decide
   |-- Does this campaign already exist in Dynamics?
   |-- Is there exactly one match in dynamics?
   |-- Are there multiple matches in dynamics?
   |-- Are there conflicting source IDs in dynamics?
   |-- Are there conflicting campaign codes in dynamics?
*/
    SELECT
        S.ID AS RE_CAMPAIGN_ID,
        COUNT(DISTINCT LOWER(TRIM(D.CAMPAIGNID))) AS MATCHED_D365_IDS,
        COUNT_IF(
            D.CAMPAIGNID IS NULL
            OR NOT REGEXP_LIKE(
                LOWER(TRIM(D.CAMPAIGNID)),
                '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}'
            )
            OR LOWER(TRIM(D.CAMPAIGNID)) = '00000000-0000-0000-0000-000000000000'
        ) AS INVALID_D365_IDS,
        COUNT_IF(
            S.CODE_KEY IS NOT NULL
            AND UPPER(NULLIF(TRIM(D.CODENAME), '')) = S.CODE_KEY
            AND NULLIF(TRIM(D.MHA_SOURCEID), '') IS NOT NULL
            AND NULLIF(TRIM(D.MHA_SOURCEID), '') <> TO_VARCHAR(S.ID)
        ) AS CODE_WITH_DIFFERENT_SOURCE_ID,
        COUNT_IF(
            S.ID IS NOT NULL
            AND NULLIF(TRIM(D.MHA_SOURCEID), '') = TO_VARCHAR(S.ID)
            AND S.CODE_KEY IS NOT NULL
            AND NULLIF(TRIM(D.CODENAME), '') IS NOT NULL
            AND UPPER(TRIM(D.CODENAME)) <> S.CODE_KEY
        ) AS SOURCE_ID_WITH_DIFFERENT_CODE,
        MIN(LOWER(TRIM(D.CAMPAIGNID))) AS D365_ID
    FROM (SELECT DISTINCT ID, CODE_KEY FROM SOURCE_ROWS) S
    JOIN RAW.DYNAMICS.VW_ODS_CAMPAIGNS D
        ON (
            S.ID IS NOT NULL
            AND NULLIF(TRIM(D.MHA_SOURCEID), '') = TO_VARCHAR(S.ID)
        )
        OR (
            S.CODE_KEY IS NOT NULL
            AND UPPER(NULLIF(TRIM(D.CODENAME), '')) = S.CODE_KEY
        )
    GROUP BY S.ID
),
/*
This stores a link between the golden record id  and the dynamics  source record  - id 
         GOLDEN_RECORD_ID       SOURCE_RECORD_ID
         -------------------    -------------------------
          CAMPAIGN:1001          abc123-guid

the code asks for each CAMPAIGN:1234  
   How many XREF records exist?
   How many unique Dynamics GUIDs are linked?
   What is the Dynamics GUID?
   Something like this is not good
       CAMPAIGN:1001 -> GUID_A
       CAMPAIGN:1001 -> GUID_B
 also the guid must a valid format
 If anything is wrong with the record it put on HOLD and will not go to Dynamics
 */ 
XREF_MATCHES AS (
    SELECT
        GOLDEN_RECORD_ID,
        COUNT(*) AS XREF_ROWS,
        COUNT(DISTINCT LOWER(NULLIF(TRIM(SOURCE_RECORD_ID), ''))) AS XREF_IDS,
        MIN(LOWER(NULLIF(TRIM(SOURCE_RECORD_ID), ''))) AS XREF_D365_ID
    FROM MDM_DB.GOLD.XREF
    WHERE SOURCE_SYSTEM = 'DYNAMICS'
      AND GOLDEN_RECORD_ID LIKE 'CAMPAIGN:%'
    GROUP BY GOLDEN_RECORD_ID
),
XREF_TARGETS AS (
    SELECT
        LOWER(NULLIF(TRIM(SOURCE_RECORD_ID), '')) AS D365_ID,
        COUNT(DISTINCT GOLDEN_RECORD_ID) AS SOURCE_KEYS
    FROM MDM_DB.GOLD.XREF
    WHERE SOURCE_SYSTEM = 'DYNAMICS'
      AND GOLDEN_RECORD_ID LIKE 'CAMPAIGN:%'
    GROUP BY LOWER(NULLIF(TRIM(SOURCE_RECORD_ID), ''))
),
/*
Check if the record has already been writtento Dynamics. We do not want to write it twice
if writeback rows  = 1 then it has already been written to Dynamics at least once. 
*/ 
WRITEBACK_MATCHES AS (
    SELECT GOLDEN_RECORD_ID, COUNT(*) AS WRITEBACK_ROWS
    FROM AUDIT_DB.MONITORING.D365_WRITEBACK_STATE
    WHERE ENTITY_ID = 'CAMPAIGN'
    GROUP BY GOLDEN_RECORD_ID
),
/*
Check a table that store the attempts to record the record in dynamics i.e. 
RE_CAMPAIGN_ID     STATUS      D365_GUID
--------------     --------    ------------------------------------
1001               CREATED     abc123-guid
1002               FAILED      xyz456-guid
1003               CREATED     def789-guid
*/
TRACKING_MATCHES AS (
    SELECT
        RE_CAMPAIGN_ID,
        COUNT(*) AS TRACKING_ROWS,
        MIN(STATUS) AS TRACKING_STATUS,
        MIN(LOWER(TRIM(D365_GUID))) AS TRACKING_D365_ID
    FROM AUDIT_DB.MONITORING.CAMPAIGN_FULL_TRACKING_DEV
    GROUP BY RE_CAMPAIGN_ID
),
/*
This records the source row from above and adds the results of the previous 
  steps, including 
    Dynamics matches, 
    XREF,
    writeback status, 
    and tracking information.
so, we may have a record like:-

ID                             = 1001
CAMPAIGNCODE                   = XMAS2026
CAMPAIGNDESCRIPTION            = Christmas Appeal 2026
CAMPAIGNCATEGORYCODE           = ANNUAL
OVERALLGOAL                    = 100000
ACTIVE                         = TRUE
IS_DELETED                     = FALSE
CODE_VALUE                     = XMAS2026
CODE_KEY                       = XMAS2026
NAME_VALUE                     = Christmas Appeal 2026
SOURCE_ID_ROWS                 = 1
SOURCE_CODE_ROWS               = 1 
 
 -----results  
GOLDEN_RECORD_ID               = CAMPAIGN:1001
MATCHED_D365_IDS               = 1
INVALID_D365_IDS               = 0
CODE_WITH_DIFFERENT_SOURCE_ID  = 0
SOURCE_ID_WITH_DIFFERENT_CODE  = 0
D365_ID                        = a1b2c3d4-e5f6-1111-2222-333344445555
XREF_MATCHES
XREF_ROWS                      = 1
XREF_IDS                       = 1
XREF_D365_ID                   = a1b2c3d4-e5f6-1111-2222-333344445555
XREF_TARGET_SOURCE_KEYS        = 1
WRITEBACK_ROWS                 = 1
TRACKING_ROWS                  = 1
TRACKING_STATUS                = CREATED
TRACKING_D365_ID               = a1b2c3d4-e5f6-1111-2222-333344445555
START_DATE                     = 2026-10-01
END_DATE                       = 2026-12-31
*/

CHECKED AS (
    SELECT
        S.*,
        'CAMPAIGN:' || TO_VARCHAR(S.ID) AS GOLDEN_RECORD_ID,
        COALESCE(D.MATCHED_D365_IDS, 0) AS MATCHED_D365_IDS,
        COALESCE(D.INVALID_D365_IDS, 0) AS INVALID_D365_IDS,
        COALESCE(D.CODE_WITH_DIFFERENT_SOURCE_ID, 0) AS CODE_WITH_DIFFERENT_SOURCE_ID,
        COALESCE(D.SOURCE_ID_WITH_DIFFERENT_CODE, 0) AS SOURCE_ID_WITH_DIFFERENT_CODE,
        D.D365_ID,
        COALESCE(X.XREF_ROWS, 0) AS XREF_ROWS,
        COALESCE(X.XREF_IDS, 0) AS XREF_IDS,
        X.XREF_D365_ID,
        COALESCE(T.SOURCE_KEYS, 0) AS XREF_TARGET_SOURCE_KEYS,
        COALESCE(W.WRITEBACK_ROWS, 0) AS WRITEBACK_ROWS,
        COALESCE(L.TRACKING_ROWS, 0) AS TRACKING_ROWS,
        L.TRACKING_STATUS,
        L.TRACKING_D365_ID,
        TRY_TO_DATE(LEFT(NULLIF(TRIM(S.DATESTART), ''), 10), 'YYYY-MM-DD') AS START_DATE,
        TRY_TO_DATE(LEFT(NULLIF(TRIM(S.DATEFINISH), ''), 10), 'YYYY-MM-DD') AS END_DATE
    FROM SOURCE_ROWS S
    LEFT JOIN DYNAMICS_MATCHES D ON D.RE_CAMPAIGN_ID = S.ID
    LEFT JOIN XREF_MATCHES X
        ON X.GOLDEN_RECORD_ID = 'CAMPAIGN:' || TO_VARCHAR(S.ID)
    LEFT JOIN XREF_TARGETS T ON T.D365_ID = X.XREF_D365_ID
    LEFT JOIN WRITEBACK_MATCHES W
        ON W.GOLDEN_RECORD_ID = 'CAMPAIGN:' || TO_VARCHAR(S.ID)
    LEFT JOIN TRACKING_MATCHES L ON L.RE_CAMPAIGN_ID = S.ID
),
/*
The status/condition of each record is checked. if a record does not pass a test below it is
put on 'HOLD't 
*/
CLASSIFIED AS (
    SELECT
        C.*,
        CASE
            WHEN IS_DELETED IS NULL THEN 'UNKNOWN_DELETION_STATE'
            WHEN ID IS NULL THEN 'MISSING_SOURCE_ID'
            WHEN SOURCE_ID_ROWS <> 1 THEN 'DUPLICATE_SOURCE_ID'
            WHEN CODE_KEY IS NOT NULL AND SOURCE_CODE_ROWS <> 1 THEN 'DUPLICATE_SOURCE_CODE'
            WHEN INVALID_D365_IDS > 0 THEN 'INVALID_DYNAMICS_ID'
            WHEN MATCHED_D365_IDS > 1 THEN 'AMBIGUOUS_DYNAMICS_MATCH'
            WHEN CODE_WITH_DIFFERENT_SOURCE_ID > 0 THEN 'CODE_SOURCE_ID_CONFLICT'
            WHEN SOURCE_ID_WITH_DIFFERENT_CODE > 0 THEN 'SOURCE_ID_CODE_CONFLICT'
            WHEN XREF_ROWS > 1 OR (XREF_ROWS = 1 AND XREF_IDS <> 1) THEN 'AMBIGUOUS_XREF'
            WHEN XREF_ROWS = 1 AND (
                NOT REGEXP_LIKE(
                    XREF_D365_ID,
                    '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}'
                )
                OR XREF_D365_ID = '00000000-0000-0000-0000-000000000000'
            ) THEN 'INVALID_XREF_ID'
            WHEN XREF_TARGET_SOURCE_KEYS > 1 THEN 'XREF_TARGET_REUSED'
            WHEN XREF_ROWS = 1 AND MATCHED_D365_IDS = 1
                 AND XREF_D365_ID <> D365_ID THEN 'DYNAMICS_XREF_CONFLICT'
            WHEN XREF_ROWS = 1 AND MATCHED_D365_IDS = 0 THEN 'XREF_WITHOUT_EXTRACT_MATCH'
            WHEN TRACKING_ROWS > 1 OR (
                TRACKING_ROWS = 1 AND TRACKING_STATUS <> 'CREATED'
            ) THEN 'TRACKED_CREATE_REQUIRES_RECONCILIATION'
            WHEN TRACKING_ROWS = 1 AND (
                XREF_ROWS <> 1 OR MATCHED_D365_IDS <> 1
                OR TRACKING_D365_ID <> XREF_D365_ID
                OR TRACKING_D365_ID <> D365_ID
            ) THEN 'TRACKING_REQUIRES_RECONCILIATION'
            WHEN MATCHED_D365_IDS = 1 THEN NULL
            WHEN WRITEBACK_ROWS > 0 THEN 'EXISTING_WRITEBACK_REQUIRES_RECONCILIATION'
            WHEN CODE_VALUE IS NULL THEN 'MISSING_CAMPAIGN_CODE'
            WHEN NAME_VALUE IS NULL THEN 'MISSING_CAMPAIGN_NAME'
            WHEN NULLIF(TRIM(DATESTART), '') IS NOT NULL AND START_DATE IS NULL
                THEN 'INVALID_START_DATE'
            WHEN NULLIF(TRIM(DATEFINISH), '') IS NOT NULL AND END_DATE IS NULL
                THEN 'INVALID_END_DATE'
            ELSE NULL
        END AS HOLD_REASON
    FROM CHECKED C
)
/*
Select all the rows that have been classified including the ones on hold
Separate the fields that will be part of the payload for Dynamics into a different 
part of the select.

This view is later read by vw_d365_campaign_full_request_dev to generate the payload for Dynamics   
*/
SELECT
    ID AS RE_CAMPAIGN_ID,
    CODE_VALUE AS RE_CAMPAIGN_CODE,
    NAME_VALUE AS RE_CAMPAIGN_NAME,
    GOLDEN_RECORD_ID,
    D365_ID,
    XREF_D365_ID,
    MATCHED_D365_IDS,
    XREF_ROWS,
    WRITEBACK_ROWS,
    TRACKING_STATUS,
    TRACKING_D365_ID,
    EXTRACT_TS AS RE_EXTRACT_TS,
    CASE
        WHEN HOLD_REASON IS NOT NULL THEN 'HOLD'
        WHEN MATCHED_D365_IDS = 1 THEN 'SKIP_EXISTING'
        ELSE 'CREATE_CANDIDATE'
    END AS PREVIEW_ACTION,
    HOLD_REASON,
    FALSE AS PREVIEW_DISPATCH_ALLOWED,
    CAMPAIGNCATEGORYCODE AS RE_CATEGORY_CODE,
    CAMPAIGNCATEGORYDESCRIPTION AS RE_CATEGORY_DESCRIPTION,
    OVERALLGOAL AS RE_OVERALL_GOAL,
    ACTIVE AS RE_ACTIVE,
    ARRAY_CONSTRUCT_COMPACT(
        'msnfp_campaigncategory: no suitable RE source identified',
        'msnfp_campaign_defaultdesignation: no suitable RE source identified',
        'msnfp_campaigntype: mapping deferred',
        IFF(OVERALLGOAL IS NOT NULL
            AND (OVERALLGOAL < 0 OR OVERALLGOAL > 1000000000000),
            'expectedrevenue: source value outside Dynamics allowed range', NULL),
        IFF(ACTIVE IS NULL OR ACTIVE NOT IN (0, 1),
            'statecode/statuscode: source value is not 0 or 1', NULL)
    ) AS UNMATCHED_FIELDS,
    --These fields are being populated in the draft payload for Dynamics    
    OBJECT_CONSTRUCT(
        'actualend', TO_CHAR(END_DATE, 'YYYY-MM-DD'),
        'actualstart', TO_CHAR(START_DATE, 'YYYY-MM-DD'),
        'codename', CODE_VALUE,
        'description', NAME_VALUE,
        'expectedrevenue', IFF(
            OVERALLGOAL >= 0 AND OVERALLGOAL <= 1000000000000,
            ROUND(OVERALLGOAL, 2)::NUMBER(18, 2), NULL
        ),
        -- OBJECT_CONSTRUCT omits these NULL placeholders from the request.
        'msnfp_campaigncategory', NULL,
        'msnfp_campaign_defaultdesignation', NULL,
        'msnfp_campaigntype', NULL,
        'name', NAME_VALUE,
        'statecode', IFF(ACTIVE IN (0, 1), 0, NULL),
        'statuscode', CASE ACTIVE
            WHEN 0 THEN 3
            WHEN 1 THEN 2
        END,
        'mha_source', 'Raisers Edge',
        'mha_sourceid', TO_VARCHAR(ID),
        'mha_operatingentityid@odata.bind',
            '/mha_operatingentities(04158d1c-afe2-f111-84ea-70a8a575b5fc)'
    ) AS DRAFT_PAYLOAD
FROM CLASSIFIED;
