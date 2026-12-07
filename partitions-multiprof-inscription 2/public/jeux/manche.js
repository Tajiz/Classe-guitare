var OPEN=[40,45,50,55,59,64],NAT={0:'Do',2:'Ré',4:'Mi',5:'Fa',7:'Sol',9:'La',11:'Si'},N7=['Do','Ré','Mi','Fa','Sol','La','Si'];
var CHORDS=[['C','x32010'],['D','xx0232'],['E','022100'],['F','133211'],['G','320003'],['A','x02220'],['B','x24442'],['Cm','x35543'],['Dm','xx0231'],['Em','022000'],['Fm','133111'],['Gm','355333'],['Am','x02210'],['Bm','x24432'],['C7','x32310'],['D7','xx0212'],['E7','020100'],['G7','320001'],['A7','x02020'],['B7','x21202'],['Cmaj7','x32000'],['Dmaj7','xx0222'],['Fmaj7','xx3210'],['Gmaj7','320002'],['Amaj7','x02120'],['Am7','x02010'],['Dm7','xx0211'],['Em7','020000'],['Dsus2','xx0230'],['Dsus4','xx0233'],['Asus2','x02200'],['Asus4','x02230'],['Esus4','022200']];
var RT={C:'Do',D:'Ré',E:'Mi',F:'Fa',G:'Sol',A:'La',B:'Si'},SF={'':' majeur','m':' mineur','7':' 7','maj7':' maj7','m7':' mineur 7','sus2':' sus2','sus4':' sus4'};
function fname(c){return RT[c[0]]+SF[c.slice(1)]+' ('+c+')'}
function fr(c){for(var i=0;i<CHORDS.length;i++)if(CHORDS[i][0]==c)return CHORDS[i][1]}
function strum(f){var t=0;f.split('').forEach(function(c,i){if(c!='x'&&c!='-'){tone(OPEN[i]+ +c,t,1.3);t+=.12}})}
function dia(f){var a=f.split(''),nz=a.filter(function(c){return c!='x'&&c!='0'}).map(Number),mx=Math.max.apply(0,nz.concat([0])),mn=Math.min.apply(0,nz.concat([99])),b=mx>4?mn:1,h='',r,i;
 for(r=0;r<6;r++)h+='<line x1="25" x2="125" y1="'+(34+r*26)+'" y2="'+(34+r*26)+'" stroke="#FFF4E0" stroke-width="'+(r==0&&b==1?5:1.5)+'"/>';
 for(i=0;i<6;i++){var x=25+i*20,c=a[i];h+='<line x1="'+x+'" x2="'+x+'" y1="34" y2="164" stroke="#FFF4E0" stroke-width="1.5"/>';
  if(c=='x')h+='<text x="'+x+'" y="27" text-anchor="middle" fill="#FF7AB6" font-size="16" font-weight="700">×</text>';
  else if(c=='0')h+='<circle cx="'+x+'" cy="22" r="5" fill="none" stroke="#37F0CC" stroke-width="2"/>';
  else h+='<circle cx="'+x+'" cy="'+(34+(c-b+.5)*26)+'" r="9" fill="#FFC93C"/>'}
 if(b>1)h+='<text x="1" y="52" fill="#7DE3FF" font-size="12">'+b+'fr</text>';
 return '<svg viewBox="0 0 150 175" style="height:200px;max-width:100%">'+h+'</svg>'}
function fb(M,s,f){var sp=300/M,h='',i;
 for(i=0;i<6;i++)h+='<line x1="40" x2="340" y1="'+(18+i*18)+'" y2="'+(18+i*18)+'" stroke="#FFF4E0" stroke-width="'+(1+i*.3)+'"/>';
 for(i=0;i<=M;i++){h+='<line x1="'+(40+i*sp)+'" x2="'+(40+i*sp)+'" y1="18" y2="108" stroke="#FFF4E0" stroke-width="'+(i?1.5:5)+'"/>';if(i)h+='<text x="'+(40+(i-.5)*sp)+'" y="124" fill="#7DE3FF" font-size="11" text-anchor="middle">'+i+'</text>'}
 var y=18+(5-s)*18,x=f?40+(f-.5)*sp:24;
 h+='<circle cx="'+x+'" cy="'+y+'" r="8" fill="'+(f?'#FFC93C':'none')+'" stroke="'+(f?'#FF4E7A':'#FFC93C')+'" stroke-width="'+(f?2:3)+'"/>';
 return '<svg viewBox="0 0 350 132" style="width:100%;max-width:480px">'+h+'</svg>'}
function tab(code){var h='<text x="6" y="48" fill="#7DE3FF" font-size="16" font-weight="700">T</text><text x="6" y="66" fill="#7DE3FF" font-size="16" font-weight="700">A</text><text x="6" y="84" fill="#7DE3FF" font-size="16" font-weight="700">B</text>',i;
 for(i=0;i<6;i++){var y=20+(5-i)*18;h+='<line x1="28" x2="240" y1="'+y+'" y2="'+y+'" stroke="#FFF4E0" stroke-width="1.4"/>'}
 code.split('').forEach(function(c,i){if(c=='-')return;var y=20+(5-i)*18;h+='<rect x="120" y="'+(y-9)+'" width="22" height="18" fill="#23256a"/><text x="131" y="'+(y+5)+'" text-anchor="middle" fill="#FFC93C" font-size="15" font-weight="700">'+(c=='x'?'×':c)+'</text>'});
 return '<svg viewBox="0 0 250 125" style="width:100%;max-width:420px">'+h+'</svg>'}
