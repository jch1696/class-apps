/* 우리 반 기록: 선생님이 구글로 로그인하면 기록이 계정에 쌓여, 기기를 바꿔도 이어진다. (room.js 다음에 넣는다)
   선생님 계정은 하나뿐이다. config/owner = {uid}. 처음 「선생님으로 정하기」를 누른 구글 계정이 주인이 되고, 그 뒤로는 못 바꾼다.
   회의록: minutes/{자동 이름} = {date, m, at}. 주인 계정만 읽고 쓴다. 규칙은 firebase/firestore.rules */
var Klass=(function(){
  var FLAG='ccKlassOn', owner=null;
  function fs(){ return firebase.firestore(); }
  function me(){ return firebase.auth().currentUser; }
  function state(){ var u=me(), g=!!(u&&!u.isAnonymous); return {google:g,name:g?(u.displayName||'선생님'):'',isOwner:g&&owner===u.uid,free:owner===''}; }
  function readOwner(){ return fs().collection('config').doc('owner').get().then(function(s){ owner=s.exists?s.data().uid:''; return state(); }); }
  function start(){ return Room.ready().then(readOwner); }
  function signIn(){ return firebase.auth().signInWithPopup(new firebase.auth.GoogleAuthProvider()).then(function(){ try{ localStorage.setItem(FLAG,'1'); }catch(e){} return readOwner(); }); }
  function signOut(){ try{ localStorage.removeItem(FLAG); }catch(e){} return firebase.auth().signOut().then(function(){ return firebase.auth().signInAnonymously(); }).then(state); }
  function claim(){ var u=me(); return fs().collection('config').doc('owner').set({uid:u.uid}).then(readOwner,readOwner); }
  function col(){ return fs().collection('minutes'); }
  function list(){ return col().orderBy('date','desc').get().then(function(q){ var a=[]; q.forEach(function(d){ var x=d.data().m||{}; x.id=d.id; a.push(x); }); a.sort(function(p,q){ return p.date<q.date?1:p.date>q.date?-1:0; }); return a; }); }
  function body(m){ var c=JSON.parse(JSON.stringify(m)); delete c.id; return {date:String(c.date||''),m:c,at:firebase.firestore.FieldValue.serverTimestamp()}; }
  function add(m){ return col().add(body(m)).then(function(r){ return r.id; }); }
  function update(id,m){ return col().doc(id).set(body(m)); }
  function del(id){ return col().doc(id).delete(); }
  function why(e){ var m=e&&(e.code||e.message)||''; return /popup-closed|cancelled-popup/.test(m)?'로그인 창이 닫혔어요.':/popup-blocked/.test(m)?'로그인 창이 막혔어요. 팝업을 허용해 주세요.':/unauthorized-domain|operation-not-allowed/.test(m)?'아직 구글 로그인이 켜져 있지 않아요.':/permission/i.test(m)?'이 계정으로는 할 수 없어요.':/unavailable|network|net/i.test(m)?'인터넷 연결을 확인해 주세요.':'잘 안 됐어요. 다시 해 보세요.'; }
  return {on:function(){ try{ return localStorage.getItem(FLAG)==='1'; }catch(e){ return false; } },start:start,signIn:signIn,signOut:signOut,claim:claim,list:list,add:add,update:update,del:del,why:why};
})();
