/* 창체 앱 공통: 저장, 우리 반 명단, 작은 창, 소리. 모든 자료는 이 기기의 이 브라우저에만 저장된다. */
var CC=(function(){
  function get(k,d){ try{ var v=JSON.parse(localStorage.getItem(k)); return v==null?d:v; }catch(e){ return d; } }
  function set(k,v){ try{ localStorage.setItem(k,JSON.stringify(v)); }catch(e){} }
  function esc(s){ return String(s==null?'':s).replace(/[&<>"']/g,function(c){ return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]; }); }
  function $(id){ return document.getElementById(id); }
  function shuffle(a){ a=a.slice(); for(var i=a.length-1;i>0;i--){ var j=Math.floor(Math.random()*(i+1)), t=a[i]; a[i]=a[j]; a[j]=t; } return a; }
  function today(){ var d=new Date(), p=function(n){ return (n<10?'0':'')+n; }; return d.getFullYear()+'-'+p(d.getMonth()+1)+'-'+p(d.getDate()); }
  function roster(){ var r=get('ccRoster',[]); return Array.isArray(r)?r:[]; }
  function modal(html){ var m=document.createElement('div'); m.className='mo';
    m.innerHTML='<div class="mo-box" role="dialog" aria-modal="true">'+html+'</div>'; document.body.appendChild(m);
    m.close=function(){ m.remove(); }; return m; }
  /* 우리 반 명단 고치기. 세 앱이 같은 명단을 쓴다. */
  function editRoster(cb){
    var m=modal('<h2>👥 우리 반 명단</h2><div class="note">한 줄에 한 명</div>'+
      '<textarea id="ccRosterTa" rows="10" placeholder="김하늘&#10;이바다&#10;박나무"></textarea>'+
      '<div class="line"><input type="number" id="ccRosterN" min="1" max="40" value="'+(roster().length||24)+'" style="width:90px" aria-label="학생 수"><button class="b sm" id="ccRosterFill">번호로 채우기</button></div>'+
      '<div class="line end"><button class="b ghost" id="ccRosterNo">닫기</button><button class="b pri" id="ccRosterOk">저장</button></div>');
    var ta=m.querySelector('#ccRosterTa'); ta.value=roster().join('\n');
    m.querySelector('#ccRosterFill').onclick=function(){ var n=Math.max(1,Math.min(40,parseInt(m.querySelector('#ccRosterN').value,10)||0)), a=[]; for(var i=1;i<=n;i++) a.push(i+'번'); ta.value=a.join('\n'); };
    m.querySelector('#ccRosterNo').onclick=m.close;
    m.querySelector('#ccRosterOk').onclick=function(){ var a=ta.value.split('\n').map(function(s){ return s.trim(); }).filter(Boolean).slice(0,40); set('ccRoster',a); m.close(); if(cb) cb(a); };
  }
  /* 물어보기 */
  function ask(msg,yes,cb){
    var m=modal('<h2>'+esc(msg)+'</h2><div class="line end"><button class="b ghost" id="ccAskNo">아니요</button><button class="b pri" id="ccAskYes">'+esc(yes||'네')+'</button></div>');
    m.querySelector('#ccAskNo').onclick=m.close; m.querySelector('#ccAskYes').onclick=function(){ m.close(); cb(); };
  }
  /* 선생님 번호 확인. 번호를 정하지 않았으면 바로 지나간다. */
  function pin(saved,cb){
    if(!saved){ cb(); return; }
    var m=modal('<h2>🔒 선생님 번호</h2><input type="password" inputmode="numeric" id="ccPinIn" autocomplete="off" aria-label="선생님 번호">'+
      '<div class="note" id="ccPinMsg"></div><div class="line end"><button class="b ghost" id="ccPinNo">닫기</button><button class="b pri" id="ccPinOk">확인</button></div>');
    var inp=m.querySelector('#ccPinIn'); inp.focus();
    function go(){ if(inp.value===String(saved)){ m.close(); cb(); } else { m.querySelector('#ccPinMsg').textContent='번호가 달라요.'; inp.value=''; inp.focus(); } }
    m.querySelector('#ccPinOk').onclick=go; inp.onkeydown=function(e){ if(e.key==='Enter') go(); };
    m.querySelector('#ccPinNo').onclick=m.close;
  }
  var ac=null;
  function beep(freq,dur,vol){ try{ ac=ac||new (window.AudioContext||window.webkitAudioContext)(); var o=ac.createOscillator(), g=ac.createGain(), t=ac.currentTime;
    o.type='triangle'; o.frequency.value=freq||660; g.gain.setValueAtTime(vol||.18,t); g.gain.exponentialRampToValueAtTime(.001,t+(dur||.25));
    o.connect(g); g.connect(ac.destination); o.start(t); o.stop(t+(dur||.25)); }catch(e){} }
  return {get:get,set:set,esc:esc,$:$,shuffle:shuffle,today:today,roster:roster,modal:modal,editRoster:editRoster,ask:ask,pin:pin,beep:beep};
})();
