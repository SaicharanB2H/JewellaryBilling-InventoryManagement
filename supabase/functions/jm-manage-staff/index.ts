import { createClient } from 'npm:@supabase/supabase-js@2.57.4';
const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info' };
const response = (body: unknown, status = 200) => new Response(JSON.stringify(body), {status, headers:{...cors,'Content-Type':'application/json'}});
Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok',{headers:cors});
  if (req.method !== 'POST') return response({error:'POST required'},405);
  const db = createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,{auth:{persistSession:false,autoRefreshToken:false}});
  try {
    const raw = await req.text();
    if (raw.length > 10000) return response({error:'Request too large'},413);
    const input = JSON.parse(raw);
    let actor: {id:number;role:string;shop_id:string|null;is_active:boolean}|null = null;
    {
      const token = req.headers.get('Authorization') || '';
      if (!token.startsWith('Bearer ')) return response({error:'Sign in required'},401);
      const {data,error} = await db.auth.getUser(token.slice(7));
      if (error || !data.user) return response({error:'Sign in required'},401);
      const profile = await db.from('jm_staff').select('id,role,shop_id,is_active').eq('auth_id',data.user.id).maybeSingle();
      actor = profile.data;
      if (profile.error || !actor?.is_active || !['admin','super_user'].includes(actor.role)) return response({error:'Admin access required'},403);
      if (actor.role === 'admin') {
        const shop = await db.from('jm_shops').select('is_active,deleting').eq('id',actor.shop_id).single();
        if (shop.error || !shop.data.is_active || shop.data.deleting) return response({error:'Shop access is paused'},403);
      }
    }
    const superActions = ['listShops','createAdmin','setShopActive','deleteShop'];
    if (superActions.includes(input.action) && actor?.role !== 'super_user') return response({error:'Super-user access required'},403);
    if (input.action === 'listShops') {
      const shops = await db.from('jm_shops').select('id,name,is_active,deleting,created_at').order('created_at');
      const staff = await db.from('jm_staff').select('id,shop_id,username,full_name,role,is_active').not('shop_id','is',null).order('id');
      if (shops.error || staff.error) throw Error('Cannot load shops');
      return response({ok:true,shops:shops.data.map(shop=>({...shop,staff:staff.data.filter(s=>s.shop_id===shop.id)}))});
    }
    if (['setShopActive','deleteShop'].includes(input.action)) {
      if (typeof input.shopId !== 'string') return response({error:'Shop required'},400);
      const {data:shop,error} = await db.from('jm_shops').select('id,name,deleting').eq('id',input.shopId).maybeSingle();
      if (error || !shop) return response({error:'Shop not found'},404);
      if (input.action === 'setShopActive') {
        if (typeof input.active !== 'boolean' || shop.deleting) return response({error:'Invalid shop state'},400);
        const update = await db.from('jm_shops').update({is_active:input.active}).eq('id',shop.id).eq('deleting',false).select('id').maybeSingle();
        if (update.error || !update.data) throw Error('Cannot update shop');
      } else {
        if (input.confirmName !== shop.name) return response({error:'Type the shop name to confirm permanent deletion'},400);
        const purge = await db.rpc('jm_purge_shop',{p_shop:shop.id});
        if (purge.error) throw purge.error;
        const pending = await db.from('jm_shops').select('pending_auth_ids').eq('id',shop.id).single();
        if (pending.error) throw pending.error;
        for (const id of pending.data.pending_auth_ids) {
          const removed = await db.auth.admin.deleteUser(id);
          if (removed.error && removed.error.status !== 404) return response({error:'Shop access and data removed. Retry deletion to finish account cleanup.'},503);
        }
        const removed = await db.from('jm_shops').delete().eq('id',shop.id);
        if (removed.error) throw removed.error;
      }
      return response({ok:true});
    }
    if (input.action === 'setActive') {
      if (actor?.role !== 'admin' || !Number.isSafeInteger(input.id) || typeof input.active !== 'boolean') return response({error:'Shop admin access required'},403);
      const {data,error} = await db.from('jm_staff').update({is_active:input.active}).eq('id',input.id).eq('shop_id',actor.shop_id).eq('role','salesman').select('id').maybeSingle();
      if (error || !data) return response({error:'Salesman account not found'},404);
      return response({ok:true});
    }
    if (!['createAdmin','createSalesman'].includes(input.action)) return response({error:'Unknown action'},400);
    if (input.action === 'createSalesman' && actor?.role !== 'admin') return response({error:'Shop admin access required'},403);
    const username = String(input.username || '').trim().toLowerCase();
    const name = String(input.name || '').trim();
    const shopName = String(input.shopName || '').trim();
    if (!/^[a-z0-9][a-z0-9._-]{2,49}$/.test(username) || name.length<1 || name.length>100 || typeof input.password!=='string' || input.password.length<10 || input.password.length>128 || (input.action==='createAdmin' && (shopName.length<1 || shopName.length>100))) return response({error:'Use a unique 3–50 character login ID, a name, and a password of 10–128 characters.'},400);
    const {data:account,error} = await db.auth.admin.createUser({email:`${username}@jewelmitra.invalid`,password:input.password,email_confirm:true,user_metadata:{full_name:name}});
    if (error || !account.user) return response({error:'Could not create account. The login ID may already exist.'},400);
    let profileError;
    if (input.action === 'createAdmin') {
      profileError = (await db.rpc('jm_provision_shop',{p_name:shopName,p_auth_id:account.user.id,p_username:username,p_full_name:name})).error;
    } else {
      profileError = (await db.rpc('jm_create_salesman',{p_actor_id:actor!.id,p_auth_id:account.user.id,p_username:username,p_name:name})).error;
    }
    if (profileError) {
      await db.auth.admin.deleteUser(account.user.id);
      return response({error:'Account setup failed. Try again with a different login ID.'},400);
    }
    return response({ok:true,username});
  } catch (_) { return response({error:'Unable to process account request'},400); }
});
