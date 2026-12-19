/* 방: 각자 기기에서 넣은 것을 한 화면에 모으는 공용 기능 (무기명).
   선생님이 방을 열면 다섯 자리 번호가 생기고, 학생은 그 번호나 QR로 들어온다. 이름은 받지 않는다.
   방은 만든 지 24시간이 지나면 읽을 수 없고, 만든 기기가 다음에 앱을 열 때 지운다.
   저장 구조(Firestore):  rooms/{번호} = {owner, app, state, at, exp}   rooms/{번호}/entries/{기기 표식} = {r, v, at}
   규칙은 firebase/firestore.rules. 연결 정보는 room-config.js(window.CC_FIREBASE). */
var Room=(function(){
  var VER='10.12.2', BASE='https://www.gstatic.com/firebasejs/'+VER+'/', DAY=24*60*60*1000;
  var db=null, me=null, pReady=null;
  function load(src){ return new Promise(function(ok,no){ var s=document.createElement('script'); s.src=src; s.onload=function(){ ok(); }; s.onerror=function(){ no(new Error('net')); }; document.head.appendChild(s); }); }
  function configured(){ return !!(window.CC_FIREBASE&&window.CC_FIREBASE.projectId); }
  /* 처음 쓸 때만 Firebase를 불러오고, 이름 없는 로그인으로 기기 표식을 받는다 */
  function ready(){ if(pReady) return pReady; if(!configured()) return Promise.reject(new Error('noconfig'));
    pReady=load(BASE+'firebase-app-compat.js')
      .then(function(){ return Promise.all([load(BASE+'firebase-auth-compat.js'),load(BASE+'firebase-firestore-compat.js')]); })
      .then(function(){ firebase.initializeApp(window.CC_FIREBASE); db=firebase.firestore();
        /* 구글로 로그인해 둔 선생님 기기(klass.js)는 그 계정을 그대로 쓴다. 아니면 이름 없는 로그인 */
        return new Promise(function(ok){ var off=firebase.auth().onAuthStateChanged(function(u){ off(); ok(u); }); }); })
      .then(function(u){ return u||firebase.auth().signInAnonymously().then(function(c){ return c.user; }); })
      .then(function(u){ me=u.uid; firebase.auth().onAuthStateChanged(function(x){ if(x) me=x.uid; }); return me; });
    pReady.catch(function(){ pReady=null; }); return pReady; }
  function ref(code){ return db.collection('rooms').doc(String(code)); }
  function now(){ return firebase.firestore.FieldValue.serverTimestamp(); }
  function shape(snap){ if(!snap.exists) return null; var d=snap.data(); d.code=snap.id; d.mine=d.owner===me; return d; }
  /* 방 만들기 → 번호. 이미 있는 번호면 다른 번호로 다시 */
  function create(app,state){ return ready().then(function(){ var tries=0;
    function one(){ var code=String(10000+Math.floor(Math.random()*90000));
      return ref(code).get().then(function(s){ if(s.exists) throw new Error('taken');
        return ref(code).set({owner:me,app:app,state:state,at:now(),exp:firebase.firestore.Timestamp.fromMillis(Date.now()+DAY)}); })
        .then(function(){ return code; },function(e){ if(++tries<6) return one(); throw e; }); }
    return one(); }); }
  function get(code){ return ready().then(function(){ return ref(code).get(); }).then(shape,function(){ return null; }); }
  /* 방이 바뀔 때마다 cb(방 또는 null). 돌려주는 함수를 부르면 그만 본다 */
  /* 지켜보는 연결은 가끔 처음에 「권한 없음」으로 끊긴다(한 번 읽기는 되는데도). 그래서 끊기면 몇 번 다시 잇고, 그래도 안 될 때만 fail을 부른다 */
  function listen(make,fail){ var off=function(){}, dead=false, tries=0;
    function go(){ if(dead) return; off=make(function(){ tries=0; },function(){ if(dead) return; if(++tries<=5) setTimeout(go,400*tries); else fail(); }); }
    ready().then(go,fail); return function(){ dead=true; off(); }; }
  function watch(code,cb){ return listen(function(ok,no){ return ref(code).onSnapshot(function(s){ ok(); cb(shape(s)); },no); },function(){ cb(null); }); }
  function patch(code,state){ return ready().then(function(){ return ref(code).update({state:state}); }); }
  /* 내 것 넣기. 기기마다 하나라서 다시 넣으면 바뀐다 */
  function submit(code,round,value){ return ready().then(function(){ return ref(code).collection('entries').doc(me).set({r:round,v:value,at:now()}); }); }
  /* 투표권 번호로 넣기: 번호마다 회차마다 한 번뿐이고, 넣은 뒤에는 못 바꾼다. 번호 목록은 방을 만든 기기만 읽는다 */
  function submitAs(code,round,value,ticket){ return ready().then(function(){ return ref(code).collection('entries').doc(ticket+'-'+round).set({r:round,v:value,at:now()}); }); }
  function setTickets(code,list){ return ready().then(function(){ return ref(code).collection('secret').doc('tix').set({list:list}); }); }
  function mine(code){ return ready().then(function(){ return ref(code).collection('entries').doc(me).get(); }).then(function(s){ return s.exists?s.data():null; },function(){ return null; }); }
  /* 모인 것 보기(방을 만든 기기만) */
  function watchEntries(code,cb){ return listen(function(ok,no){ return ref(code).collection('entries').onSnapshot(function(q){ ok(); var a=[]; q.forEach(function(d){ var x=d.data(); a.push({id:d.id,r:x.r,v:x.v}); }); cb(a); },no); },function(){}); }
  function wipe(code){ return ref(code).collection('entries').get().then(function(q){ var b=db.batch(), n=0; q.forEach(function(d){ b.delete(d.ref); n++; }); return n?b.commit():null; }); }
  function remove(code){ return ready().then(function(){ return wipe(code); }).then(function(){ return ref(code).collection('secret').doc('tix').delete().catch(function(){}); }).then(function(){ return ref(code).delete(); }); }
  /* 내가 만든 방 가운데 하루가 지난 것을 지운다 */
  function cleanup(){ return ready().then(function(){ return db.collection('rooms').where('owner','==',me).get(); }).then(function(q){ var old=[];
      q.forEach(function(d){ var e=d.data().exp; if(e&&e.toMillis()<Date.now()) old.push(d.id); });
      return old.reduce(function(p,c){ return p.then(function(){ return remove(c); }); },Promise.resolve()); }).catch(function(){}); }
  function link(code){ return location.origin+location.pathname+'?r='+code; }
  /* QR 그림을 el에 넣는다 */
  function qr(el,text){ var p=window.qrcode?Promise.resolve():load('https://cdn.jsdelivr.net/npm/qrcode-generator@1.4.4/qrcode.js');
    return p.then(function(){ var q=qrcode(0,'M'); q.addData(text); q.make(); el.innerHTML=q.createSvgTag({cellSize:6,margin:2,scalable:true}); },function(){ el.textContent=''; }); }
  function why(e){ var m=e&&(e.code||e.message)||''; return m==='noconfig'?'아직 준비 중이에요.':m==='net'||/unavailable|network/i.test(m)?'인터넷 연결을 확인해 주세요.':/permission/i.test(m)?'지금은 할 수 없어요. (마감됐거나 방이 닫혔어요)':'잘 안 됐어요. 다시 해 보세요.'; }
  return {configured:configured,ready:ready,create:create,get:get,watch:watch,patch:patch,submit:submit,submitAs:submitAs,setTickets:setTickets,mine:mine,watchEntries:watchEntries,wipe:function(c){ return ready().then(function(){ return wipe(c); }); },remove:remove,cleanup:cleanup,link:link,qr:qr,why:why,uid:function(){ return me; }};
})();
