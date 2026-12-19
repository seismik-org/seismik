const $=id=>document.getElementById(id);
const el=(tag,text,cls)=>{const n=document.createElement(tag);if(text!==undefined)n.textContent=text;if(cls)n.className=cls;return n;};
const get=async(url,opts)=>{const r=await fetch(url,opts);if(!r.ok)throw Error(String(r.status));return r.json();};
const publicEvents=()=>get('/v1/public/showcase-events?limit=20',{credentials:'omit',redirect:'error'});
const dl=(name,body,type='text/plain')=>{const url=URL.createObjectURL(new Blob([body],{type}));const a=el('a');a.href=url;a.download=name;a.click();setTimeout(()=>URL.revokeObjectURL(url),2000);};
const localTime=s=>s&&Number.isFinite(Date.parse(s))?new Date(s).toLocaleString('es-CO',{timeZone:'America/Bogota',dateStyle:'short',timeStyle:'short'})+' COT':'Hora no disponible';
const fmt=v=>typeof v==='number'&&Number.isFinite(v)?String(v):'—';
const norm=v=>String(v||'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
const putLink=(node,raw,label)=>{try{const u=new URL(raw);if(u.protocol==='https:'){const a=el('a',label);a.href=u.href;a.target='_blank';a.rel='noopener noreferrer';node.append(a);}}catch{}};
function mapPlot(world,events,selected) {
  const c=$('map'),cx=c.getContext('2d'),W=c.width,H=c.height;
  const project=([x,y])=>[(x+180)/360*W,(85-y)/170*H];
  cx.clearRect(0,0,W,H);cx.fillStyle='#101e31';cx.fillRect(0,0,W,H);
  cx.strokeStyle='#243c54';cx.lineWidth=1;
  for(let x=0;x<=W;x+=W/12){cx.beginPath();cx.moveTo(x,0);cx.lineTo(x,H);cx.stroke();}
  for(let y=0;y<=H;y+=H/6){cx.beginPath();cx.moveTo(0,y);cx.lineTo(W,y);cx.stroke();}
  if(world){cx.fillStyle='#233c4d';cx.strokeStyle='#4b6575';cx.lineWidth=.6;
    for(const feat of world.features||[]){
      const g=feat.geometry;if(!g)continue;
      const polys=g.type==='Polygon'?[g.coordinates]:g.type==='MultiPolygon'?g.coordinates:[];
      for(const poly of polys){cx.beginPath();for(const ring of poly){for(let i=0;i<ring.length;i++){const [x,y]=project(ring[i]);if(i===0)cx.moveTo(x,y);else cx.lineTo(x,y);}cx.closePath();}cx.fill('evenodd');cx.stroke();}
    }
  }
  for(const e of events){if(!Number.isFinite(e.longitude)||!Number.isFinite(e.latitude))continue;const [x,y]=project([e.longitude,e.latitude]);const active=e.event_id===selected;cx.beginPath();cx.arc(x,y,active?10:Math.max(4,Math.min(9,e.magnitude||4)),0,2*Math.PI);cx.fillStyle=active?'#fff':'#58efd0';cx.fill();cx.lineWidth=2;cx.strokeStyle='#0e2038';cx.stroke();}
}
async function explore(){
  const [result,world]=await Promise.all([publicEvents(),get('/world.json').catch(()=>null)]);
  let selected='';
  const googleMap=window.seismikExploraMap;
  const selectReport=new Map();
  googleMap?.onSelect(id=>selectReport.get(id)?.());
  const paint=(events,fit=false)=>{
    mapPlot(world,events,selected);
    googleMap?.update(events,selected,fit);
  };
  const refresh=()=>{
    const word=norm($('event-search').value.trim()), day=$('event-date').value, min=$('event-mag').value;
    const list=result.events.filter(e=>norm([e.place,...(e.source_reports||[]).map(r=>r.place)].join(' ')).includes(word)&&(!day||Date.parse(e.origin_time)>=Date.parse(day+'T00:00:00-05:00'))&&(min===''||e.magnitude>=Number(min)));
    $('event-note').textContent=list.length+' de '+result.events.length+' eventos recientes de la muestra pública'+(result.minimum_magnitude!=null?' · mínimo de la fuente M '+result.minimum_magnitude:'')+'.';
    selectReport.clear();
    $('events').replaceChildren();paint(list,true);
    for(const e of list){
      const panel=el('article',undefined,'event');
      const head=el('div',undefined,'event-head'), badge=el('strong','M '+fmt(e.magnitude),'magnitude'), title=el('h3',e.place||'Ubicación sin nombre');
      head.append(badge,title);panel.append(head);panel.append(el('p',localTime(e.origin_time),'note'));
      const reports=Array.isArray(e.source_reports)&&e.source_reports.length?e.source_reports:[e];
      const choose=el('label','Agencia'),sel=el('select'), info=el('div',undefined,'event-info');
      reports.forEach((r,i)=>{const o=el('option',r.agency||'Agencia sin identificar');o.value=i;sel.append(o);});
      choose.append(sel);panel.append(choose,info);
      const display=()=>{
        const row=reports[Number(sel.value)||0];info.replaceChildren();
        info.append(el('p','Magnitud '+fmt(row.magnitude)+' '+(row.magnitude_type||'')+' · '+fmt(row.depth_km)+' km · '+fmt(row.latitude)+'°, '+fmt(row.longitude)+'°'),el('p',localTime(row.origin_time)));
        putLink(info,row.official_url,'Ver reporte oficial');
        selected=e.event_id;
        paint(list.map(v=>v===e?{...v,latitude:row.latitude,longitude:row.longitude}:v));
        googleMap?.select(row);
      };
      sel.addEventListener('change',display);
      selectReport.set(e.event_id,()=>{
        display();
        panel.scrollIntoView({block:'nearest'});
        btn.focus({preventScroll:true});
      });
      const initial=reports[0];info.append(el('p','Magnitud '+fmt(initial.magnitude)+' '+(initial.magnitude_type||'')+' · '+fmt(initial.depth_km)+' km · '+fmt(initial.latitude)+'°, '+fmt(initial.longitude)+'°'));
      putLink(info,initial.official_url,'Ver reporte oficial');
      const btn=el('button','Ubicar en el mapa','secondary');btn.addEventListener('click',display);panel.append(btn);$('events').append(panel);
    }
  };
  ['event-search','event-date','event-mag'].forEach(id=>$(id).addEventListener('input',refresh));refresh();
}
const header=['event_id','agency','place','origin_time','latitude','longitude','depth_km','magnitude','magnitude_type','official_url','retrieved_at'];
function csvEscape(v){let s=String(v??'');if(typeof v==='string'&&/^[=+@\-\t\r]/.test(s))s="'"+s;return '"'+s.replaceAll('"','""')+'"';}
async function datos(){
  const data=await publicEvents(), stamp=new Date().toISOString();
  const rows=data.events.flatMap(e=>(e.source_reports?.length?e.source_reports:[e]).map(r=>({...r,retrieved_at:stamp})));
  $('data-note').textContent=data.events.length+' eventos · '+rows.length+' reportes de agencia · '+localTime(stamp);
  if(!rows.length)return;
  for (const id of ['download-csv','download-json']) $(id).disabled=false;
  $('download-csv').onclick=()=>dl('seismik-sismos.csv','\uFEFF'+header.join(',')+'\r\n'+rows.map(row=>header.map(k=>csvEscape(row[k])).join(',')).join('\r\n'),'text/csv;charset=utf-8');
  $('download-json').onclick=()=>dl('seismik-sismos.geojson',JSON.stringify({type:'FeatureCollection',retrieved_at:stamp,features:rows.filter(r=>Number.isFinite(r.longitude)&&Number.isFinite(r.latitude)).map(({longitude,latitude,...properties})=>({type:'Feature',geometry:{type:'Point',coordinates:[longitude,latitude]},properties}))},null,2),'application/geo+json');
}
function ayuda(){
  const items=[...$('help-list').querySelectorAll('details')];
  const search=()=>{const q=norm($('help-search').value.trim());let n=0;for(const item of items){item.hidden=!norm(item.textContent).includes(q);if(!item.hidden)n++;}
    $('help-count').textContent=n===0?'Sin coincidencias. Puedes usar el enlace de PQRS.':n+' temas disponibles.';};$('help-search').oninput=search;search();
}
function preparate(){
  $('plan').onsubmit=e=>{e.preventDefault();const fields=[['Punto cercano','meet-near'],['Punto alternativo','meet-far'],['Contacto','contact'],['Acuerdos y necesidades','needs']];dl('plan-familiar-seismik.txt','PLAN FAMILIAR SEISMIK\n\n'+fields.map(([n,id])=>n+': '+($(id).value.trim()||'Por definir')).join('\n\n')+'\n\nDurante un sismo: agáchate, cúbrete y agárrate.');};
  $('print-plan').onclick=()=>window.print();
  if('serviceWorker' in navigator && location.hostname==='preparate.seismik.org')navigator.serviceWorker.register('/offline.js').catch(()=>{});
}
function simulacros(){
  const dlg=$('drill-dialog');let timer, context;
  const silence=()=>{if(context){context.close().catch(()=>{});context=null;}};
  dlg.addEventListener('close',()=>{clearTimeout(timer);silence();$('drill-result').textContent='Simulacro finalizado. Practica ahora acercarte a tu punto de protección.';});
  $('end-drill').onclick=()=>dlg.close();
  $('start-drill').onclick=()=>{
    $('drill-result').textContent='';dlg.showModal();timer=setTimeout(()=>dlg.close(),120000);
    if($('drill-audio').checked&&window.AudioContext){try{
      context=new AudioContext();const o=context.createOscillator(),g=context.createGain();o.frequency.value=630;g.gain.value=.07;o.connect(g);g.connect(context.destination);o.onended=silence;o.start();o.stop(context.currentTime+.65);
    }catch{silence();}}
  };
  window.addEventListener('pagehide',silence);
}
async function call(pre,url,options){
  pre.textContent='Ejecutando…';
  try{const r=await fetch(url,options);pre.textContent=r.status+' '+r.statusText+'\n'+JSON.stringify(await r.json(),null,2);}
  catch{pre.textContent='No se pudo completar la solicitud de prueba.';}
}
function sandbox(){
  const out=$('api-result');$('demo-events').onclick=()=>call(out,'/v1/events/recent');$('demo-register').onclick=()=>call(out,'/v1/devices',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({platform:'android'})});
}
function integrations(){
  $('hook').onsubmit=async e=>{
    e.preventDefault();const payload=JSON.stringify({type:'integration.test',simulation:true,product:$('product').value}), enc=new TextEncoder();
    const key=await crypto.subtle.importKey('raw',enc.encode('seismik-sandbox-only-v1'),{name:'HMAC',hash:'SHA-256'},false,['sign']);
    const signature=[...new Uint8Array(await crypto.subtle.sign('HMAC',key,enc.encode(payload)))].map(b=>b.toString(16).padStart(2,'0')).join('');
    call($('hook-result'),'/v1/sandbox/webhook',{method:'POST',headers:{'Content-Type':'application/json','X-Demo-Signature':$('signature').value==='bad'?'0'.repeat(64):signature},body:payload});
  };
  const callbacks={seismik:'https://myaccount.seismik.org/',portipaq:'https://portipaq.com/api/auth/seismik/callback',liveahora:'https://admin.liveahora.seismik.org/'};
  $('origin').onsubmit=e=>{e.preventDefault();const p=$('origin-product').value, expected=callbacks[p];$('origin-result').textContent=!expected?'Este banco de pruebas no tiene un retorno de JadeEventos configurado.':$('return-url').value===expected?'Coincide con el destino esperado.':'No coincide. Destino de referencia: '+expected;};
}
async function stations(){
  const d=await get('/data/stations');$('stations-note').textContent='Inventario generado: '+localTime(d.generated_at)+'. Los recuentos describen el diseño de cobertura.';
  const container=$('station-providers');
  for(const [name,count] of Object.entries(d.providers||{})){const card=el('article',undefined,'card');card.append(el('h3',name.replaceAll('_',' ')),el('p',fmt(count)+' estaciones en el inventario'));container.append(card);}
  const p=el('ul');for(const note of d.limitations||[])p.append(el('li',note));$('station-countries').append(p);
}
function releases(){
  $('download-release').onclick=()=>{const boxes=[...$('release-checks').querySelectorAll('label')];dl('revision-seismik.txt','Versión: '+($('release-label').value.trim()||'Por definir')+'\n'+boxes.map(label=>(label.querySelector('input').checked?'[x] ':'[ ] ')+label.textContent.trim()).join('\n'));};
}
function youtubeId(value){
  const u=new URL(value);if(u.protocol!=='https:')return null;
  const host=u.hostname.toLowerCase();
  let id=host==='youtu.be'?u.pathname.split('/')[1]:['youtube.com','www.youtube.com','m.youtube.com'].includes(host)?(u.pathname==='/watch'?u.searchParams.get('v'):/^\/(?:live|shorts|embed)\//.test(u.pathname)?u.pathname.split('/')[2]:null):null;
  return /^[A-Za-z0-9_-]{11}$/.test(id||'')?id:null;
}
function preview(){
  let selectedId=null;
  $('preview-form').onsubmit=async e=>{
    e.preventDefault();$('live-error').textContent='';const platform=$('live-platform').value, url=$('live-url').value.trim(), file=$('live-art').files[0];
    try{
      selectedId=null;
      if(url){const parsed=new URL(url);const allowed={YouTube:['youtube.com','www.youtube.com','m.youtube.com','youtu.be'],Twitch:['twitch.tv','www.twitch.tv','clips.twitch.tv'],Kick:['kick.com','www.kick.com']};if(parsed.protocol!=='https:'||!allowed[platform].includes(parsed.hostname))throw Error('El enlace debe pertenecer a la plataforma elegida.');
        if(platform==='YouTube'&&!(selectedId=youtubeId(url)))throw Error('Indica el enlace de un video concreto de YouTube.');}
      if(file){if(!['image/jpeg','image/png','image/webp'].includes(file.type)||file.size>2_000_000)throw Error('Escoge una imagen JPG, PNG o WebP de hasta 2 MB.');
        $('live-image').src=await new Promise((resolve,reject)=>{const reader=new FileReader();reader.onload=()=>resolve(reader.result);reader.onerror=reject;reader.readAsDataURL(file);});}
      $('live-caption').textContent=$('live-title').value;$('live-meta').textContent=platform+($('live-date').value?' · '+$('live-date').value.replace('T',' ')+' COT':'');
      $('live-watch').hidden=!selectedId;$('live-player').replaceChildren();
    }catch(err){$('live-error').textContent=err.message;}
  };
  $('live-watch').onclick=()=>{if(!selectedId)return;const frame=el('iframe');frame.title='Visor de YouTube';frame.src='https://www.youtube-nocookie.com/embed/'+selectedId;frame.allowFullscreen=true;$('live-player').replaceChildren(frame);};
  get('/data/calendar').then(d=>{$('live-calendar').textContent=d.events.length?d.events.length+' eventos disponibles en el cronograma público.':'El cronograma público no tiene eventos disponibles.';}).catch(()=>{$('live-calendar').textContent='No se pudo consultar el cronograma público.';});
}
const tools={explora:explore,datos,ayuda,preparate,simulacros,sandbox,integrations,stations,releases,preview};
const id=document.body.dataset.site;
Promise.resolve().then(()=>tools[id]?.()).catch(()=>{
  const note=$({explora:'event-note',datos:'data-note',stations:'stations-note'}[id]||'');
  if(note)note.textContent='No se pudo cargar la fuente en este momento. Intenta de nuevo más tarde.';
});

