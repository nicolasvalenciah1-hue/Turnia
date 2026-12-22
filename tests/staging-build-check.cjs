const {build}=require('../scripts/build-staging.cjs'),assert=require('node:assert/strict'),fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const dir=fs.mkdtempSync(path.join(os.tmpdir(),'turnia-build-')),out=path.join(dir,'assets'),url='https://abcdefghijklmnopqrst.supabase.co',key='sb_publishable_synthetic_test_only';
try{
 assert.throws(()=>build({url:'https://kfaolqnrqlypoyzkejlt.supabase.co',key,out}));
 for(const target of ['https://nyqbftnnbdqiiipvkixo.supabase.co','https://ugcmnzhgxxomyzlscfjp.supabase.co','https://srxwrfzdkyibbnjtxezk.supabase.co',url+':5443'])assert.throws(()=>build({url:target,key,out}));
 assert.throws(()=>build({url,key:'sb_secret_not_public',out}));
 assert.throws(()=>build({url,key,out:'dist'}));
 const before=fs.readFileSync('dist/app.js');assert(build({url,key,out})>20);
 for(const p of fs.readdirSync(out)){if(/\.(js|html)$/.test(p)){const s=fs.readFileSync(path.join(out,p),'utf8');assert(!s.includes('kfaolqnrqlypoyzkejlt'));assert(!s.includes('sb_publishable_uT_FeTqwfX8AhkUtgmo--Q_bemTQkwP'));}}
 assert.match(fs.readFileSync(path.join(out,'index.html'),'utf8'),/data-turnia-staging/);assert.match(fs.readFileSync(path.join(out,'index.html'),'utf8'),/noindex,nofollow/);assert.match(fs.readFileSync(path.join(out,'robots.txt'),'utf8'),/Disallow: \//);
 const entry=fs.readFileSync(path.join(out,'index.html'),'utf8');
 assert.match(entry,/href="demo.html"[^>]+rel="noopener noreferrer"/);
 const demo=fs.readFileSync(path.join(out,'demo.html'),'utf8');
 assert.match(demo,/connect-src 'none'/);
 assert(!demo.includes(key)&&!demo.includes(url)&&!demo.includes('href="demo.html"'));
 assert(!fs.readFileSync('dist/index.html','utf8').includes('href="demo.html"'));
 assert.deepEqual(fs.readFileSync('dist/app.js'),before);assert.throws(()=>build({url,key,out}));
 console.log('PASS staging build: distinct project, public-only key, all assets isolated, source unchanged, no overwrite');
}finally{fs.rmSync(dir,{recursive:true,force:true});}

const {review,controls,fingerprint}=require('../scripts/verify-pilot.cjs');
const record={scope:'internal',fingerprint,live:require('../docs/release-20261209/candidate-20261215.json').live,payments:false,
 checks:Object.fromEntries(controls('internal').map(k=>[k,{passed:true,evidence:'synthetic'}]))};
assert.deepEqual(review(record,'internal'),[]);
assert.deepEqual(review(record,'public'),['candidate']);
assert.deepEqual(review({...record,payments:true},'internal'),['candidate']);
assert.deepEqual(review({...record,fingerprint:'different'},'internal'),['candidate']);
assert.deepEqual(review({...record,live:'other'},'internal'),['candidate']);
assert.deepEqual(review(record,'unknown'),['scope']);
record.scope='public';
assert(review(record,'public').includes('consent'));
record.scope='internal';
record.checks.backup.passed=false;record.checks.devices.evidence=' ';delete record.checks.authorization;
assert.deepEqual(review(record,'internal'),['backup','devices','authorization']);
console.log('PASS offline release controls: distinct scopes, candidate and baseline, missing evidence, authorization, disabled payments.');

// Hosted guide is restricted to the synthetic pilot. It cannot talk to a database or collect credentials.
{
 const {JSDOM}=require('jsdom');
 const dir=fs.mkdtempSync(path.join(os.tmpdir(),'turnia-phone-')),out=path.join(dir,'test');
 try{
  const target='https://zxsdbmgrmhjfzindrgzi.supabase.co';
  build({url:target,key,out});
  const html=fs.readFileSync(path.join(out,'piloto.html'),'utf8');
  const js=fs.readFileSync(path.join(out,'piloto.js'),'utf8');
  const entry=fs.readFileSync(path.join(out,'index.html'),'utf8');
  const href=entry.match(/href="(piloto\.html#c=[a-f0-9-]{36})"/)[1];
  const manifest=JSON.parse(fs.readFileSync(path.join(out,'staging-manifest.json')));
  for(const f of manifest.files)assert.equal(require('node:crypto').createHash('sha256').update(fs.readFileSync(path.join(out,f.path))).digest('hex'),f.sha256);
  assert(!html.includes(key)&&!js.includes(key)&&!html.includes(target)&&!js.includes(target));
  assert(!/fetch\(|XMLHttpRequest|sendBeacon|localStorage/.test(js));
  assert(!fs.existsSync('dist/piloto.html'));
  const w=new JSDOM(html,{url:'https://pilot.test/'+href,runScripts:'outside-only'}).window;
  w.eval(fs.readFileSync('dist/vendor/qrcode.js','utf8'));w.eval(js);
  const d=w.document;
  assert.equal(d.querySelectorAll('article').length,4);
  assert.equal(d.getElementById('menu').href,'https://pilot.test/carta.html?c='+href.split('=')[1]);
  assert(d.querySelector('#qr svg'));assert(!d.querySelector('form,input[type=password]'));
  d.getElementById('choice-0-ok').click();d.getElementById('choice-1-fail').click();
  assert.equal(d.getElementById('progress').value,2);
  assert.match(d.getElementById('report').textContent,/Fallos · 1/);
  w.confirm=()=>true;d.getElementById('reset').click();
  assert.equal(d.getElementById('progress').value,0);
  w.close();
  const invalid=new JSDOM(html,{url:'https://pilot.test/piloto.html#c=https://example.test/',runScripts:'outside-only'}).window;
  invalid.eval(js);assert(invalid.document.getElementById('menu').hidden);invalid.close();
  console.log('PASS mobile guide, isolated build, on-device results, QR origin and reset');
 }finally{fs.rmSync(dir,{recursive:true,force:true});}
}
