CREATE OR REPLACE VIEW INTEGRATION_DB.DYNAMICS.VW_D365_PAYMENTMETHOD_PILOT_PREVIEW_DEV AS

-- One made-up technical test; no bank details or real payment method are sent.
-- Reuse the Direct Debit recovery preview's source, privacy and identity guards.
SELECT
    'PAYMENTMETHOD_TEST:224546' AS TEST_KEY,
    'MADE_UP_TEST_NO_BANK_DETAILS' AS SOURCE_EVIDENCE,
    FALSE AS PREVIEW_DISPATCH_ALLOWED,
    OBJECT_CONSTRUCT(
        'msnfp_paymentmethodid', '6a0b5868-835a-4b84-ac27-baa64b7a809a',
        'msnfp_CustomerId_contact@odata.bind', '/contacts(' || D365_CONTACT_ID || ')',
        'msnfp_type', 844060001
    ) AS DRAFT_PAYLOAD
FROM INTEGRATION_DB.DYNAMICS.VW_D365_DIRECTDEBIT_RECOVERY_PREVIEW_DEV
WHERE RE_RECURRING_GIFT_ID = 224546
  AND D365_CONTACT_ID = 'eaf1ddc5-a8e1-f111-84ea-70a8a575b5fc'
  AND SOURCE_EVIDENCE = 'SYNTHETIC_REFERENCE_ONLY';
