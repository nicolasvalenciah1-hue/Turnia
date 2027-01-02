'use strict';
// Only public catalog text. Never send guest data to a translator or store it.
(()=>{
 const words=new Map([
 ['pollo','chicken','frango'],['carne','meat','carne'],['carne de vacuno','beef','carne bovina'],['vacuno','beef','carne bovina'],
 ['cerdo','pork','porco'],['cordero','lamb','cordeiro'],['pavo','turkey','peru'],['pescado','fish','peixe'],
 ['salmón','salmon','salmão'],['atún','tuna','atum'],['camarones','shrimp','camarão'],['mariscos','seafood','frutos do mar'],
 ['ostiones','scallops','vieiras'],['pulpo','octopus','polvo'],['reineta','southern ray’s bream','reineta'],
 ['ensalada','salad','salada'],['ensalada verde','green salad','salada verde'],['ensalada mixta','mixed salad','salada mista'],
 ['sopa','soup','sopa'],['papas','potatoes','batatas'],['papas fritas','fries','batata frita'],['puré de papas','mashed potatoes','purê de batatas'],
 ['arroz','rice','arroz'],['arroz blanco','white rice','arroz branco'],['pan','bread','pão'],['pan de ajo','garlic bread','pão de alho'],
 ['ajo','garlic','alho'],['cebolla','onion','cebola'],['tomate','tomato','tomate'],['tomates','tomatoes','tomates'],
 ['palta','avocado','abacate'],['lechuga','lettuce','alface'],['champiñones','mushrooms','cogumelos'],['verduras','vegetables','legumes'],
 ['verduras salteadas','sautéed vegetables','legumes salteados'],['espinaca','spinach','espinafre'],['queso','cheese','queijo'],
 ['queso parmesano','Parmesan cheese','queijo parmesão'],['jamón','ham','presunto'],['tocino','bacon','bacon'],['huevo','egg','ovo'],
 ['huevos','eggs','ovos'],['aceite de oliva','olive oil','azeite de oliva'],['mantequilla','butter','manteiga'],['crema','cream','creme de leite'],
 ['salsa de tomate','tomato sauce','molho de tomate'],['salsa blanca','white sauce','molho branco'],['salsa de champiñones','mushroom sauce','molho de cogumelos'],
 ['albahaca','basil','manjericão'],['cilantro','cilantro','coentro'],['perejil','parsley','salsinha'],['orégano','oregano','orégano'],
 ['limón','lemon','limão'],['naranja','orange','laranja'],['frutilla','strawberry','morango'],['piña','pineapple','abacaxi'],
 ['café','coffee','café'],['té','tea','chá'],['leche','milk','leite'],['agua','water','água'],['agua sin gas','still water','água sem gás'],
 ['agua con gas','sparkling water','água com gás'],['jugo de naranja','orange juice','suco de laranja'],['limonada','lemonade','limonada'],
 ['cerveza','beer','cerveja'],['vino tinto','red wine','vinho tinto'],['vino blanco','white wine','vinho branco'],
 ['postres','desserts','sobremesas'],['helado','ice cream','sorvete'],['helado de vainilla','vanilla ice cream','sorvete de baunilha'],
 ['chocolate','chocolate','chocolate'],['entradas','starters','entradas'],['platos principales','main courses','pratos principais'],
 ['bebidas','drinks','bebidas'],['bebestibles','drinks','bebidas'],['ensaladas','salads','saladas'],['hamburguesa','burger','hambúrguer'],
 ['hamburguesas','burgers','hambúrgueres'],['pizzas','pizzas','pizzas'],['pizza','pizza','pizza'],['pastas','pasta','massas'],
 ['menú del día','daily menu','menu do dia'],['plato del día','dish of the day','prato do dia'],['desayunos','breakfast','café da manhã'],
 ['pollo a la plancha','grilled chicken','frango grelhado'],['salmón a la plancha','grilled salmon','salmão grelhado'],
 ['pollo al horno','roast chicken','frango assado'],['pollo a la parrilla','grilled chicken','frango na brasa'],
 ['con','with','com'],['y','and','e'],['o','or','ou'],['sin','without','sem']
 ].map(([es,en,pt])=>[es,{en,pt}]));
 function glossary(source,lang){
  const parts=source.toLowerCase().split(/(\s+(?:con|y|o|sin)\s+|\s*[,·+]\s*)/);
  const out=parts.map((part,i)=>i%2&&/[,·+]/.test(part)?part:words.get(part.trim())?.[lang]);
  if(out.some(x=>!x))return;
  return out.map((v,i)=>i%2&&!/[,·+]/.test(v)?' '+v+' ':v).join('').replace(/^./u,c=>c.toUpperCase());
 }
 const cache={en:new Map(),pt:new Map()};
 let generation=0;
 const get=(key,lang)=>cache[lang]?.get(key);
 async function translate(keys,lang,notify){
  const id=++generation;
  if(!cache[lang])return;
  const missing=[];
  for(const s of new Set(keys)){
   if(!s||typeof s!=='string'||window.TurniaPhrases?.has(s)||window.TurniaProperNames?.has(s)||get(s,lang))continue;
   const translated=glossary(s,lang);
   if(translated)cache[lang].set(s,translated);
   else if(s.length<=1200)missing.push(s);
  }
  notify(false);
  if(!missing.length||!window.Translator?.create)return;
  let engine;
  try{
   const opts={sourceLanguage:'es',targetLanguage:lang};
   if(await window.Translator.availability(opts)==='unavailable'||id!==generation)return;
   notify(true);
   engine=await window.Translator.create(opts);
   for(const s of missing){
    if(id!==generation)break;
    const result=(await engine.translate(s)).trim();
    if(result&&result.length<=4000&&id===generation)cache[lang].set(s,result);
   }
  }catch{/* Keep the complete Spanish source if the local model is unavailable. */}
  finally{engine?.destroy?.();if(id===generation)notify(false);}
 }
 window.TurniaAuto={get,translate};
})();
