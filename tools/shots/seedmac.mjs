import * as fx from './fixtures.mjs';
const base='http://127.0.0.1:8090'; const abs=(s)=>(s&&s.startsWith('/')?base+s:s); const id='11111111-2222-3333-4444-555555555555';
const hex=(o)=>Buffer.from(JSON.stringify(o)).toString('hex'); const now=Date.now()/1000-978307200;
const live=(s)=>({kind:'live',streamId:String(s.stream_id),name:s.name,icon:abs(s.stream_icon),num:String(s.num),added:0});
const movie=(s)=>({kind:'movie',streamId:String(s.stream_id),name:s.name,icon:abs(s.stream_icon),ext:'mp4',added:Number(s.added)||0});
const series=(s)=>({kind:'series',streamId:String(s.series_id),name:s.name,icon:abs(s.cover),added:0});
const eps=(n)=>Object.entries(fx.seriesInfo(n).episodes).filter(([s])=>s!=='0').flatMap(([,l])=>l); const rank=(e)=>Number(e.season)*100000+Number(e.episode_num);
const ep=(n,e)=>{const s=fx.find('series',n);return{kind:'episode',streamId:String(e.id),name:e.title,ext:'mp4',seriesId:String(n),seriesName:s.name,cover:abs(s.cover),season:Number(e.season),episode:Number(e.episode_num),added:0}};
const e2=ep(8002,eps(8002)[3]); const p={}; const put=(i,pos,ago)=>{p[i.kind+':'+i.streamId]={item:i,position:pos,duration:660,updated:now-ago}};
put(e2,200,10); [3,40,77].forEach((n,i)=>put(movie(fx.movies[n]),220+i*70,100+i));
const e3=eps(8003); const data={favourites:[...fx.live.slice(0,8).map(live),...fx.series.slice(3,12).map(series),...fx.movies.slice(10,18).map(movie)],recentChannels:fx.live.slice(4,14).map(live),progress:p,watched:['episode:'+e3.at(-2).id],recentVOD:[ep(8003,e3.at(-2))]};
const ne=Object.fromEntries([8003,8005].map((n)=>[n,{b:rank(eps(n).at(-2)),t:rank(eps(n).at(-2)),f:0,m:1,c:1,n:[]}]));
console.log(`D="$HOME/Library/Application Support/YM Player"; mkdir -p "$D"; cat > "$D/account-${id}.json" <<'X'\n${JSON.stringify(data)}\nX
defaults write com.ymplayer.mac accounts -data ${hex([{id,name:'Demo',server:base,user:'demo',pass:'demo'}])}
defaults write com.ymplayer.mac currentAccount ${id}; defaults write com.ymplayer.mac tourDone -bool true; defaults write com.ymplayer.mac appearance -int 2; defaults write com.ymplayer.mac cloudSync -bool false
defaults write com.ymplayer.mac neweps.${id} -data ${hex(ne)}`);
