'use strict';
(() => {
 const imageBase='https://kfaolqnrqlypoyzkejlt.supabase.co/storage/v1/object/public/turnia-menu-images/';
 const escape=value=>String(value??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
 const imageURL=value=>typeof value==='string'&&value.startsWith(imageBase)&&/^[a-f0-9-]{36}\/[a-f0-9-]{36}\.(jpg|png|webp)$/.test(value.slice(imageBase.length))?value:'';
 const money=n=>new Intl.NumberFormat('es-CL',{style:'currency',currency:'CLP',maximumFractionDigits:0}).format(n);
 const text=key=>window.TurniaLang?.text(key)??key;
 const phrase=key=>window.TurniaLang?.phrase(key)??key;
 const blank=name=>({name:name||'',intro:'',footer:'',accent:'#167566',logo:'',categories:[]});
 function render(root,doc,{search='',category='',availableOnly=false}={}){
  const color=/^#[a-f0-9]{6}$/i.test(doc.accent)?doc.accent:'#167566';root.style.setProperty('--menu-accent',color);
  const normalized=s=>String(s).normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLocaleLowerCase('es');
  const term=normalized(search.trim());
  const cats=(doc.categories||[]).filter(c=>c.visible!==false&&(!category||c.id===category));
  const dish=(i,grouped=false)=>{
   const img=imageURL(i.image),heading=grouped?'h4':'h3';
   return `<article class="menu-dish ${i.available?'':'menu-sold-out'}"><div class="menu-dish-copy"><div class="menu-dish-heading"><${heading}>${escape(phrase(i.name))}</${heading}><strong>${escape(money(i.price))}</strong></div>${i.description?`<p>${escape(phrase(i.description))}</p>`:''}${!i.available?`<span class="menu-unavailable">${escape(text('Agotado por hoy'))}</span>`:''}</div>${img?`<img src="${escape(img)}" alt="${escape(phrase(i.name))}" loading="lazy" decoding="async" referrerpolicy="no-referrer">`:''}</article>`;
  };
  const blocks=cats.map(c=>{
   const subs=c.subcategories||[];
   const matches=i=>{
    if(!term)return true;
    const fields=[c.name,i.name,i.description||'',subs.find(s=>s.id===i.subcategory_id)?.name||''];
    return normalized(fields.join(' ')).includes(term)||normalized(fields.map(phrase).join(' ')).includes(term);
   };
   const items=(c.items||[]).filter(i=>i.visible!==false&&(!availableOnly||i.available===true)&&matches(i));
   if(!items.length)return '';
   const ungrouped=items.filter(i=>!subs.some(s=>s.id===i.subcategory_id));
   const groups=subs.map(s=>{
    const products=items.filter(i=>i.subcategory_id===s.id);
    return products.length?`<section class="menu-subcategory"><h3>${escape(phrase(s.name))}</h3><div class="menu-dishes">${products.map(i=>dish(i,true)).join('')}</div></section>`:'';
   }).join('');
   return `<section class="menu-category"><div class="menu-category-heading"><h2>${escape(phrase(c.name))}</h2><span>${items.length} ${escape(text(items.length===1?'opción':'opciones'))}</span></div>`+
    (ungrouped.length?'<div class="menu-dishes">'+ungrouped.map(i=>dish(i)).join('')+'</div>':'')+groups+'</section>';
  }).join('');
  root.innerHTML=blocks||'<p class="menu-empty">'+escape(text(search||category||availableOnly?'No encontramos productos con ese filtro.':'La carta aún no tiene productos para mostrar.'))+'</p>';
  root.querySelectorAll('img').forEach(img=>img.addEventListener('error',()=>img.remove(),{once:true}));
 }
 function header(root,doc){
  root.style.setProperty('--menu-accent',/^#[a-f0-9]{6}$/i.test(doc.accent)?doc.accent:'#167566');
  const logo=imageURL(doc.logo);
  root.innerHTML=`<div class="menu-brand-mark">${logo?`<img src="${escape(logo)}" alt="Logo de ${escape(doc.name)}" referrerpolicy="no-referrer">`:'<span aria-hidden="true">✦</span>'}</div><p class="menu-eyebrow">${escape(text('A LA MESA'))}</p><h1>${escape(doc.name)}</h1>${doc.intro?`<p class="menu-intro">${escape(phrase(doc.intro))}</p>`:''}<span class="menu-currency">${escape(text('Precios en pesos chilenos'))}</span>`;
  root.querySelector('img')?.addEventListener('error',e=>e.target.remove(),{once:true});
 }
 const reviewURL=value=>{
  const url=typeof value==='string'?value.trim():'';
  return url.length<=512&&/^https:\/(?:\/(?:g\.page\/(?:r\/)?[A-Za-z0-9_-]+\/review\/?|search\.google\.com\/local\/writereview\?placeid=[A-Za-z0-9_-]+|maps\.app\.goo\.gl\/[A-Za-z0-9_-]+|(?:www\.)?google\.com\/maps\/place\/[^\s?#]+))(?:[?&][A-Za-z0-9._%=&+-]+)?$/.test(url)?url:'';
 };
 window.TurniaMenu={reviewURL,escape,imageURL,imageBase,money,blank,render,header};
})();
