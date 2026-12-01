create or replace view RAW.RAISERS_EDGE.VW_ODS_T_EMAILADDRESSES(
	ID,
	CONSTITUENTID,
	EMAILADDRESS,
	ISACTIVE,
	ISPRIMARY,
	TYPECODE,
	TYPEDESCRIPTION,
	IMPORTID,
	SEQUENCE
) as
SELECT
    ID,
    CONSTITUENTID,
    CASE
        WHEN EMAILADDRESS IS NULL                              THEN NULL
        WHEN TRIM(EMAILADDRESS) NOT LIKE '%@%'                THEN NULL
        WHEN TRIM(EMAILADDRESS) LIKE '% %'                    THEN NULL
        WHEN LOWER(TRIM(EMAILADDRESS)) IN (
            'no@email.com', 'test@test.com', 'noemail@noemail.com',
            'none@none.com', 'unknown@unknown.com', 'na@na.com'
        )                                                      THEN NULL
        ELSE EMAILADDRESS
    END                                                        AS EMAILADDRESS,
    ISACTIVE,
    ISPRIMARY,
    TYPECODE,
    TYPEDESCRIPTION,
    IMPORTID,
    SEQUENCE
FROM RAW_PROD.RAISERS_EDGE.ODS_T_EMAILADDRESSES
WHERE NOT IS_DELETED;
