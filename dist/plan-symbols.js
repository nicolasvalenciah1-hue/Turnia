'use strict';
(()=>{
 const marks={
  door:['Entrada','M5 20V4h12v16M2 20h19M10 12h11m-3-3 3 3-3 3'],
  bar:['Barra','M3 4h18l-9 10L3 4M12 14v6M7 20h10M7 8h10'],
  kitchen:['Cocina','M6 14a5 5 0 0 1 1-10 6 6 0 0 1 10 0 5 5 0 0 1 1 10v6H6zM6 16h12'],
  wc:['Baños','M7 3a2 2 0 1 0 .1 0M17 3a2 2 0 1 0 .1 0M3 15V9h7v6M5 10v11M8 10v11M17 9l-4 8h8zM16 17v4M18 17v4'],
  wall:['Muro','M2 5h20v14H2zM2 12h20M8 5v7m8 0v7'],
  plant:['Planta','M12 14V9M12 10Q12 3 20 2Q20 10 12 10M12 12Q4 12 3 5Q11 5 12 12M5 14h14v2H5zM7 16l1 6h8l1-6'],
  pillar:['Pilar','M4 3h16v3H4zM4 18h16v3H4zM7 6v12M17 6v12M10.5 8v8m3-8v8'],
  window:['Ventana','M3 3h18v17H3zM12 3v17M3 11h18M1 21h22'],
  cash:['Caja','M3 9h18v11H3zM7 9V4h10v5M3 15h18M7 12h1m3 0h1m3 0h1'],
  exit:['Salida','M13 4H4v16h9M9 12h12m-5-5 5 5-5 5'],
  stairs:['Escalera','M2 19h5v-5h5V9h5V4h5']
 };
 const icon=k=>'<svg aria-hidden="true" viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.7"><path d="'+marks[k][1]+'"/></svg>';
 const known=k=>Object.hasOwn(marks,k);
 const legend=values=>[...new Set(values)].filter(known).map(k=>'<span class="plan-key-item tp-'+k+'">'+icon(k)+marks[k][0]+'</span>').join('');
 window.TurniaPlanSymbols={marks,icon,legend,known};
})();
