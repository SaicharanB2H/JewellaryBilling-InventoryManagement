# Jewel Mitra shop administration

Project: `hfrehsyvndazomdfmexv` (`sai_shop`). Jewel Mitra uses `jm_*` tables and the `jm_private` schema. Existing complaints-application tables and users remain separate.

## Owner login and shop setup

- Install the updated APK over the existing application, keeping its local data.
- The owner signs in as `superadmin`. The generated password is saved only in the gitignored `.jewelmitra-local/super-user-login.txt` file on the development laptop. Do not distribute this login to shops.
- The super-user screen creates a shop and its admin together. Enter a shop name, admin name, globally unique login ID, and password of 10–128 characters. Give those admin credentials to that shop.
- Each shop admin creates its own salesman accounts through **Salesman accounts**. Admins cannot create other admins or manage another shop.
- The original shop, its existing admin, salesmen and shared records were preserved. The former public first-admin setup route is closed.

## Pause, resume and deletion

**Pause shop** blocks that shop's admin and all its salesmen using live database membership checks, including requests made with existing access tokens. Individual salesman deactivations are retained when a shop resumes. The app checks account access on resume and every 30 seconds; local pawn operations also check live membership.

**Delete shop and data** requires typing the exact shop name. It permanently removes that shop's shared inventory, transaction history, customers, invoices/items, settings, import records, staff profiles and Auth logins. It leaves other shops intact. Deletion first blocks the shop and transactionally purges its shared records, then deletes Auth accounts. Pending account IDs remain in a blocked shop record if cleanup fails; **Finish deletion** safely retries it.

Data stored locally on phones, exported PDFs, local photos and backups cannot be remotely erased. Local pawn databases are separated by shop; the original shop retains its existing database. Deleted or paused shop accounts cannot access local pawn operations through the app. Pawn records are still local to each phone and are not shared or deleted by the cloud purge.

## Isolation and authorization

- Every shop-owned shared row has `shop_id`. Restrictive RLS policies enforce the caller's active shop alongside existing admin/salesman policies. Composite foreign keys prevent cross-shop record links.
- Prices/settings, customer phones, SKUs and imported invoice numbers are scoped per shop. Login IDs and inventory request IDs remain globally unique. Legacy inventory IDs and import source IDs are namespaced per shop.
- Supabase Auth stores credentials. The APK contains only the project URL and publishable key. Credentials and service keys must never be committed.
- The `jm-manage-staff` Edge Function requires gateway JWT verification, validates the caller through Auth, then looks up the live active membership and shop state. Only the super user can create admins, list shops, pause shops or delete them. A shop admin can create or disable only its own salesmen.
- Authorization uses database membership, never editable user metadata. Client roles cannot write staff roles or execute the service-only provisioning/purge functions.
- Bill creation still calculates prices server-side, locks stock, assigns ownership and saves the bill/stock changes atomically. Inventory creation and sale request IDs remain safe to retry within the owning shop.

## Existing data import

The original shop's admin may explicitly choose **Import this phone's old data**, review the counts and import the old local inventory, customers and invoices. New shop accounts cannot open or import the original shop's local database. The optional saved-prices import requires an empty destination shop. Local records remain on the phone. Missing old stock references in transaction history are counted and skipped. Repeated imports from the same phone into the same shop return the original result.

Inventory photos retain original phone-local file paths. The laptop bridge is still required for label printing. Internet is required for shared billing, inventory and access checks.

## Verification

- `supabase/tests/roles.sql`: 18 existing billing, role, inventory and import assertions, isolated to a temporary shop and rolled back.
- `supabase/tests/tenants.sql`: cross-shop reads/writes/RPC protection, independent customer phone numbers, own-shop billing, pause with existing JWTs, resume and isolated retryable deletion. All fixtures are rolled back.
- Live HTTP checks created two temporary shops, signed in their admins and a salesman, verified cross-shop management denial, pause/resume, typed deletion confirmation, Auth account deletion and old-token denial, then removed the fixtures.
- Flutter coverage includes super-user permissions and the pause/delete confirmation UI alongside existing billing, inventory, scanner, customer and printing tests.

Existing project-wide warnings for the complaints application's `handle_new_user` function and disabled leaked-password protection are outside this change. See Supabase's [search-path guidance](https://supabase.com/docs/guides/database/database-linter?lint=0011_function_search_path_mutable), [function permissions guidance](https://supabase.com/docs/guides/database/database-linter?lint=0028_anon_security_definer_function_executable), and [password protection guidance](https://supabase.com/docs/guides/auth/password-security).
