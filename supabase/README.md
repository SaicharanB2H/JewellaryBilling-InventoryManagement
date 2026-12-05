# Jewel Mitra shared shop

Project: `hfrehsyvndazomdfmexv` (`sai_shop`). Jewel Mitra uses `jm_*` tables and the `jm_private` schema. The project's existing complaints application tables and users were left intact.

## First use

1. Install the updated APK over the existing app, keeping its local data.
2. Choose **First time? Set up admin**. Enter the one-time code from the gitignored `.jewelmitra-local/admin-setup-code.txt` file on the development laptop. Choose your admin login ID, name, and password (10–128 characters). Setup is permanently closed after the first admin is created.
3. On the phone that has the old inventory and bills, sign in as admin and open **Import this phone's old data** in the drawer. Review the counts before importing. The optional saved-prices import is allowed only while shared inventory and bills are empty. Local records are kept. History entries referring to items already deleted from the phone are counted and skipped; they do not block the inventory and bill import. Repeating a completed import from the same phone returns its original result.
4. Open **Salesman accounts** to create individual login IDs and passwords. Install the same APK on the other phones and sign in with those accounts. Deactivation immediately blocks database access, including requests using an existing access token.
5. Admin can view all bills in **Bills History**, identify their creator, and search by invoice number, salesman name/ID, or notes. Salesmen see only their own bills.

Internet is required for shared data. The app does not silently create local bills while offline. Refresh lists to see changes made on other phones. The laptop bridge is still required for label printing, but is not required for shared inventory or billing.

Inventory photos currently retain the original phone's local file paths; photo uploads are not part of this change. Pawn data continues using the existing local module and is available only through the admin interface.

## Authorization and billing

- Supabase Auth stores credentials. The APK contains only the project URL and publishable key.
- Login IDs are normalized to lowercase and mapped to synthetic `@jewelmitra.invalid` identities. No email confirmation or email delivery is used for these shop accounts. Admin assigns passwords directly.
- Only the `jm-manage-staff` Edge Function uses a server credential. It verifies the caller's JWT with Auth and looks up their active admin membership before creating or disabling a salesman. The first-admin operation instead requires a high-entropy, single-use setup code. Gateway JWT verification is disabled for this function because first-time setup has no user session; all other actions authenticate inside the handler.
- Roles come from `jm_staff`, not user-editable JWT metadata. The client cannot write staff roles.
- RLS protects reads and admin writes. Salesmen can read inventory/prices and their own bills/customers. They cannot insert or modify inventory, prices, users, or invoice tables.
- The bill RPC derives scanned item details, rates, wastage, stone charges and tax from trusted rows. Salesmen cannot add manual items or discounts. Scanned item details are read-only in the app; admin changes them through inventory and prices through the dashboard.
- Bill creation locks the inventory rows, assigns bill ownership server-side, saves invoice/items, and marks stock sold in one transaction. A stable request UUID prevents a lost response from making a duplicate bill. Inventory creation similarly uses a stable request ID and commits the new item and audit record together.
- The inventory Delete action archives the shared item so it disappears from stock lists and scanning while its bill references and audit history remain intact.
- The SQL wrappers use `SECURITY INVOKER`. The privileged transactional implementations are in the private schema, have empty search paths, explicitly check the caller, and have their default public/anonymous execute grants revoked.

## Verification

`supabase/tests/roles.sql` exercises 18 authorization, pricing, duplicate-sale, import and inventory-creation assertions, then rolls back all fixtures. Sequence numbers can have harmless gaps after tests. Flutter tests include role-specific navigation and billing controls plus the existing scanner, customer, filtering and label-printing coverage.

The live Edge Function was checked to reject unsigned account creation (401) and invalid first-admin setup codes (403). First admin creation and cross-phone UI use still require the user's setup on a phone.

The final advisors reported no security findings for the new Jewel Mitra objects. Newly created indexes can show informational "unused index" findings until real usage starts. Existing warnings in the complaints application were not modified:

- Existing `handle_new_user` function: [search path](https://supabase.com/docs/guides/database/database-linter?lint=0011_function_search_path_mutable) and [public execute grants](https://supabase.com/docs/guides/database/database-linter?lint=0028_anon_security_definer_function_executable).
- Project-wide [leaked-password protection](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection) is disabled.

Migrations and Edge Function source are stored here. Do not commit the setup code or any service-role/secret key.
