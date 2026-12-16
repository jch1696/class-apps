/* 접속 수 세기 (GoatCounter). 보내는 것: 앱 주소, 앱 제목, 화면 크기, 앞 화면이 우리 앱이 아닐 때 그 사이트 이름.
   앱에 적은 내용·명단·주소 뒤의 ?값은 보내지 않는다. 쿠키도 쓰지 않는다. 막혀도 앱은 그대로 움직인다. */
(function(){
  try{
    if(location.hostname!=='jch1696.github.io') return;
    var p=location.pathname.replace(/index\.html$/,'').replace(/\.html$/,''), r='';
    try{ var u=new URL(document.referrer); if(u.hostname!==location.hostname) r=u.origin; }catch(e){}
    var q='p='+encodeURIComponent(p)+'&t='+encodeURIComponent(document.title)+'&s='+encodeURIComponent([screen.width,screen.height,window.devicePixelRatio||1].join(','))+
      (r?'&r='+encodeURIComponent(r):''), n=0;
    /* 한 곳에서 1초에 4건까지만 받아 준다. 반 전체가 함께 열어 거절되면 몇 초 뒤 다시 보낸다(세 번까지) */
    (function send(){
      var i=new Image(); i.referrerPolicy='no-referrer';
      i.onerror=function(){ if(n++<3) setTimeout(send,2000+Math.random()*10000); };
      i.src='https://jch1696.goatcounter.com/count?'+q+'&rnd='+Math.random().toString(36).slice(2,9);
    })();
  }catch(e){}
})();
