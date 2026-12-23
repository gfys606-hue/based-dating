/* The opening: a grey feed stops dead, its posts flip into bronze blocks and build the B, which then settles into
   the homepage's logo. About 3.4 seconds; a tap, a key or a scroll skips it. index.html decides whether it plays
   (once per visit, shared with the app through localStorage). The app has its own copy: app/lib/widgets/opening.dart. */
(function(){
  var BW=572.5,BH=643.3,BLOCKS=[[[182.0,547.6],[94.0,616.6],[61.0,642.5],[235.0,641.9],[235.0,555.5],[182.0,555.5]],[[360.0,641.5],[372.6,642.9],[385.1,643.3],[397.5,642.8],[409.7,641.4],[421.8,639.1],[433.6,635.9],[445.1,632.0],[458.0,626.4],[458.0,555.5],[345.0,555.5],[345.0,641.5]],[[383.2,549.8],[375.5,551.0],[367.7,551.8],[241.0,555.5],[235.0,555.5],[235.0,641.9],[345.0,641.5],[345.0,555.5],[395.0,555.5],[395.0,546.6],[390.8,547.9]],[[0.0,637.5],[94.0,558.5],[94.0,555.5],[0.0,555.5]],[[467.4,621.8],[478.0,615.6],[488.2,608.8],[498.1,601.3],[507.5,593.2],[516.4,584.6],[524.8,575.5],[532.7,565.8],[540.1,555.5],[458.0,555.5],[458.0,626.4]],[[453.7,504.6],[449.2,510.7],[444.1,516.5],[438.7,522.0],[432.8,527.0],[426.5,531.6],[419.8,535.8],[412.9,539.5],[405.7,542.8],[398.4,545.6],[395.0,546.6],[395.0,555.5],[540.1,555.5],[546.7,545.2],[552.8,534.3],[558.3,523.1],[563.0,511.5],[567.2,498.5],[457.3,498.5]],[[0.0,555.5],[94.0,555.5],[94.0,498.5],[0.0,498.5]],[[265.0,482.5],[182.0,547.6],[182.0,555.5],[241.0,555.5],[295.0,510.3],[295.0,508.6]],[[463.2,429.3],[465.1,436.9],[466.4,444.7],[467.4,460.8],[466.9,468.8],[465.6,476.6],[463.6,484.0],[460.9,491.2],[458.0,497.2],[458.0,498.5],[567.2,498.5],[570.0,486.6],[571.8,474.2],[572.5,461.8],[572.2,449.6],[570.8,437.4],[568.8,426.5],[462.3,426.5]],[[0.0,498.5],[94.0,498.5],[94.0,426.5],[0.0,426.5]],[[178.0,402.5],[290.0,402.5],[120.0,536.5]],[[0.0,426.5],[94.0,426.5],[94.0,346.5],[0.0,346.5]],[[511.4,334.5],[501.7,327.0],[491.4,320.2],[480.7,314.2],[469.6,308.9],[458.0,304.5],[458.0,346.5],[395.0,346.5],[395.0,356.8],[403.9,360.3],[410.7,363.7],[417.2,367.6],[423.6,372.1],[429.6,377.0],[435.3,382.4],[440.6,388.2],[445.6,394.3],[450.1,400.8],[454.2,407.6],[457.7,414.6],[460.8,421.9],[462.3,426.5],[568.8,426.5],[565.4,413.8],[561.3,402.4],[556.4,391.4],[550.6,380.7],[544.1,370.4],[536.9,360.6],[529.0,351.3],[520.5,342.6]],[[375.3,254.7],[368.5,256.3],[361.7,257.6],[355.0,258.5],[182.0,258.5],[182.0,262.5],[235.0,262.5],[235.0,346.5],[182.0,346.5],[182.0,350.5],[360.0,353.0],[367.5,352.5],[375.0,352.7],[382.4,353.6],[389.7,355.2],[395.0,356.8],[395.0,346.5],[345.0,346.5],[345.0,262.5],[395.0,262.5],[395.0,247.7],[388.9,250.2],[382.1,252.6]],[[0.0,346.5],[94.0,346.5],[94.0,262.5],[0.0,262.5]],[[182.0,346.5],[235.0,346.5],[235.0,262.5],[182.0,262.5]],[[458.0,262.5],[345.0,262.5],[345.0,346.5],[458.0,346.5]],[[452.9,180.5],[451.5,187.6],[449.4,194.3],[446.8,200.8],[443.5,206.9],[439.8,212.8],[435.5,218.3],[430.8,223.5],[425.7,228.3],[420.2,232.8],[414.4,237.0],[408.3,240.9],[402.0,244.4],[395.0,247.7],[395.0,262.5],[458.0,262.5],[458.0,304.5],[467.9,299.6],[477.5,294.0],[486.6,287.7],[495.4,280.8],[503.6,273.2],[511.4,265.2],[518.6,256.6],[525.2,247.6],[531.3,238.1],[536.7,228.3],[541.4,218.1],[545.4,207.7],[548.7,197.0],[551.1,186.1],[552.8,175.1],[553.0,172.5],[453.6,172.5]],[[0.0,262.5],[94.0,262.5],[94.0,172.5],[0.0,172.5]],[[553.6,163.9],[553.5,152.7],[552.5,141.5],[550.5,130.2],[547.5,119.1],[543.5,108.0],[539.0,97.2],[533.8,87.1],[531.0,82.5],[458.0,82.5],[458.0,172.5],[553.0,172.5]],[[0.0,172.5],[94.0,172.5],[94.0,82.5],[0.0,82.5]],[[527.9,77.6],[521.4,68.7],[514.2,60.3],[506.5,52.5],[498.2,45.3],[489.4,38.7],[480.2,32.6],[470.6,27.1],[460.6,22.1],[455.0,19.7],[455.0,82.5],[531.0,82.5]],[[455.0,19.7],[450.3,17.7],[439.8,13.7],[428.9,10.3],[417.9,7.4],[406.8,4.9],[395.5,3.0],[383.5,1.5],[335.0,1.5],[335.0,82.5],[355.0,82.5],[361.3,82.8],[367.6,83.5],[374.0,84.6],[380.4,86.0],[386.8,87.9],[393.1,90.1],[399.3,92.6],[405.4,95.6],[411.3,98.9],[416.9,102.6],[422.3,106.6],[427.4,110.9],[432.2,115.7],[436.6,120.7],[440.5,126.1],[444.0,131.9],[447.1,137.9],[449.6,144.4],[451.5,151.1],[452.8,158.1],[453.5,165.5],[453.6,172.5],[458.0,172.5],[458.0,82.5],[455.0,82.5]],[[0.0,82.5],[110.0,82.5],[110.0,1.5],[0.0,1.5]],[[225.0,82.5],[225.0,1.5],[110.0,1.5],[110.0,82.5]],[[335.0,82.5],[335.0,1.5],[225.0,1.5],[225.0,82.5]]];
  var ICON=1024,BX=225,BY=185.5; // where the B sits inside the square icon the homepage shows
  var ov=document.getElementById('opening');if(!ov||ov.hidden)return;
  var img=new Image();img.src='/intro-b.webp';
  var cl=function(x){return x<0?0:x>1?1:x},sg=function(a,b,x){return cl((x-a)/(b-a))},ss=function(a,b,x){x=sg(a,b,x);return x*x*(3-2*x)},out=function(x,p){return 1-Math.pow(1-cl(x),p||3)},io=function(x){x=cl(x);return x<.5?4*x*x*x:1-Math.pow(-2*x+2,3)/2},mix=function(a,b,t){return a+(b-a)*t};
  var seed=7,rnd=function(){seed=(seed*16807)%2147483647;return seed/2147483647};
  var B=BLOCKS.map(function(p){var a=1e9,b=1e9,c=0,d=0;p.forEach(function(q){a=Math.min(a,q[0]);b=Math.min(b,q[1]);c=Math.max(c,q[0]);d=Math.max(d,q[1])});var o={cx:(a+c)/2,cy:(b+d)/2,w:c-a,h:d-b,path:new Path2D(),r:(rnd()-.5)*.9};p.forEach(function(q,i){o.path[i?'lineTo':'moveTo'](q[0]-o.cx,q[1]-o.cy)});o.path.closePath();return o});
  var LAND0=.98,LAND1=1.72,STOP=.55,END=3.45,run=0;
  function card(g,x,y,w,h,k,a){ // one skeleton post
    g.save();g.translate(x,y);g.globalAlpha=a;var r=w*.08,R=function(X,Y,W,H,q,f){g.fillStyle=f;g.beginPath();g.roundRect(X,Y,W,H,q);g.fill()};
    R(-w/2,-h/2,w,h,r,'#23262B');g.fillStyle='#59606B';g.beginPath();g.arc(-w*.36,-h*.40,w*.055,0,7);g.fill();R(-w*.27,-h*.425,w*.34,h*.02,3,'#59606B');R(-w*.27,-h*.385,w*.22,h*.016,3,'#3B4048');
    if(k%3)R(-w*.43,-h*.31,w*.86,h*.56,r*.6,k%2?'#474D57':'#363B43');else for(var i=0;i<6;i++)R(-w*.43,-h*.30+i*h*.085,w*[.84,.74,.86,.62,.80,.44][i],h*.03,4,'#454B55');
    R(-w*.43,h*.33,w*.10,h*.035,4,'#6B727E');R(-w*.29,h*.33,w*.16,h*.035,4,'#454B55');g.restore()}
  function play(){
    if(ov.hidden)return; // took too long to load: the page is already showing
    var me=++run,cv=ov.querySelector('canvas'),g=cv.getContext('2d'),line=ov.querySelector('p');
    var hero=document.querySelector('.hero img.mark');scrollTo(0,0);
    clearTimeout(window.introFallback);try{localStorage.setItem('flutter.intro_seen_at',JSON.stringify(Date.now()))}catch(e){}
    hero.style.visibility='hidden';document.documentElement.style.overflow='hidden';
    var W,H,dpr;function fit(){dpr=Math.min(2,devicePixelRatio||1);W=innerWidth;H=innerHeight;cv.width=W*dpr;cv.height=H*dpr}fit();
    var bh=Math.min(H*.36,W*.62*BH/BW,340),S0=bh/BH,cx=W/2,cy=H*.42;line.style.top=(cy+bh/2+Math.max(26,H*.04))+'px';
    var cw=Math.max(120,Math.min(210,W*.32)),ch=cw*1.3,gap=cw*.09,cols=Math.ceil(W/(cw+gap))+3,rows=Math.ceil(H/(ch+gap))+4,ANG=-.17;
    var cards=[];for(var i=0;i<cols;i++)for(var j=0;j<rows;j++)cards.push({x:(i-(cols-1)/2)*(cw+gap),y0:(j-(rows-1)/2)*(ch+gap)+(i%2)*ch*.5,k:i*5+j*3});
    var span=rows*(ch+gap),travel=H*2.1;
    var pos=function(c,t){var o=travel*(1-Math.pow(1-sg(0,STOP,t),1.9))+(t>STOP?-9*Math.exp(-(t-STOP)*14)*Math.sin((t-STOP)*52):0),y=((c.y0-o)%span+span*1.5)%span-span/2;return{x:cx+c.x*Math.cos(ANG)-y*Math.sin(ANG),y:H/2+c.x*Math.sin(ANG)+y*Math.cos(ANG)}};
    var order=cards.map(function(c){var p=pos(c,STOP+1);return{c:c,p:p,d:Math.hypot(p.x-cx,(p.y-cy)*.8)}}).sort(function(a,b){return a.d-b.d}),src=B.map(function(_,n){return order[n%Math.min(order.length,B.length)]}),taken=order.slice(0,Math.min(order.length,B.length)).map(function(o){return o.c});
    var t0=null,skip=false;var stop=function(){skip=true};ov.addEventListener('click',stop);addEventListener('keydown',stop);addEventListener('wheel',stop,{passive:true});addEventListener('touchmove',stop,{passive:true});
    function done(){if(me!==run)return;ov.hidden=true;hero.style.visibility='';document.documentElement.style.overflow='';removeEventListener('keydown',stop);removeEventListener('wheel',stop);removeEventListener('touchmove',stop)}
    function draw(t){
      g.setTransform(dpr,0,0,dpr,0,0);g.clearRect(0,0,W,H);
      // the feed
      var gone=ss(.62,1.05,t),fast=t<STOP?1-sg(0,STOP,t):0;
      if(gone<1)cards.forEach(function(c){if(t>.6&&taken.indexOf(c)>=0)return;var p=pos(c,t);if(p.y<-ch||p.y>H+ch||p.x<-cw||p.x>W+cw)return;g.save();g.translate(p.x,p.y);g.rotate(ANG);if(fast>.25){for(var q=0;q<4;q++)card(g,0,q*ch*.10*fast,cw,ch,c.k,(1-gone)*.30)}else card(g,0,0,cw,ch,c.k,1-gone);g.restore()});
      // the blocks
      var whole=t>=1.80,fly=io(sg(2.86,3.36,t));
      if(t>.6&&!whole)B.forEach(function(b,n){var land=mix(LAND0,LAND1,n/(B.length-1)),d=.42,k=sg(land-d,land,t),e=io(k),s=src[n],hx=cx+(b.cx-BW/2)*S0,hy=cy+(b.cy-BH/2)*S0,x=mix(s.p.x,hx,e),y=mix(s.p.y,hy,e)-Math.sin(Math.PI*e)*40,turn=Math.cos(Math.PI*e),pop=k>=1?1+.07*Math.exp(-(t-land)*20):1+.55*Math.sin(Math.PI*e);
        if(k<=0&&n>=taken.length)return;g.save();g.translate(x,y);
        if(turn>0){g.rotate(ANG*(1-e));g.scale(turn*mix(1,.5,e*2),mix(1,.5,e*2));card(g,0,0,cw,ch,s.c.k,1)}
        else{g.rotate(b.r*(1-e));g.scale(S0*pop*-turn,S0*pop);g.save();g.clip(b.path);g.drawImage(img,-b.cx,-b.cy,BW,BH);g.fillStyle='rgba(255,214,160,'+(.75*(1-sg(.5,1,e))).toFixed(3)+')';g.fill(b.path);g.restore();g.lineWidth=2.4;g.strokeStyle='rgba(20,9,3,'+(.85*(1-sg(1.66,1.8,t))).toFixed(3)+')';g.stroke(b.path)}
        g.restore()});
      if(whole){var r=hero.getBoundingClientRect(),k2=r.width/ICON,tx=r.left+(BX+BW/2)*k2,ty=r.top+(BY+BH/2)*k2,s2=mix(S0,k2,fly)*(1+.05*Math.exp(-(t-1.8)*11)),X=mix(cx,tx,fly),Y=mix(cy,ty,fly),w=BW*s2,h=BH*s2;
        var gl=g.createRadialGradient(X,Y,h*.1,X,Y,h*1.15),ga=.34*out(sg(1.8,2.2,t))*(1-fly);gl.addColorStop(0,'rgba(217,130,62,'+ga+')');gl.addColorStop(1,'rgba(217,130,62,0)');g.fillStyle=gl;g.fillRect(0,0,W,H);
        g.drawImage(img,X-w/2,Y-h/2,w,h);
        var q=sg(1.82,2.42,t);if(q>0&&q<1){var o=sheen;o.width=Math.ceil(w*dpr);o.height=Math.ceil(h*dpr);var z=o.getContext('2d');z.drawImage(img,0,0,o.width,o.height);z.globalCompositeOperation='source-in';var gx=mix(-.35,1.6,q)*o.width,lg=z.createLinearGradient(gx-o.width*.22,0,gx+o.width*.22,o.height*.3);lg.addColorStop(0,'rgba(255,238,210,0)');lg.addColorStop(.5,'rgba(255,238,210,.9)');lg.addColorStop(1,'rgba(255,238,210,0)');z.fillStyle=lg;z.fillRect(0,0,o.width,o.height);g.globalCompositeOperation='screen';g.drawImage(o,X-w/2,Y-h/2,w,h);g.globalCompositeOperation='source-over'}}
      var k=out(sg(2.0,2.4,t),4);line.style.opacity=sg(2.0,2.2,t)*(1-sg(2.8,2.98,t));line.style.transform='translate(-50%,'+((1-k)*22)+'px)';
      ov.style.background='rgba(10,10,11,'+(1-ss(2.92,3.36,t))+')'}
    var sheen=document.createElement('canvas');
    (function tick(now){if(me!==run)return;if(t0===null)t0=now;var t=(now-t0)/1000;if(skip||t>=END){draw(END);done();return}draw(t);requestAnimationFrame(tick)})(performance.now());
  }
  var ready=img.decode?img.decode():new Promise(function(ok){img.onload=ok});
  ready.then(play,function(){ov.hidden=true});
})();
