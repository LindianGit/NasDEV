-- Creates enabled, pilot-specific DEV metadata; shared writeback rows are unchanged.
-- This makes the two pilot requests eligible for dispatch after the view is deployed.
DECLARE
    V_INVALID_TEMPLATES NUMBER;
    V_CONFLICTS NUMBER;
    INVALID_TEMPLATES EXCEPTION (-20001, 'Expected one DEV metadata template per pilot entity.');
    INVALID_PILOT_METADATA EXCEPTION (-20002, 'Pilot metadata is duplicated, disabled, or inconsistent.');
BEGIN
    SELECT COUNT(*) INTO :V_INVALID_TEMPLATES
    FROM (
        SELECT E.ENTITY_ID
        FROM (
            SELECT COLUMN1 AS ENTITY_ID
            FROM VALUES ('CAMPAIGN'), ('DESIGNATION')
        ) AS E
        LEFT JOIN AUDIT_DB.CONFIG.PIPELINE_METADATA AS M
            ON M.PIPELINE_ID = 'D365_WRITEBACK'
            AND M.SOURCE_INSTANCE = 'SNOWFLAKE_DEV'
            AND M.ENTITY_ID = E.ENTITY_ID
        GROUP BY E.ENTITY_ID
        HAVING COUNT(M.ENTITY_ID) <> 1
            OR COUNT_IF(
                M.API_BASE_URL IS DISTINCT FROM
                    'https://nasdatamig.crm11.dynamics.com/api/data/v9.2'
            ) > 0
    );

    IF (V_INVALID_TEMPLATES > 0) THEN
        RAISE INVALID_TEMPLATES;
    END IF;

    SELECT COUNT(*) INTO :V_CONFLICTS
    FROM (
        SELECT ENTITY_ID
        FROM AUDIT_DB.CONFIG.PIPELINE_METADATA
        WHERE PIPELINE_ID = 'D365_PAYMENT_SCHEDULE_DEPENDENCIES_PILOT'
          AND SOURCE_INSTANCE = 'SNOWFLAKE_DEV'
          AND ENTITY_ID IN ('CAMPAIGN', 'DESIGNATION')
        GROUP BY ENTITY_ID
        HAVING COUNT(*) > 1
            OR COUNT_IF(
                API_BASE_URL IS DISTINCT FROM
                    'https://nasdatamig.crm11.dynamics.com/api/data/v9.2'
                OR ENABLED IS DISTINCT FROM TRUE
                OR SOURCE_TYPE IS DISTINCT FROM 'VIEW'
                OR LOAD_TYPE IS DISTINCT FROM 'FULL'
            ) > 0
    );

    IF (V_CONFLICTS > 0) THEN
        RAISE INVALID_PILOT_METADATA;
    END IF;

    INSERT INTO AUDIT_DB.CONFIG.PIPELINE_METADATA (
        PIPELINE_ID, SOURCE_INSTANCE, ENTITY_ID,
        SOURCE_TYPE, LOAD_TYPE, API_BASE_URL, AUTH_METHOD, AUTH_CONFIG,
        TARGET_DATABASE, TARGET_SCHEMA, TARGET_TABLE,
        EXECUTION_ORDER, ENABLED, NOTES
    )
    SELECT
        'D365_PAYMENT_SCHEDULE_DEPENDENCIES_PILOT',
        M.SOURCE_INSTANCE,
        M.ENTITY_ID,
        'VIEW',
        'FULL',
        M.API_BASE_URL,
        M.AUTH_METHOD,
        M.AUTH_CONFIG,
        'INTEGRATION_DB',
        'DYNAMICS',
        M.ENTITY_ID,
        CASE M.ENTITY_ID WHEN 'CAMPAIGN' THEN 10 ELSE 20 END,
        TRUE,
        'DEV-only dependency pilot: Campaign 142 and Designation 528.'
    FROM AUDIT_DB.CONFIG.PIPELINE_METADATA AS M
    WHERE M.PIPELINE_ID = 'D365_WRITEBACK'
      AND M.SOURCE_INSTANCE = 'SNOWFLAKE_DEV'
      AND M.ENTITY_ID IN ('CAMPAIGN', 'DESIGNATION')
      AND M.API_BASE_URL = 'https://nasdatamig.crm11.dynamics.com/api/data/v9.2'
      AND NOT EXISTS (
          SELECT 1
          FROM AUDIT_DB.CONFIG.PIPELINE_METADATA AS EXISTING
          WHERE EXISTING.PIPELINE_ID = 'D365_PAYMENT_SCHEDULE_DEPENDENCIES_PILOT'
            AND EXISTING.SOURCE_INSTANCE = M.SOURCE_INSTANCE
            AND EXISTING.ENTITY_ID = M.ENTITY_ID
      );

    RETURN 'Pilot metadata prepared. Shared writeback rows were not changed.';
END;
