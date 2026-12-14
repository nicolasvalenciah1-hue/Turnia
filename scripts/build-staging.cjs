'use strict';
// Builds disposable staging assets; never modifies dist or contacts a server.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const production='kfaolqnrqlypoyzkejlt';
const productionKey='sb_publishable_uT_FeTqwfX8AhkUtgmo--Q_bemTQkwP';
function build({url,key,out}){
 const u=new URL(url);
 if(u.protocol!=='https:'||!/^([a-z0-9]{20})\.supabase\.co$/.test(u.hostname)||u.username||u.password||u.search||u.hash||u.pathname!=='/'||u.hostname.startsWith(production+'.'))throw Error('Use a distinct staging Supabase project HTTPS origin');
 if(!/^sb_publishable_[A-Za-z0-9_-]+$/.test(key)||key===productionKey)throw Error('Use a staging publishable key; never a secret or service-role key');
 const target=path.resolve(out),source=path.resolve('dist');
 if(target===source||target.startsWith(source+path.sep)||source.startsWith(target+path.sep)||fs.existsSync(target))throw Error('Output must be a new directory outside dist');
 fs.mkdirSync(target,{recursive:true});const files=[];
 function copy(dir,relative=''){
  for(const e of fs.readdirSync(dir,{withFileTypes:true})){
   if(e.isSymbolicLink())throw Error('Symlinks are not permitted');
   const name=path.join(relative,e.name),dest=path.join(target,name);
   if(e.isDirectory()){fs.mkdirSync(dest);copy(path.join(dir,e.name),name);continue;}
   let bytes=fs.readFileSync(path.join(dir,e.name));
   if(/\.(js|html|css|json|webmanifest|svg|txt)$/.test(name)){
    let text=bytes.toString().replaceAll(productionKey,key).replaceAll(production,u.hostname.split('.')[0]);
    if(name==='index.html'){
      const entry='<div class="auth-signup-entry">';
      if(!text.includes(entry)) throw Error('Missing demo entry point');
      text=text.replace(entry,'<p><a href="demo.html" class="signup-link" target="_blank" rel="noopener noreferrer">Explorar Turnia sin cuenta ↗</a><br><small>Demostración con datos ficticios. Sin envíos ni cobros.</small></p>'+entry);
    }
    if(/\.html$/.test(name)){text=text.replace('</head>','<meta name="robots" content="noindex,nofollow"></head>').replace(/<body([^>]*)>/i,'<body$1><div data-turnia-staging role="note" style="padding:10px;text-align:center;background:#fff4ce;color:#493500;font:14px system-ui">TURNIA · Entorno de pruebas · Usa solo datos ficticios</div>');}
    if(text.includes(production)||text.includes(productionKey))throw Error('Production reference remains: '+name);
    bytes=Buffer.from(text);
   }
   fs.writeFileSync(dest,bytes);files.push({path:name,sha256:crypto.createHash('sha256').update(bytes).digest('hex')});
  }
 }
 copy(source);
 // Generate from the unmodified client, outside the authenticated application.
 const exhibit=require('./presentacion/build.cjs')();
 fs.writeFileSync(path.join(target,'demo.html'),exhibit,{flag:'wx'});
 files.push({path:'demo.html',sha256:crypto.createHash('sha256').update(exhibit).digest('hex')});
 fs.writeFileSync(path.join(target,'robots.txt'),'User-agent: *\nDisallow: /\n');
 fs.writeFileSync(path.join(target,'staging-manifest.json'),JSON.stringify({environment:'staging',supabaseOrigin:u.origin,generatedAt:new Date().toISOString(),files},null,2));
 return files.length;
}
if(require.main===module){try{console.log('Staging files: '+build({url:process.env.TURNIA_STAGING_URL,key:process.env.TURNIA_STAGING_PUBLISHABLE_KEY,out:process.env.TURNIA_STAGING_OUTPUT||'.staging-dist'}));}catch(e){console.error(e.message);process.exitCode=1;}}
module.exports={build};
