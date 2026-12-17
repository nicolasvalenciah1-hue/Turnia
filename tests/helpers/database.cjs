'use strict';
const {mkdtempSync,rmSync}=require('node:fs'),os=require('node:os'),path=require('node:path'),net=require('node:net'),{randomBytes}=require('node:crypto');
class NativeDatabase{
 constructor(){this.ready=this.start();}
 async start(){
  const {default:EmbeddedPostgres}=await import('embedded-postgres');
  this.dir=mkdtempSync(path.join(os.tmpdir(),'turnia-pg-'));
  const server=net.createServer();await new Promise(r=>server.listen(0,'127.0.0.1',r));const port=server.address().port;await new Promise(r=>server.close(r));
  this.instance=new EmbeddedPostgres({databaseDir:path.join(this.dir,'db'),user:'postgres',password:randomBytes(24).toString('hex'),port,persistent:true,autoRehydrateSymlinks:true,postgresFlags:['-h','127.0.0.1','-k',''],onLog:()=>{},onError:()=>{}});
  await this.instance.initialise();await this.instance.start();this.client=this.instance.getPgClient();await this.client.connect();
 }
 async exec(sql){await this.ready;return this.client.query(sql);}
 async query(sql,args){await this.ready;return this.client.query(sql,args?.map(v=>Array.isArray(v)?JSON.stringify(v):v));}
 async connection(){await this.ready;const c=this.instance.getPgClient();await c.connect();return c;}
 async close(){try{await this.ready;await this.client.end();await this.instance.stop();}finally{if(this.dir)rmSync(this.dir,{recursive:true,force:true});}}
}
module.exports={PGlite:process.env.TURNIA_TEST_DATABASE==='native'?NativeDatabase:require('@electric-sql/pglite').PGlite,NativeDatabase};
