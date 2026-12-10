const { PGlite } = require('./helpers/database.cjs');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const { randomUUID: uuid } = require('node:crypto');

(async () => {
  const db = new PGlite();
  try {
    await db.exec(fs.readFileSync('tests/fixtures/support-authorization.sql', 'utf8'));
    await db.exec(fs.readFileSync('supabase/migrations/20261012190000_support_tickets.sql', 'utf8'));
    const [restaurant, otherRestaurant, owner, admin, worker, colleague, outsider, unconfirmed, revoked] = Array.from({length:9}, uuid);
    for (const id of [owner, admin, worker, colleague, outsider, unconfirmed, revoked]) {
      await db.query('insert into auth.users values ($1,$2)', [id, id === unconfirmed ? null : new Date().toISOString()]);
    }
    await db.query('insert into propina_restaurants(id,owner_id) values($1,$2),($3,$4)', [restaurant,owner,otherRestaurant,outsider]);
    for (const [user, local, role, scope, active] of [
      [owner,restaurant,'owner','shared',true], [admin,restaurant,'admin','shared',true],
      [worker,restaurant,'viewer','personal',true], [colleague,restaurant,'viewer','personal',true],
      [outsider,otherRestaurant,'owner','shared',true], [unconfirmed,restaurant,'viewer','personal',true],
      [revoked,restaurant,'viewer','personal',false]
    ]) await db.query('insert into propina_access(user_id,restaurant_id,role,read_scope,active) values($1,$2,$3,$4,$5)', [user,local,role,scope,active]);
    await db.query('insert into propina_day_settlements values($1,$2,1234),($1,$3,5678)', [restaurant,worker,colleague]);
    const login = async (user, role='authenticated') => {
      await db.exec('reset role');
      await db.query("select set_config('request.jwt.claim.sub',$1,false)", [user || '']);
      await db.exec('set role ' + role);
    };
    const ticket = async (local=restaurant, creator=worker, status='pendiente') => (await db.query(
      "insert into turnia_support_tickets(restaurant_id,created_by,category,subject,description,status) values($1,$2,'consulta','Consulta de prueba','Descripción de prueba de soporte',$3) returning id",
      [local,creator,status])).rows[0].id;
    await login(worker);
    await assert.rejects(() => ticket(), /row-level security/, 'Original policy blocks a valid personal worker');
    await db.exec('reset role');
    await db.exec(fs.readFileSync('supabase/migrations/20261127230624_turnia_personal_support_access.sql', 'utf8'));
    await login(worker);
    const ownTicket = await ticket();
    assert.equal((await db.query('select * from propina_restaurants')).rows.length, 0);
    assert.equal((await db.query('select * from propina_day_settlements')).rows.length, 0, 'Support does not expose payouts');
    await assert.rejects(() => ticket(otherRestaurant), /row-level security/);
    await assert.rejects(() => ticket(restaurant,owner), /row-level security/);
    await assert.rejects(() => ticket(restaurant,worker,'resuelto'), /row-level security/);
    await db.query("insert into turnia_support_messages(ticket_id,body) values($1,'Respuesta propia')", [ownTicket]);
    await login(colleague);
    const colleagueTicket = await ticket(restaurant,colleague);
    assert.deepEqual((await db.query('select id from turnia_support_tickets')).rows.map(r=>r.id), [colleagueTicket]);
    assert.equal((await db.query('select * from turnia_support_messages')).rows.length,0);
    await assert.rejects(() => db.query("insert into turnia_support_messages(ticket_id,body) values($1,'Mensaje ajeno')",[ownTicket]), /row-level security/);
    await login(worker);
    assert.deepEqual((await db.query('select id from turnia_support_tickets')).rows.map(r=>r.id),[ownTicket]);
    for (const user of [owner,admin]) { await login(user); await ticket(restaurant,user); }
    for (const user of [outsider,unconfirmed,revoked]) {
      await login(user); await assert.rejects(() => ticket(restaurant,user),/row-level security/);
    }
    for (const state of ["active=false", "active=true,archived_at=now()"]) {
      await db.exec('reset role'); await db.query('update propina_restaurants set '+state+' where id=$1',[restaurant]);
      await login(worker); await assert.rejects(() => ticket(),/row-level security/);
    }
    await login(null,'anon');
    await assert.rejects(() => ticket(),/permission denied/);
    await assert.rejects(() => db.query('select propina_private.turnia_can_open_support($1)',[restaurant]),/permission denied/);
    await login(null);
    assert.equal((await db.query('select propina_private.turnia_can_open_support($1) allowed',[restaurant])).rows[0].allowed,false);
    console.log('PASS support database: original failure, own ticket/conversation, tenant isolation, unchanged payout privacy, owner/admin, revoked/unconfirmed/inactive/archived/anonymous denial.');
  } finally { await db.close(); }
})().catch(error => { console.error(error); process.exitCode=1; });
