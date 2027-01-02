'use strict';
(()=>{
 const select=document.getElementById('bookingLanguage');
 const dictionary=new Map([
 ['Elegir por mí','Choose for me','Escolher por mim'],
 ['O toca el número de una mesa en el plano.','Or tap a table number on the map.','Ou toque no número de uma mesa no mapa.'],
 ['Disponible','Available','Disponível'],['No disponible','Unavailable','Indisponível'],
 ['Cambiar mesa','Change table','Alterar mesa'],['Tus datos','Your details','Seus dados'],
 ['Mesa elegida','Selected table','Mesa escolhida'],['Mesa ','Table ','Mesa '],
 ['Cambiar horario','Change time','Alterar horário'],
 ['Fecha y personas','Date and party size','Data e pessoas'],
 ['No hay mesas para este horario. Elige otro.','No tables available. Choose another time.','Não há mesas disponíveis. Escolha outro horário.'],
 ['Turnia · Solicitar reserva','Turnia · Request a reservation','Turnia · Solicitar reserva'],
 ['TURNIA RESERVAS','TURNIA RESERVATIONS','TURNIA RESERVAS'],
 ['Solicita tu reserva','Request a reservation','Solicite sua reserva'],
 ['La solicitud no garantiza disponibilidad hasta que el restaurante confirme.','Your reservation is pending until the restaurant confirms it.','Aguarde a confirmação do restaurante para garantir sua reserva.'],
 ['Simulación · Horarios de ejemplo','Demo · Sample times','Simulação · Horários de exemplo'],
 ['No se envían datos ni se aparta una mesa.','No data is sent and no table is held.','Nenhum dado é enviado e nenhuma mesa é reservada.'],
 ['Volver a la reserva real','Back to live reservations','Voltar à reserva real'],
 ['Consultando disponibilidad del servicio…','Checking availability…','Consultando disponibilidade…'],
 ['Volver a intentar','Try again','Tentar novamente'],
 ['Probar una reserva de ejemplo','Try a sample booking','Simular uma reserva'],
 ['Guarda este enlace para revisar la respuesta del restaurante. No lo compartas públicamente.','Save this link to check the restaurant’s response. Keep it private.','Guarde este link para conferir a resposta do restaurante. Não o compartilhe publicamente.'],
 ['Actualizar estado','Refresh status','Atualizar status'],
 ['Copiar enlace de seguimiento','Copy tracking link','Copiar link de acompanhamento'],
 ['Solicitar otra mesa','Request another table','Solicitar outra mesa'],
 ['Ver carta digital y beneficios opcionales','View menu and optional offers','Ver cardápio e benefícios opcionais'],
 ['Fecha','Date','Data'],['Personas','Guests','Pessoas'],['Buscar horarios','Find times','Buscar horários'],
 ['Horario local de Santiago','Santiago local time','Horário local de Santiago'],
 ['Elige tu mesa','Choose your table','Escolha sua mesa'],
 ['Las mesas en gris están ocupadas o no tienen suficientes plazas.','Gray tables are taken or too small for your party.','As mesas em cinza estão ocupadas ou não têm lugares suficientes.'],
 ['Nombre','Name','Nome'],['Teléfono (opcional)','Phone (optional)','Telefone (opcional)'],['Correo electrónico','Email','E-mail'],['(opcional)','(optional)','(opcional)'],
 ['Política de privacidad','Privacy policy','Política de privacidade'],['· Sin cobro por la solicitud.','· No booking fee.','· Sem taxa de reserva.'],
 ['Enviar solicitud','Send request','Enviar solicitação'],
 ['¿No recibiste el correo? Puedes solicitar otro después de 10 minutos, hasta dos reenvíos mientras tu solicitud siga vigente.','No email? After 10 minutes you can request another one, up to twice while your request is active.','Não recebeu o e-mail? Após 10 minutos, você pode pedir até dois reenvios enquanto a solicitação estiver ativa.'],
 ['Solicitar otro correo de verificación','Resend verification email','Reenviar e-mail de verificação'],
 ['Entrada','Entrance','Entrada'],['Barra','Bar','Bar'],['Cocina','Kitchen','Cozinha'],['Baños','Restrooms','Banheiros'],['Muro','Wall','Parede'],['Planta','Plant','Planta'],['Pilar','Pillar','Pilar'],['Ventana','Window','Janela'],['Caja','Cashier','Caixa'],['Salida','Exit','Saída'],['Escalera','Stairs','Escada'],
 ['Elementos del salón','Room features','Elementos do salão'],['Primer piso','Ground floor','Térreo'],
 [' plazas',' seats',' lugares'],[', no disponible',', unavailable',', indisponível'],[' pers.',' guests',' pess.'],
 ['Selecciona una mesa disponible.','Select an available table.','Selecione uma mesa disponível.'],
 ['Solicitud pendiente de confirmación','Awaiting confirmation','Aguardando confirmação'],
 ['Mesa confirmada','Table confirmed','Mesa confirmada'],['Solicitud rechazada','Request declined','Solicitação recusada'],
 ['Reserva cancelada','Reservation cancelled','Reserva cancelada'],['Solicitud vencida','Request expired','Solicitação expirada'],
 ['Mesa ocupada','Guests seated','Mesa ocupada'],['Reserva finalizada','Reservation completed','Reserva concluída'],['Inasistencia registrada','No-show recorded','Ausência registrada'],
 ['Enlace copiado.','Link copied.','Link copiado.'],['Copia el enlace desde la barra de direcciones del navegador.','Copy the link from the browser address bar.','Copie o link da barra de endereços do navegador.'],
 [' persona',' guest',' pessoa'],[' personas',' guests',' pessoas'],
 ['El restaurante recibió tu solicitud. Vuelve a consultar aquí antes de asistir.','The restaurant received your request. Check here again before you go.','O restaurante recebeu sua solicitação. Confira aqui antes de ir.'],
 ['Estado actualizado.','Status updated.','Status atualizado.'],['No se pudo consultar el estado. Revisa el enlace o vuelve a intentarlo.','Could not check status. Check the link or try again.','Não foi possível consultar o status. Confira o link ou tente novamente.'],
 ['Solicitud para ','Request for ','Solicitação para '],[' a las ',' at ',' às '],[' · Ejemplo sin reserva.',' · Example only. No booking made.',' · Exemplo sem reserva.'],
 ['. Falta la confirmación del restaurante.','. Awaiting restaurant confirmation.','. Aguardando confirmação do restaurante.'],
 ['Prueba de reserva','Sample reservation','Simulação de reserva'],['Simulación de reserva · Turnia','Sample reservation · Turnia','Simulação de reserva · Turnia'],['Simular solicitud','Simulate request','Simular solicitação'],
 ['Selecciona una mesa y guarda el enlace para comprobar la confirmación. No se enviará un correo.','Choose a table and save the link to check for confirmation. No email will be sent.','Escolha uma mesa e guarde o link para conferir a confirmação. Não será enviado e-mail.'],
 ['Volver a la carta','Back to the menu','Voltar ao cardápio'],
 ['Selecciona la fecha y el número de personas.','Choose a date and party size.','Escolha a data e o número de pessoas.'],
 ['No se pudo iniciar la simulación.','Unable to start the demo.','Não foi possível iniciar a simulação.'],
 ['Las solicitudes de reserva no están disponibles. Contacta directamente al restaurante.','Reservations are unavailable. Please contact the restaurant directly.','Reservas indisponíveis. Entre em contato com o restaurante.'],
 ['Busca horarios para la fecha y el número de personas seleccionados.','Find times for your chosen date and party size.','Busque horários para a data e o número de pessoas selecionados.'],
 ['Completa la verificación de seguridad.','Complete the security check.','Conclua a verificação de segurança.'],
 ['Buscando horarios…','Finding times…','Buscando horários…'],['No encontramos horarios para esa fecha. Prueba otro día.','No times available for this date. Try another day.','Nenhum horário disponível para esta data. Tente outro dia.'],
 ['. Elige un horario. La mesa aún no está confirmada.','. Choose a time. Your table is not yet confirmed.','. Escolha um horário. A mesa ainda não está confirmada.'],
 ['Elige un horario de ejemplo.','Choose a sample time.','Escolha um horário de exemplo.'],
 ['Elige un horario y completa tu solicitud.','Choose a time and complete your request.','Escolha um horário e conclua sua solicitação.'],
 ['No pudimos consultar los horarios. Intenta nuevamente.','Could not load times. Try again.','Não foi possível consultar os horários. Tente novamente.'],
 ['Completa los datos y la verificación de seguridad.','Fill in your details and complete the security check.','Preencha os dados e conclua a verificação de segurança.'],
 ['Vuelve a buscar horarios para comprobar tu selección.','Search again to check your selection.','Busque novamente para confirmar sua seleção.'],
 ['Simulación terminada. ','Demo complete. ','Simulação concluída. '],[' No se envió ninguna solicitud. Puedes probar otra fecha.',' No request was sent. You can try another date.',' Nenhuma solicitação foi enviada. Você pode testar outra data.'],
 ['Selecciona una mesa disponible en el plano.','Choose an available table on the map.','Escolha uma mesa disponível no mapa.'],
 ['Revisa el teléfono: debe tener entre 7 y 15 dígitos.','Enter a phone number with 7 to 15 digits.','Informe um telefone com 7 a 15 dígitos.'],
 ['Revisa el correo electrónico.','Check your email address.','Confira o endereço de e-mail.'],
 ['Ingresa tu nombre para enviar la solicitud.','Enter your name to send the request.','Informe seu nome para enviar a solicitação.'],
 ['Cambiaste los datos después del envío. Revisa tu correo y vuelve a buscar horarios antes de hacer otra solicitud.','Your details changed after submission. Check your email and search again before submitting another request.','Você alterou os dados após o envio. Confira seu e-mail e busque horários antes de fazer outra solicitação.'],
 ['Solicitud recibida para ','Request received for ','Solicitação recebida para '],[' el ',' on ',' em '],
 ['. Revisa tu correo y verifica la solicitud. Después, espera la confirmación del restaurante antes de asistir.','. Check your email to verify your request. Wait for confirmation from the restaurant before you go.','. Confira seu e-mail e verifique a solicitação. Aguarde a confirmação do restaurante antes de ir.'],
 ['El aviso de privacidad cambió. Recarga la página para leerlo antes de enviar una nueva solicitud.','Privacy notice updated. Reload and read it before submitting again.','O aviso de privacidade mudou. Recarregue a página e leia antes de enviar novamente.'],
 ['La verificación no se pudo validar. Vuelve a verificar y reintenta.','Verification failed. Verify again and retry.','A verificação falhou. Verifique novamente e tente de novo.'],
 ['La mesa ya no está disponible o cambió la configuración. Vuelve a buscar horarios.','The table is no longer available or settings changed. Search again.','A mesa ficou indisponível ou a configuração mudou. Busque horários novamente.'],
 ['No se pudo registrar la solicitud. Revisa tu correo si ya la enviaste y vuelve a buscar horarios. La reserva sigue sin confirmar.','Could not register your request. Check your email if already sent and search again. Your reservation is unconfirmed.','Não foi possível registrar a solicitação. Confira seu e-mail se já enviou e busque novamente. A reserva continua sem confirmação.'],
 ['No se pudo comprobar la recepción. Reintenta con los mismos datos.','Could not confirm receipt. Retry with the same details.','Não foi possível confirmar o recebimento. Tente novamente com os mesmos dados.'],
 ['No pudimos comprobar si llegó la solicitud. Revisa tu correo o reintenta con los mismos datos. La reserva sigue sin confirmar.','Receipt uncertain. Check your email or retry with the same details. Your reservation is unconfirmed.','Não foi possível confirmar o recebimento. Confira seu e-mail ou tente novamente com os mesmos dados. Sua reserva ainda não está confirmada.'],
 ['Si tu solicitud sigue vigente y cumple el plazo de reenvío, recibirás otro correo. Revisa también spam.','If your request is active and eligible, another email will arrive. Check spam too.','Se a solicitação estiver ativa e dentro do prazo, você receberá outro e-mail. Confira também o spam.'],
 ['No se pudo procesar el reenvío. Intenta nuevamente.','Could not resend. Please try again.','Não foi possível reenviar. Tente novamente.'],
 ['Verificando…','Verifying…','Verificando…'],['Reintentar verificación','Retry verification','Tentar novamente']
 ].map(([es,en,pt])=>[es,{en,pt}]));
 const valid=value=>['en','pt'].includes(value)?value:'es';
 let locale=valid(new URL(location.href).searchParams.get('lang'));
 const text=key=>dictionary.get(key)?.[locale]??key;
 const localeName=()=>({es:'es-CL',pt:'pt-BR',en:'en'})[locale];
 const bindings=new Map();
 function bind(node,source,attr='textContent'){
  if(!bindings.has(node))bindings.set(node,new Map());
  const paint=()=>{node[attr]=typeof source==='function'?source():text(source);};
  bindings.get(node).set(attr,paint);paint();
 }
 function link(url){
  const u=new URL(url,location.href);
  if(locale==='es')u.searchParams.delete('lang');else u.searchParams.set('lang',locale);
  return u.pathname.split('/').pop()+u.search+u.hash;
 }
 function consent(node,n){
  const name=n.restaurant;
  const prefix='He leído el aviso y solicito que '+name+' use mi nombre';
  const suffix=' para gestionar esta mesa. Consultaré el resultado en el enlace de seguimiento.';
  const contact=n.text===prefix+', los datos de la reserva y, si los ingreso, mi teléfono y correo'+suffix;
  const known=contact||n.text===prefix+' y los datos de la reserva'+suffix;
  bind(node,()=>!known||locale==='es'?n.text:locale==='en'?
   'I have read the notice and ask '+name+' to use my name, reservation details'+(contact?' and, if provided, my phone number and email':'')+' to manage this booking. I will check the result using the tracking link.':
   'Li o aviso e solicito que '+name+' use meu nome, os dados da reserva'+(contact?' e, se informados, meu telefone e e-mail':'')+' para gerenciar esta reserva. Consultarei o resultado pelo link de acompanhamento.');
  if(!known)node.lang='es-CL';
 }
 const walker=document.createTreeWalker(document.body,NodeFilter.SHOW_TEXT);
 for(let node=walker.nextNode();node;node=walker.nextNode()){
  const raw=node.nodeValue,key=raw.trim();
  if(dictionary.has(key))bind(node,()=>raw.replace(key,()=>text(key)),'nodeValue');
 }
 bind(document.querySelector('title'),document.title);
 function update(){
  document.documentElement.lang=localeName();select.value=locale;
  for(const [el,actions] of bindings){
   if(!el.isConnected){bindings.delete(el);continue;}
   for(const paint of actions.values())paint();
  }
  for(const a of document.querySelectorAll('a[href]')){
   if(a.origin===location.origin&&/\/(carta|reservar)\.html$/.test(a.pathname)&&a.search)a.setAttribute('href',link(a.href));
  }
 }
 window.TurniaLang={text,bind,set:bind,localeName,link,consent,get locale(){return locale;}};
 select.onchange=()=>{
  locale=valid(select.value);
  history.replaceState(history.state,'',link(location.href));update();
 };
 update();
})();
