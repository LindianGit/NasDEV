CREATE OR REPLACE VIEW INTEGRATION_DB.DYNAMICS.VW_D365_DIRECTDEBIT_LINKTEST_PREVIEW_DEV AS

-- Reuse the recovery preview's source, privacy and identity guards.
-- The reference and Payment Method are made-up test data; no bank details are sent.
SELECT
    'DIRECTDEBIT_LINKTEST:224546' AS TEST_KEY,
    'MADE_UP_REFERENCE_AND_PAYMENTMETHOD' AS SOURCE_EVIDENCE,
    FALSE AS PREVIEW_DISPATCH_ALLOWED,
    OBJECT_CONSTRUCT(
        'mha_directdebitid', 'f7751797-a8ac-4d3e-9d7e-909d02181711',
        'mha_reference', 'TEST-DD-224546',
        'mha_payerid_contact@odata.bind', '/contacts(' || D365_CONTACT_ID || ')',
        'mha_paymentmethodid@odata.bind', '/msnfp_paymentmethods(6a0b5868-835a-4b84-ac27-baa64b7a809a)',
        'statuscode', 1
    ) AS DRAFT_PAYLOAD
FROM INTEGRATION_DB.DYNAMICS.VW_D365_DIRECTDEBIT_RECOVERY_PREVIEW_DEV
WHERE RE_RECURRING_GIFT_ID = 224546
  AND D365_CONTACT_ID = 'eaf1ddc5-a8e1-f111-84ea-70a8a575b5fc'
  AND SOURCE_EVIDENCE = 'SYNTHETIC_REFERENCE_ONLY';
