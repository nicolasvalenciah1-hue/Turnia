// Build a disposable, local-only exhibit from the existing Turnia client.
const fs = require('node:fs'), path = require('node:path');
const read = name => fs.readFileSync(path.join(__dirname,'../../dist',name),'utf8');
const demo = name => fs.readFileSync(path.join(__dirname,name),'utf8');
const inline = source => '<script>'+source.replace(/<\/script/gi,'<\\/script')+'</script>';
const icon = name => 'data:image/svg+xml;base64,'+Buffer.from(read(name)).toString('base64');
const csp = "default-src 'none'; script-src 'unsafe-inline'; img-src data: blob:; style-src 'unsafe-inline'; connect-src 'none'; form-action 'none'; base-uri 'none'; object-src 'none'";
const guest = read('carta.html').split('<main class="menu-page">')[1].split('<footer')[0]
  .replace(/<p><a id="marketingPrivacy".*?<\/p>/,'<p>Solo datos ficticios. No enviamos correos ni guardamos datos al recargar.</p>')
  .replace('Unirme al club</button>','Simular inscripción</button>')
  .replaceAll(/autocomplete="[^"]+"/g,'autocomplete="off"');
function build(){
  const out = read('index.html')
    .replace('<head>','<head><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="'+csp+'"><meta name="robots" content="noindex,nofollow">')
    .replace(/<title>.*?<\/title>/,'<title>Turnia · Demostración privada</title>')
    .replace(/<link rel="manifest".*?>/,'')
    .replace(/<link rel="stylesheet" href="([^"?]+).*?>/g,(_,file)=>'<style>'+read(file)+'</style>')
    .replaceAll('icon.svg',icon('icon.svg')).replaceAll('mutavia-brand.svg',icon('mutavia-brand.svg'))
    .replace('</head>','<style>'+demo('presentacion.css')+'</style></head>')
    .replace('<div class="app-shell">','<div class="app-shell"><nav id="demoBar" aria-label="Recorrido de demostración"><span><b>DEMO</b> <span>Datos ficticios · Sin envíos ni cobros</span></span><button id="demoReset">Reiniciar</button><button id="demoNext">Siguiente</button></nav>')
    .replace('<noscript>',()=>'<dialog id="demoGuest" class="public-menu"><div class="demoGuestHead"><strong>Vista del cliente · Demo</strong><button id="demoBack">Volver al panel</button></div><div class="menu-page">'+guest+'</div></dialog><noscript>')
    .replace(/<script src="([^"?]+)[^"]*"><\/script>/g,(_,file)=>{
      if(file.startsWith('https:'))return '';
      if(['reservations-extras.js','reservations-operations.js','reservations-schedule.js','marketing-review.js','marketing-staff.js'].includes(file))return '';
      let src=read(file);
      if(file==='app.js'){
        src=src.replace(/const SUPABASE_URL[\s\S]*?let specialClosures/,()=>demo('local.js')+'\n'+demo('recorrido.js')+'\nlet specialClosures')
          .replace(/^if \('serviceWorker' in navigator\).*$/m,'')
          .replace('const emailedToken = new URL(location.href).searchParams.get(\'turnia_invite\');','const emailedToken = null;')
          .replace(/^const today = .*$/m,'const today = () => demoChile;')
          .replace('tab = name;','tab = name; demoStep(name);');
      }
      if(file==='menu-admin.js'){
        src=src.replace(/^  const publicURL=.*$/m,'  const publicURL=()=>window.demoMenuText();')
          .replace('C A R T A   D I G I T A L','T U R N I A   ·   D E M O')
          .replace('Escanea para ver la carta','Escanea el menú de ejemplo')
          .replaceAll('carta-turnia-qr.', 'demo-turnia-qr.')
          .replaceAll('turnia-tarjeta-mesa.png','demo-turnia-mesa.png')
          .replaceAll('la carta publicada','la carta de ejemplo')
          .replace(/  function imageControl.*$/m,"  function imageControl(){return '';}")
          .replace(/   <aside class="panel menu-share">[\s\S]*?<\/aside>/,()=>demo('share.html'))
          .replace(/   if\(publicURL\(\).*$/m,'   demoQR(root,doc);')
          .replace('Carta publicada. El QR ya muestra esta versión.','Vista del cliente actualizada solo en esta demo.')
          .replace('¿Publicar esta versión? Los clientes verán estos productos, precios y disponibilidad.','¿Actualizar la carta de demostración en este dispositivo?')
          .replace(/Sube JPG, PNG o WebP[^<]+/,'Los cambios de esta demostración duran hasta recargar la página.');
      }
      return inline(src.replaceAll('kfaolqnrqlypoyzkejlt.supabase.co','demo.invalid'));
    });
  if(/sb_publishable_|kfaolqnrqlypoyzkejlt|nyqbftnnbdqiiipvkixo|<script src=|serviceWorker\.register|\.supabase\.co|sb_secret_/.test(out)||!out.includes('function demoStep(')||!out.includes('const publicURL=()=>window.demoMenuText();')||!out.includes('data-demo-exports'))throw Error('Build isolation check failed');
  return out;
}
module.exports=build;
if(require.main===module){
  const target=path.resolve(process.argv[2]||'Turnia-Demo.html');
  if(target.startsWith(path.resolve(__dirname,'../../dist')+path.sep))throw Error('Do not write into dist');
  fs.writeFileSync(target,build());
}
