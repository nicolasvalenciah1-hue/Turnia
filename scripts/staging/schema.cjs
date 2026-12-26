'use strict';
// Produce SQL only. This helper has no database connection or deployment capability.
const fs=require('node:fs'),path=require('node:path');
const production='kfaolqnrqlypoyzkejlt',previous='nyqbftnnbdqiiipvkixo';
function stagingOrigin(url){
 const origin=new URL(url);
 const ref=origin.hostname.split('.')[0];
 if(!/^[a-z0-9]{20}$/.test(ref)||origin.origin!=='https://'+ref+'.supabase.co'||origin.pathname!=='/'||
    origin.username||origin.password||origin.search||origin.hash||ref===production||ref===previous||ref==='ugcmnzhgxxomyzlscfjp'||ref==='srxwrfzdkyibbnjtxezk')
   throw Error('Se necesita un proyecto aislado distinto del productivo y de los temporales cerrados.');
 return origin;
}
function buildSchema(url){
 const ref=stagingOrigin(url).hostname.split('.')[0];
 const template=fs.readFileSync(path.join(__dirname,'schema-baseline.sql'),'utf8');
 const old=previous+'[.]supabase[.]co/storage/v1/object/public/turnia-menu-images/';
 if(template.split(old).length!==2||template.includes(production))throw Error('Revisar el validador de imágenes antes de preparar SQL.');
 const result=template.replace(previous,ref);
 if(result.includes(previous))throw Error('El esquema aún apunta al proyecto temporal cerrado.');
 return result;
}
if(require.main===module){
 try{process.stdout.write(buildSchema(process.env.TURNIA_STAGING_URL));}
 catch{console.error('No se generó SQL. Revisa el proyecto de pruebas y la plantilla.');process.exitCode=1;}
}
module.exports={buildSchema,stagingOrigin};
