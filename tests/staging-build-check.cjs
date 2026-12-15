const {build}=require('../scripts/build-staging.cjs'),assert=require('node:assert/strict'),fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const dir=fs.mkdtempSync(path.join(os.tmpdir(),'turnia-build-')),out=path.join(dir,'assets'),url='https://abcdefghijklmnopqrst.supabase.co',key='sb_publishable_synthetic_test_only';
try{
 assert.throws(()=>build({url:'https://kfaolqnrqlypoyzkejlt.supabase.co',key,out}));
 for(const target of ['https://nyqbftnnbdqiiipvkixo.supabase.co',url+':5443'])assert.throws(()=>build({url:target,key,out}));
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
