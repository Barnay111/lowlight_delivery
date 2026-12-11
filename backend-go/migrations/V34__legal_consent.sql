-- Record which version of the Terms / Privacy Policy / personal-data consent a client accepted and when
-- (Law of the RK No. 94-V requires the operator to be able to prove consent).
ALTER TABLE clients ADD COLUMN consent_version VARCHAR(32);
ALTER TABLE clients ADD COLUMN consent_accepted_at TIMESTAMPTZ;
