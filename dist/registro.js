'use strict';
(() => {
  const amount=document.getElementById('amount');
  const money=new Intl.NumberFormat('es-CL',{style:'currency',currency:'CLP',maximumFractionDigits:0});
  function preview(){
    const total=amount.valueAsNumber;
    const kitchen=Math.round(total/5);
    document.getElementById('sum').textContent=money.format(total);
    document.getElementById('kitchen').textContent=money.format(kitchen);
    document.getElementById('salon').textContent=money.format(total-kitchen);
    amount.setAttribute('aria-valuetext',money.format(total)+' pesos chilenos');
  }
  amount.addEventListener('input',preview);
  amount.disabled=false;
  preview();
})();
