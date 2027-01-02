const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const read=file=>fs.readFileSync('dist/'+file,'utf8');
const tick=()=>new Promise(r=>setTimeout(r,20));
(async()=>{
 const code='11111111-1111-4111-8111-111111111111';
 const dom=new JSDOM(read('carta.html'),{url:'https://turnia.test/carta.html?c='+code,runScripts:'outside-only'});
 const w=dom.window,d=w.document,$=id=>d.getElementById(id),calls=[];
 const data={name:'Trattoria',intro:'Cocina italiana en Copiapó.',categories:[
  {id:'food',name:'Guarniciones',items:[{id:'potatoes',name:'Papas fritas',price:4200,available:true},{id:'rice',name:'Arroz a las finas hierbas',price:4900,available:false}]},
  {id:'drinks',name:'Barra · Vinos',items:[{id:'wine',name:'Las Mulas',price:13200,description:'Sauvignon Blanc',available:true}]}
 ]};
 const url='https://turnia.test/aviso-club.html';
 const notice={purpose:'club',code,restaurant:data.name,url,version:'club-1',text:'Acepto que Trattoria guarde los datos que elijo compartir para mi inscripción en su club. No me suscribe a correos promocionales.'};
 w.fetch=async(endpoint,options)=>{
  const name=endpoint.split('/').pop();calls.push(name);
  const value={turnia_public_menu:data,turnia_menu_feedback_info:{review_url:null},turnia_menu_club_config:{notice,privacy_url:url,consent_version:'club-1',captcha_site_key:'test'},turnia_booking_link_for_menu:code}[name]??null;
  return {ok:true,json:async()=>value};
 };
 for(const f of ['menu-phrases','menu-auto','menu-language','menu-common','marketing-guest','menu-feedback','carta'])w.eval(read(f+'.js'));
 await tick();
 const change=lang=>{$('menuLanguage').value=lang;$('menuLanguage').dispatchEvent(new w.Event('change'));};
 const names=()=>Array.from(d.querySelectorAll('.menu-dish h3'),el=>el.textContent);
 const price=d.querySelector('.menu-dish strong').textContent,fetches=calls.length;
 assert.equal(d.documentElement.lang,'es-CL');assert.deepEqual(names(),['Papas fritas','Arroz a las finas hierbas']);
 $('marketingName').value='Guest';change('en');
 assert.equal(d.documentElement.lang,'en');assert.equal(names()[0],'French fries');assert.equal(d.querySelector('.menu-dish strong').textContent,price);
 assert.equal($('marketingName').value,'Guest');assert(!$('marketingConsent').checked);assert.match($('marketingConsentText').textContent,/I agree/);assert.match($('marketingSkip').textContent,/View menu/);
 assert.equal($('menuLanguageNote').hidden,true);
 assert.equal(d.querySelector('.menu-unavailable').textContent,'Sold out today');
 for(const word of ['fries','papas']){$('menuSearch').value=word;$('menuSearch').dispatchEvent(new w.Event('input'));assert.equal(names().length,1);}
 d.querySelector('[data-section=bar]').click();change('pt');assert.equal(d.documentElement.lang,'pt-BR');assert.deepEqual(names(),['Las Mulas']);assert.equal(d.querySelector('.menu-category-heading h2').textContent,'Vinhos');assert.equal($('menuSearchLabel').textContent,'Buscar bebidas');
 assert.equal(calls.length,fetches,'Language switches never send form data or fetch a new menu');
 d.querySelector('[data-section=food]').click();assert.equal(names()[0],'Batata frita');change('es');assert.equal(names()[0],'Papas fritas');
 data.categories[0].items[0].description='Nueva receta <img src=x onerror=alert(1)>';change('en');$('menuRefresh').click();await tick();assert(!$('menuLanguageNote').hidden);assert(!d.querySelector('.menu-dish img'));assert.match(d.querySelector('.menu-dish').textContent,/Nueva receta/);
 assert.equal($('menuBookingAnchor').getAttribute('href'),'reservar.html?c='+code+'&lang=en');
 data.categories[0].items[0].description='Pollo con arroz y tomate';
 $('menuRefresh').click();await tick();assert.match(d.querySelector('.menu-dish').textContent,/Chicken with rice and tomato/);
 change('pt');assert.match(d.querySelector('.menu-dish').textContent,/Frango com arroz e tomate/);
 change('es');assert.match(d.querySelector('.menu-dish').textContent,/Pollo con arroz y tomate/);
 const translated=[];
 w.Translator={availability:async()=>'available',create:async()=>({translate:async s=>{translated.push(s);return 'New recipe';}})};
 data.categories[0].items[0].description='Receta especial de primavera';$('menuRefresh').click();await tick();change('en');await tick();
 assert.deepEqual(translated,['Receta especial de primavera']);assert.match(d.querySelector('.menu-dish').textContent,/New recipe/);
 dom.window.close();console.log('PASS menu language switching, search, consent, prices and Spanish fallback');
})().catch(e=>{console.error(e);process.exitCode=1});
