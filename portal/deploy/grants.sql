BEGIN;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO ap_runtime;
GRANT SELECT, INSERT, UPDATE ON core_account, core_bill, core_circle, core_payment TO ap_runtime;
GRANT SELECT, UPDATE ON core_biller TO ap_runtime;
GRANT SELECT, INSERT, UPDATE, DELETE ON core_attempt, core_member, django_session TO ap_runtime;
GRANT SELECT, INSERT ON core_event TO ap_runtime;
COMMIT;
