import { createClient } from 'npm:@supabase/supabase-js@2.57.4';

const cors = { 'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info' };
const response = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { ...cors, 'Content-Type': 'application/json' },
});

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  if (req.method !== 'POST') return response({ error: 'POST required' }, 405);
  const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
    { auth: { persistSession: false, autoRefreshToken: false } });
  try {
    const raw = await req.text();
    if (raw.length > 10000) return response({ error: 'Request too large' }, 413);
    const input = JSON.parse(raw);
    if (input.action !== 'setup') {
      // Normal calls authenticate explicitly. A publishable key is never a user identity.
      const authorization = req.headers.get('Authorization') || '';
      if (!authorization.startsWith('Bearer ')) return response({ error: 'Sign in required' }, 401);
      const { data: identity, error: authError } = await admin.auth.getUser(authorization.slice(7));
      if (authError || !identity.user) return response({ error: 'Sign in required' }, 401);
      const { data: actor, error } = await admin.from('jm_staff').select('id,role,is_active')
        .eq('auth_id', identity.user.id).maybeSingle();
      if (error || actor?.role !== 'admin' || !actor.is_active) return response({ error: 'Admin access required' }, 403);
    } else {
      if (typeof input.setupCode !== 'string' || input.setupCode.length > 200) {
        return response({ error: 'One-time setup code required' }, 403);
      }
      const { data: valid, error } = await admin.rpc('jm_setup_valid', { p_key: input.setupCode });
      if (error || valid !== true) return response({ error: 'Setup code invalid or already used' }, 403);
    }

    if (input.action === 'setActive') {
      if (!Number.isSafeInteger(input.id) || typeof input.active !== 'boolean') {
        return response({ error: 'Invalid account' }, 400);
      }
      const { data, error } = await admin.from('jm_staff').update({ is_active: input.active })
        .eq('id', input.id).eq('role', 'salesman').select('id').maybeSingle();
      if (error || !data) return response({ error: 'Salesman account not found' }, 400);
      return response({ ok: true });
    }
    if (!['setup', 'createSalesman'].includes(input.action)) return response({ error: 'Unknown action' }, 400);
    const username = String(input.username || '').trim().toLowerCase();
    const name = String(input.name || '').trim();
    const password = input.password;
    if (!/^[a-z0-9][a-z0-9._-]{2,49}$/.test(username) || name.length < 1 || name.length > 100 ||
        typeof password !== 'string' || password.length < 10 || password.length > 128) {
      return response({ error: 'Use a 3–50 character login ID, a name, and a password of 10–128 characters.' }, 400);
    }
    const { data: account, error: createError } = await admin.auth.admin.createUser({
      email: `${username}@jewelmitra.invalid`, password, email_confirm: true,
      user_metadata: { full_name: name },
    });
    if (createError || !account.user) return response({ error: 'Could not create account. The login ID may already exist.' }, 400);
    let profileError;
    if (input.action === 'setup') {
      const result = await admin.rpc('jm_finish_setup', { p_key: input.setupCode,
        p_auth_id: account.user.id, p_username: username, p_name: name });
      profileError = result.error;
    } else {
      const result = await admin.from('jm_staff').insert({ auth_id: account.user.id,
        username, full_name: name, role: 'salesman' });
      profileError = result.error;
    }
    if (profileError) {
      // Compensate only for the account created by this failed request.
      await admin.auth.admin.deleteUser(account.user.id);
      return response({ error: 'Account setup failed. Try a different ID or check your setup code.' }, 400);
    }
    return response({ ok: true, username });
  } catch (_) {
    return response({ error: 'Unable to process account request' }, 400);
  }
});
