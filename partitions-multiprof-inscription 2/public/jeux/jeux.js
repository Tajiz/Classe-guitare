var $=function(s){return document.querySelector(s)},AC;
function ac(){if(!AC)AC=new(window.AudioContext||window.webkitAudioContext)();if(AC.state=='suspended')AC.resume();return AC}
function tone(m,t,d,ty){t=t||0;d=d||.6;var c=ac(),o=c.createOscillator(),g=c.createGain(),s=c.currentTime+t+.05;o.type=ty||'triangle';o.frequency.value=440*Math.pow(2,(m-69)/12);g.gain.setValueAtTime(0,s);g.gain.linearRampToValueAtTime(.28,s+.02);g.gain.exponentialRampToValueAtTime(.001,s+d);o.connect(g);g.connect(c.destination);o.start(s);o.stop(s+d+.05)}
function R(a){return a[Math.random()*a.length|0]}
function shuffle(a){return a.map(function(x){return[Math.random(),x]}).sort(function(p,q){return p[0]-q[0]}).map(function(x){return x[1]})}
function save(k,v){try{localStorage['jg_'+k]=v}catch(e){}}
function load(k){try{return+localStorage['jg_'+k]||0}catch(e){return 0}}
function mc(o){
 var lv=1,n=0,ok=0,st=0,cur,NR=o.rounds||10,NL=o.levels||5,A=$('#app');
 A.innerHTML='<div class="pills" id="lv"></div><div id="bar"><i></i></div><div class="prog" id="pg"></div><div id="q"></div><div class="opts" id="o"></div><div id="fb"></div>';
 var P=$('#lv'),O=$('#o');
 function lab(){for(var i=0;i<NL;i++)P.children[i].textContent='Niveau '+(i+1)+' '+'★'.repeat(load(o.key+(i+1)))}
 for(var i=1;i<=NL;i++){(function(i){var b=document.createElement('button');b.onclick=function(){lv=i;start()};P.appendChild(b)})(i)}
 lab();
 function start(){n=0;ok=0;st=0;for(var i=0;i<NL;i++)P.children[i].classList.toggle('on',i==lv-1);next()}
 function next(){
  if(n>=NR){end();return}
  cur=o.make(lv);n++;O.dataset.l='';
  $('#pg').textContent='Question '+n+' / '+NR+'  ·  Score '+ok+(st>=3?'  ·  🔥 '+st:'');$('#bar i').style.width=((n-1)/NR*100)+'%';
  $('#q').innerHTML=cur.q;$('#fb').innerHTML='';O.innerHTML='';
  cur.opts.forEach(function(t){var b=document.createElement('button');b.textContent=t;b.onclick=function(){pick(b,t)};O.appendChild(b)});
  if(cur.pre)cur.pre()}
 function pick(b,t){
  if(O.dataset.l)return;O.dataset.l=1;var g=t==cur.ans;if(g)ok++;st=g?st+1:0;sfx(g);$('#bar i').style.width=(n/NR*100)+'%';if(g){var rc=b.getBoundingClientRect();confetti(rc.left+rc.width/2,rc.top+rc.height/2,st>=3?36:18)}
  for(var i=0;i<O.children.length;i++)if(O.children[i].textContent==cur.ans)O.children[i].classList.add('good');
  if(!g)b.classList.add('bad');
  $('#fb').innerHTML=g?'🎉 Bravo !':'Presque ! Réponse : <b>'+cur.ans+'</b>';
  setTimeout(next,g?900:2000)}
 function end(){
  var s=ok>=NR*.9?3:ok>=NR*.7?2:ok>=NR*.5?1:0;if(s>load(o.key+lv))save(o.key+lv,s);lab();if(s>=2)confetti(innerWidth/2,innerHeight/3,60);sfx(s>0);
  $('#q').innerHTML='<div class="end">'+'★'.repeat(s)+'☆'.repeat(3-s)+'<br>'+ok+' / '+NR+'</div>';
  $('#fb').textContent=s==3?'Excellent ! 🏆':'Rejoue pour progresser 💪';O.innerHTML='';
  var r=document.createElement('button');r.textContent='Rejouer';r.onclick=start;O.appendChild(r);
  if(s>=2&&lv<NL){var x=document.createElement('button');x.textContent='Niveau suivant ➜';x.onclick=function(){lv++;start()};O.appendChild(x)}}
 if(o.manual)$('#q').innerHTML='<p>Choisis ton niveau ⬆️ pour commencer</p>';else start()}

var MUTE=load('mute'),RM=window.matchMedia&&matchMedia('(prefers-reduced-motion: reduce)').matches;
function sfx(g){if(MUTE)return;if(g){tone(79,0,.15);tone(84,.1,.3)}else tone(50,0,.3)}
function confetti(x,y,n){if(RM)return;var C=['#FFC93C','#FF7AB6','#37F0CC','#BDA3FF','#FF9A5B'];
 for(var i=0;i<(n||24);i++){var e=document.createElement('i'),a=Math.random()*6.28,d=60+Math.random()*130;
  e.style.cssText='position:fixed;left:'+x+'px;top:'+y+'px;width:9px;height:9px;border-radius:'+(i%2?'50%':'2px')+';background:'+C[i%5]+';pointer-events:none;z-index:99';document.body.appendChild(e);
  e.animate([{transform:'translate(0,0) rotate(0)',opacity:1},{transform:'translate('+Math.cos(a)*d+'px,'+(Math.sin(a)*d-60)+'px) rotate('+Math.random()*700+'deg)',opacity:1,offset:.6},{transform:'translate('+Math.cos(a)*d*1.2+'px,'+(Math.sin(a)*d+130)+'px) rotate(900deg)',opacity:0}],{duration:1000+Math.random()*600,easing:'ease-out'}).onfinish=(function(e){return function(){e.remove()}})(e)}}
(function(){var m=document.createElement('button');m.className='mute';m.title='Bruitages';m.textContent=MUTE?'🔕':'🔔';m.onclick=function(){MUTE=MUTE?0:1;save('mute',MUTE);m.textContent=MUTE?'🔕':'🔔'};document.body.appendChild(m);
 if(RM)return;var d=document.createElement('div'),N=['♪','♫','♩','♬'],C=['#FF7AB6','#7DE3FF','#FFC93C','#BDA3FF','#37F0CC','#FF9A5B'],h='';
 for(var i=0;i<12;i++)h+='<span style="left:'+(4+i*8)+'%;font-size:'+(20+i*7%22)+'px;color:'+C[i%6]+';animation-duration:'+(26+i*3%11)+'s;animation-delay:-'+(i*5%30)+'s">'+N[i%4]+'</span>';
 d.className='bg';d.innerHTML=h;document.body.insertBefore(d,document.body.firstChild)})();
