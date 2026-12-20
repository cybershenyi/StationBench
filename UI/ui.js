const $=id=>document.getElementById(id),post=(op,obj={})=>window.webkit.messageHandlers.bench.postMessage({op,...obj})
const names=['Patchy Station','PhotoCraft Station','Adobe Photoshop'], short=['Patchy Station','PhotoCraft Station','Photoshop'], items=['打开 PSD','图像缩放','保存 PSD','拼合图像','高斯模糊','导出 PNG','合计耗时']
const glyphs=['M3 7V4h7l2 3h9v4M3 7v13h16l3-10H6L3 20','M3 10V3h7M3 3l7 7m4 4 7 7m0-7v7h-7','M3 3h14l4 4v14H3ZM8 3v6h8V3M8 21v-7h8v7','M2 8l10-5 10 5-10 5zM2 13l10 5 10-5M2 18l10 5 10-5','M12 3c-4 5-7 8-7 12a7 7 0 0 0 14 0c0-4-3-7-7-12zM9 15q0 2 2 3','M3 13v7h18v-7M12 16V3m-6 6 6-6 6 6','M13 2 4 14h7l-1 8 10-13h-8z']
const icon=d=>'<svg viewBox="0 0 24 24"><path d="'+d+'"/></svg>',esc=x=>String(x).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;')
let custom=null,conf,historyRows=[],ids=[],width=1536,rounds=1,running=false,report=null,values=[[],[],[]],errors=['','',''],current=null,began=0,prev=null,toast
function notice(t){$('notice').textContent=t;$('notice').hidden=false;clearTimeout(toast);toast=setTimeout(()=>$('notice').hidden=true,5500)}
const stamp=r=>new Date(r.date).toLocaleString('zh-CN',{hour12:false})
const info='Patchy Station 使用后台脚本，PhotoCraft Station 包含桌面接口往返，Adobe Photoshop 使用应用内脚本。各软件的缓存、编码器与渲染策略不同。启动和输出校验不计时。'
function segment(id,vs,current,unit,fn){
 $(id).innerHTML=vs.map(v=>'<button class="'+(v===current?'on':'')+'">'+v+unit+'</button>').join('')
 Array.from($(id).children).forEach((e,i)=>e.onclick=()=>{fn(vs[i]);reset()})
}
function reset(){
 if(running)return
 report=prev=current=null;values=[[],[],[]];errors=['','','']
 segment('size',[1536,3072,4608],width,'',v=>width=v);segment('times',[1,3,5],rounds,' 轮',v=>rounds=v)
 $('size').hidden=!!custom
 $('local').hidden=!custom
 $('filename').textContent=custom?.name||''
 $('filename').title=custom?.name||''
 $('spec').textContent=custom?custom.width+' × '+custom.height+' px · '+(custom.bytes/1048576).toFixed(1)+' MB':width+' × '+(width*2/3)+' px · '+(width*width*2/3e6).toFixed(1)+' MP'
 $('method').textContent=rounds===1?'快速体验，保留单轮实测值':'轮换执行顺序，取各项中位数'
 $('help').textContent=ids.includes(2)?'请先关闭 Photoshop 启动弹窗，首次运行允许自动化。':'请保持接电，测试期间暂停其他高负载任务。'
 buttons();draw()
}
function buttons(){
 for(let e of document.querySelectorAll('#settings button:not(#run),#settings input,nav button,#sample'))e.disabled=running||e.hasAttribute('data-missing')
 $('run').disabled=!running&&!ids.length;$('run').className='primary'+(running?' stop':'')
 $('run').innerHTML=running?icon('M6 6h12v12H6Z')+'停止测试':icon('M7 4v16l13-8Z')+'开始测试'
 $('run').title='';$('wide').disabled=false
}
function settings(){
 $('host').textContent=conf.host
 $('apps').innerHTML=names.map((n,i)=>'<div class="who" title="'+esc(conf.paths[i]||'未检测到')+'"><input type="checkbox" aria-label="'+n+'" '+(ids.includes(i)?'checked ':'')+(conf.paths[i]?'':'disabled data-missing')+'>'+(conf.icons[i]?'<img src="'+conf.icons[i]+'">':'')+'<div><b>'+n+'</b><small>'+esc(conf.versions[i])+'</small></div>'+(i!==2?'<button class="folder" title="选择应用">'+icon(glyphs[0])+'</button>':'')+'</div>').join('')
 Array.from($('apps').children).forEach((el,i)=>{
  const box=el.querySelector('input')
  el.onclick=e=>{if(!e.target.closest('button,input'))box.click()}
  box.onchange=()=>{ids=names.map((_,k)=>k).filter(k=>$('apps').children[k].querySelector('input').checked);reset()}
  if(i!==2)el.querySelector('button').onclick=()=>post('choose',{id:i})
 })
}
function view(past){
 if(running)return
 $('new').classList.toggle('selected',!past);$('past').classList.toggle('selected',past)
 $('pastbox').hidden=!past;$('settings').hidden=past
 document.body.classList.remove('big');$('wide').textContent='演示模式'
 if(!past){reset();return}
 if(!historyRows.length){view(false);notice('完成测试后将在此保留记录');return}
 $('history').innerHTML=historyRows.map((r,i)=>'<button onclick="selectRow('+i+')">'+esc(stamp(r))+'<small>'+(r.custom?'自选 · ':'内置 · ' )+r.width+' px · '+r.rounds+' 轮 · '+r.ids.map(j=>['PS','PCS','Adobe'][j]).join(' / ')+'</small></button>').join('')
 selectRow(0)
}
function selectRow(i){
 report=historyRows[i];prev=null;current=null
 Array.from($('history').children).forEach((e,k)=>e.classList.toggle('selected',k===i))
 draw()
}
function start(){
 if(running){post('cancel');return}
 if(!ids.length)return
 reset();running=true;began=Date.now();buttons();draw()
 post('start',{width,rounds,ids})
}
function receive(m){
 if(m.type==='source'){custom=m;reset();return}
 if(m.type==='setup'){
  ids=names.map((_,i)=>i).filter(i=>m.paths[i]&&(!conf||ids.includes(i)||!conf.paths[i]))
  conf=m;historyRows=m.history;settings();view(false);return
 }
 if(m.type==='notice'){notice(m.text);return}
 if(m.type==='stage'){
  current=m
  if(m.step===-1)values[m.id]=[]
  if(m.ms!=null)values[m.id][m.step]=m.ms
 }
 if(m.type==='error'){errors[m.id]=m.error;values[m.id]=[]}
 if(m.type==='stopping'){$('run').disabled=true;$('run').textContent='正在停止…';$('title').textContent='等待当前操作结束';return}
 if(m.type==='halt'){running=false;reset();notice(m.text);return}
 if(m.type==='result'){running=false;current=null;report=m;historyRows.unshift(m);historyRows.length=Math.min(100,historyRows.length);buttons()}
 draw()
}
const total=a=>a.length===6?a.reduce((x,y)=>x+y,0):null
const sec=t=>(t/1000).toFixed(t<1000?3:2)
function delta(t,b){if(b==null||!b)return ''
 const d=t-b,p=100*d/b
 return '<span class="delta '+(d<0?'gain':d>0?'loss':'')+'" title="差值 '+(d/1000).toFixed(3)+' 秒"><span class="seconds">'+(d>0?'+':'')+(d/1000).toFixed(3)+' s · </span>'+(d>0?'+':'')+p.toFixed(1)+'%</span>'
}
function draw(){
 const a=report?.ids||ids, w=report?.width||custom?.width||width, n=report?.rounds||rounds,v=report?.values||values,err=report?.errors||errors
 const valid=report?a.filter(i=>v[i].length===6):[],ref=valid.includes(2)?2:valid[0]
 const base=valid.length>1?ref:null
 $('host').textContent=report?.host||conf.host
 const local=report?report.custom:!!custom,h=report?(report.height||w*2/3):(custom?.height||w*2/3)
 $('sample').hidden=!!local
 $('sample').parentElement.classList.toggle('local',!!local)
 $('status').textContent=running?'LIVE   /   正在测试':report?'RESULTS   /   '+stamp(report):local?'CUSTOM   /   PSD':'SUMMIT   /   01'
 $('title').textContent=running?(current?short[current.id]+' · '+(current.step<0?(current.id===2?'等待 Photoshop 就绪':'准备工作区'):items[current.step]):'正在准备测试副本'):report?(valid.length?valid.length===a.length?'测试完成':'部分完成':'未获得有效成绩'):local?'自选 PSD':'日落山谷'
 const detail=w+' × '+h+' px　/　RGB 8 位　/　'+(local?'自选 PSD':'4 图层')+'　/　'+n+' 轮'
 $('detail').textContent=running?(current?'第 '+current.round+' / '+n+' 轮　·　'+(current.id===2&&current.step===-1?'请处理 Adobe 启动弹窗和授权':'请勿操作测试窗口'):local?'自选 PSD':'Summit 1.1') : detail
 if(running)$('detail').innerHTML+='　<span id="timer"></span>'
 $('progress').style.width=(running&&current?(current.index*6+Math.max(0,current.step+(current.ms==null?0:1)))/(a.length*n*6)*100:0)+'%'
 $('export').disabled=$('share').disabled=!valid.length
 let sub=[local?'自选 · RGB 8':'4 图层 · RGB 8','双三次 · 75%',local?'保存副本':'保留 4 层','合并为 1 层','半径 8 px',Math.round(w*.75)+' × '+Math.round(h*.75),n>1?'分项中位数之和':'6 项相加']
 const wrap=(i,s)=>'<div style="--col:var(--c'+i+')">'+s+'</div>'
 let html='<div class="bar top"><div class="note">测试项目</div>'+a.map(i=>wrap(i,'<i class="dot"></i>'+short[i]+(i===base?' <small>基准</small>':''))).join('')+'</div>'
 items.forEach((item,k)=>{
  const val=i=>k===6?total(v[i]):v[i][k], max=Math.max(1,...a.map(i=>val(i)||0))
  html+='<div class="bar '+(k===6?'sum':'')+'"><div class="op"><span>'+icon(glyphs[k])+'</span><div><b>'+item+'</b><small>'+sub[k]+'</small></div></div>'
  a.forEach(i=>{
   const t=val(i)
   const content=t==null?'<div class="'+(err[i]?'error':current?.id===i&&current?.step===k?'now':'wait')+'">'+(err[i]?'未完成':current?.id===i&&current?.step===k?'测试中':running?'等待':'—')+'</div>':
    '<div class="value" style="--col:var(--c'+i+')" title="'+t.toFixed(2)+' ms"><div class="line"><b>'+sec(t)+' <em>秒</em></b>'+(base!=null&&base!==i?delta(t,val(base)):'')+'</div><div class="track"><div style="width:'+100*t/max+'%"></div></div></div>'
   html+=content
  });html+='</div>'
 })
 $('chart').style.setProperty('--n',Math.max(1,a.length));$('chart').innerHTML=a.length?html:'<div style="padding:30px">请在左侧选择测试软件</div>'
 let foot=a.filter(i=>err[i]).map(i=>'<p class="error">'+names[i]+' · '+esc(err[i])+'</p>').join('')
 if(report){
  if(base!=null){
   foot+='<p><b>相对 '+names[base]+'　</b>'+valid.filter(i=>i!==base).map(i=>{const d=total(v[i])-total(v[base]);return short[i]+' '+(d>=0?'多用':'少用')+' '+sec(Math.abs(d))+' 秒'}).join('　·　')+'。负值表示用时更短，柱长按行比较。</p>'
  }
  foot+='<p>'+a.map(i=>names[i]+' '+esc(report.versions[i])).join('　/　')+'　·　'+esc(report.suite)+'</p>'
  if(valid.length)foot+='<p>有效结果通过 PSD 尺寸和 PNG 解码、尺寸检查。'+(n===1?'单轮仅作体验，正式对比建议跑 3 轮。':'')+'</p>'
 }else if(!running)foot+='<p>相同样本，依次执行六项操作。完成后显示相对耗时，Photoshop 优先作为基准。</p>'
 $('foot').innerHTML=foot+'<p>'+info+'</p>'
}
function save(csv){
 const r=report;if(!r)return
 let text
 if(csv){
  const rows=[['套件','时间','设备','宽度','高度','软件','版本','轮次','操作','毫秒']]
  for(let i of r.ids)if(r.values[i].length){
   const sets=[...r.raw[i],r.values[i]]
   sets.forEach((vals,j)=>[...vals,total(vals)].forEach((t,k)=>rows.push([r.suite,r.date,r.host,r.width,r.height||r.width*2/3,names[i],r.versions[i],j===r.rounds?'汇总':j+1,items[k],t.toFixed(3)])))
  }
  text='\ufeff'+rows.map(row=>row.map(v=>'"'+String(v).replace(/"/g,'""')+'"').join(',')).join('\r\n')
 }else{
  text='<!doctype html><meta charset="utf-8"><title>StationBench · 性能报告</title><style>'+document.querySelector('style').textContent+'body{padding:3vw;max-width:1200px;margin:auto;-webkit-user-select:text}.hero{background:#27253e;margin:15px 0}.hero button{display:none}@media print{body{padding:0}.bar{break-inside:avoid}.hero{background:none;color:#111}.hero label,.hero p{color:#444}}</style><h2>StationBench　/　图像性能测试</h2><p>'+esc(r.host)+'</p>'+$('title').parentNode.outerHTML+$('chart').outerHTML+$('foot').outerHTML+'<p class="note">每项取各轮中位数，合计为分项之和。百分比 =（软件用时 ÷ 基准用时 − 1）× 100%。</p>'
 }
 post('save',{csv,text})
}
setInterval(()=>{if($('timer'))$('timer').textContent=((Date.now()-began)/1000).toFixed(1)+' s'},100)
post('ready')
