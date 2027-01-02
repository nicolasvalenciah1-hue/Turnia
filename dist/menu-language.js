'use strict';
(()=>{
 const translations={
  'Carta digital':['Digital menu','Cardápio digital'],
  'Carta':['Menu','Cardápio'],
  'A LA MESA':['AT THE TABLE','À MESA'],
  'Precios en pesos chilenos':['Prices in Chilean pesos (CLP)','Preços em pesos chilenos (CLP)'],
  'Solicitar una reserva':['Request a reservation','Solicitar uma reserva'],
  'Sección':['Section','Seção'],
  'Comida':['Food','Comida'],
  'Barra':['Drinks','Bebidas'],
  'Buscar en la carta':['Search the menu','Buscar no cardápio'],
  'Buscar en comida':['Search food','Buscar na comida'],
  'Buscar en la barra':['Search drinks','Buscar bebidas'],
  '¿Qué te gustaría probar?':['Search the menu','Buscar no cardápio'],
  'Actualizar':['Refresh','Atualizar'],
  'Solo disponibles':['Available only','Só disponíveis'],
  'Limpiar filtros':['Clear filters','Limpar filtros'],
  'Categorías de la carta':['Menu categories','Categorias do cardápio'],
  'Toda la carta':['Full menu','Cardápio completo'],
  'producto':['item','item'],'productos':['items','itens'],
  'opción':['option','opção'],'opciones':['options','opções'],
  'Agotado por hoy':['Sold out today','Esgotado hoje'],
  'No encontramos productos con ese filtro.':['No items match this filter.','Nenhum item encontrado com esse filtro.'],
  'La carta aún no tiene productos para mostrar.':['There are no items on this menu yet.','O cardápio ainda não tem itens.'],
  'Si tienes alergias o restricciones alimentarias, consulta al equipo antes de pedir.':['If you have allergies or dietary restrictions, please ask our staff before ordering.','Se você tem alergias ou restrições alimentares, fale com a equipe antes de pedir.'],
  'Una buena elección empieza aquí.':['A good choice starts here.','Uma boa escolha começa aqui.'],
  'Cada turno cuenta':['Every shift counts','Cada turno conta'],
  'BUENOS MOMENTOS, BUENA MESA.':['GOOD TIMES, GOOD FOOD.','BONS MOMENTOS, BOA MESA.'],
  'carta con':['menu by','cardápio por'],
  'Volver a cargar':['Reload','Recarregar'],
  'Actualizando la carta…':['Refreshing the menu…','Atualizando o cardápio…'],
  'Esta carta no está disponible en este momento. Consulta al equipo del restaurante.':['This menu is currently unavailable. Please ask the restaurant staff.','Este cardápio está indisponível no momento. Consulte a equipe do restaurante.'],
  'El enlace de esta carta no es válido. Escanea nuevamente el QR del restaurante.':['This menu link is invalid. Scan the restaurant’s QR code again.','O link do cardápio é inválido. Escaneie novamente o QR do restaurante.'],
  'No pudimos actualizar la carta. Revisa tu conexión y vuelve a intentarlo.':['We couldn’t refresh the menu. Check your connection and try again.','Não foi possível atualizar o cardápio. Verifique a conexão e tente novamente.'],
  'Algunos textos están en español.':['Some content is shown in Spanish.','Alguns textos estão em espanhol.'],
  'Buzón privado':['Private feedback','Mensagem privada'],
  'Cerrar buzón':['Close feedback','Fechar mensagem'],
  'Deja tu reseña en Google':['Review us on Google','Avalie no Google'],
  '¿Qué quieres compartir?':['What would you like to share?','O que você quer compartilhar?'],
  'Sugerencia':['Suggestion','Sugestão'],
  'Agradecimiento':['Thank you','Agradecimento'],
  'Tu mensaje':['Your message','Sua mensagem'],
  'Cuéntanos cómo fue tu visita.':['Tell us about your visit.','Conte como foi sua visita.'],
  'Solo el propietario del local podrá leerlo en Turnia. No incluyas datos personales.':['Only the owner can read it in Turnia. Please leave out personal details.','Só o proprietário pode ler a mensagem no Turnia. Não inclua dados pessoais.'],
  'Enviar mensaje':['Send message','Enviar mensagem'],
  'Enviando…':['Sending…','Enviando…'],
  'Opinión sobre tu visita':['Visit feedback','Opinião sobre sua visita'],
  'Escribe un mensaje antes de enviarlo.':['Write a message before sending.','Escreva uma mensagem antes de enviar.'],
  'Gracias. Tu mensaje llegó al propietario del local.':['Thank you. Your message reached the owner.','Obrigado. Sua mensagem chegou ao proprietário.'],
  'No pudimos confirmar el envío. Vuelve a intentarlo en un minuto.':['We couldn’t confirm delivery. Try again in a minute.','Não foi possível confirmar o envio. Tente novamente em um minuto.'],
  'Ver carta sin registrarme':['View menu without signing up','Ver cardápio sem cadastro'],
  'Continuar viendo la carta':['Continue to the menu','Continuar no cardápio'],
  'Acceder al club':['Join the club','Acessar o clube'],
  'Es opcional. Deja tu nombre, tu correo o ambos.':['Optional. Enter your name, email or both.','É opcional. Informe seu nome, e-mail ou ambos.'],
  'Regístrate para recibir novedades y beneficios del restaurante.':['Sign up for updates and offers from the restaurant.','Cadastre-se para receber novidades e benefícios do restaurante.'],
  'Nombre':['Name','Nome'],
  'Correo electrónico':['Email','E-mail'],
  'Fecha de nacimiento (opcional)':['Birthday (optional)','Data de nascimento (opcional)'],
  'Solo día y mes, sin año.':['Day and month only.','Apenas dia e mês, sem o ano.'],
  'Día':['Day','Dia'],'Mes':['Month','Mês'],
  'Uso de tus datos':['How your data is used','Uso dos seus dados'],
  'Unirme al club':['Join the club','Entrar no clube'],
  'Escribe tu nombre o correo, o sigue sin registrarte.':['Enter a name or email, or continue without signing up.','Informe seu nome ou e-mail, ou continue sem cadastro.'],
  'Indica tu nombre para unirte al club.':['Enter your name to join the club.','Informe seu nome para entrar no clube.'],
  'Ingresa un cumpleaños válido o deja ambos campos vacíos.':['Enter a valid birthday or leave both fields blank.','Informe uma data válida ou deixe os dois campos em branco.'],
  'Procesando solicitud…':['Processing…','Processando…'],
  'Intenta de nuevo en un minuto o sigue a la carta.':['Try again in a minute or continue to the menu.','Tente em um minuto ou continue no cardápio.'],
  'El aviso de privacidad cambió. Recarga la carta para revisarlo antes de inscribirte.':['The privacy notice changed. Reload the menu to read it before signing up.','O aviso de privacidade mudou. Recarregue o cardápio para lê-lo antes de se cadastrar.'],
  'Tu inscripción quedó registrada. Ya puedes ver la carta.':['You’ve joined the club. You can now view the menu.','Seu cadastro foi feito. Você já pode ver o cardápio.'],
  'Solicitud recibida. Si corresponde, recibirás un correo para confirmar. Si ya tienes un enlace vigente, puedes usarlo. Revisa también spam.':['Request received. If needed, you’ll get a confirmation email. You can use an existing valid link. Check your spam folder too.','Solicitação recebida. Se necessário, você receberá um e-mail de confirmação. Você pode usar um link ainda válido. Confira também a pasta de spam.'],
  'No pudimos procesar la solicitud. Intenta nuevamente o continúa viendo la carta.':['We couldn’t process your request. Try again or continue to the menu.','Não foi possível processar sua solicitação. Tente novamente ou continue no cardápio.'],
  'No pudimos completar la verificación.':['We couldn’t verify you.','Não foi possível verificar.'],
  'La verificación tardó demasiado.':['Verification took too long.','A verificação demorou muito.'],
  'La verificación venció. Vuelve a verificar para continuar.':['Verification expired. Try again to continue.','A verificação expirou. Tente novamente para continuar.'],
  'Se agotó el tiempo para verificar.':['Verification timed out.','O tempo de verificação acabou.'],
  'Este navegador no admite la verificación. Prueba con otro navegador.':['This browser does not support verification. Try another browser.','Este navegador não permite a verificação. Tente outro navegador.'],
  'No se pudo cargar la verificación. Revisa tu conexión.':['Could not load verification. Check your connection.','Não foi possível carregar a verificação. Verifique sua conexão.'],
  'Verificando…':['Verifying…','Verificando…'],
  'Reintentar verificación':['Retry verification','Tentar verificar novamente']
 };
 const selector=document.getElementById('menuLanguage');
 const initial=new URL(location.href).searchParams.get('lang');
 let locale=['en','pt'].includes(initial)?initial:'es';
 selector.value=locale;
 const text=key=>locale==='es'?key:translations[key]?.[locale==='en'?0:1]||key;
 const phrase=key=>window.TurniaPhrases?.get(key)?.[locale]||window.TurniaAuto?.get(key,locale)||key;
 const known=key=>!key||locale==='es'||!!window.TurniaPhrases?.has(key)||!!window.TurniaProperNames?.has(key)||!!window.TurniaAuto?.get(key,locale);
 const set=(node,key)=>{
  node.dataset.tr=key;
  node.textContent=text(key);
 };
 const localeName=()=>({es:'es-CL',en:'en',pt:'pt-BR'})[locale];
 function update(){
  document.documentElement.lang=localeName();
  document.querySelectorAll('[data-tr]').forEach(node=>set(node,node.dataset.tr));
  document.querySelectorAll('[data-tr-placeholder]').forEach(node=>node.placeholder=text(node.dataset.trPlaceholder));
  document.querySelectorAll('[data-tr-label]').forEach(node=>node.setAttribute('aria-label',text(node.dataset.trLabel)));
  const month=document.getElementById('marketingMonth');
  Array.from(month.options).forEach((opt,i)=>{
   opt.textContent=i?new Intl.DateTimeFormat(localeName(),{month:'long',timeZone:'UTC'}).format(Date.UTC(2020,i-1,1)):text('Mes');
  });
  window.dispatchEvent(new Event('turnia:language'));
 }
 window.TurniaLang={text,phrase,known,set,localeName,get locale(){return locale;}};
 selector.addEventListener('change',()=>{
  locale=['en','pt'].includes(selector.value)?selector.value:'es';
  const url=new URL(location.href);
  if(locale==='es')url.searchParams.delete('lang');else url.searchParams.set('lang',locale);
  history.replaceState(history.state,'',url);update();
 });
 if(locale!=='es')update();
})();
