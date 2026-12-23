// Plays the game at its web address, served from this folder, so nothing needs to be online.
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');const ROOT=path.join(__dirname,'..'),OUT=path.join(__dirname,'out/'),U='https://chi-olly.github.io/twelve-frames/';
let bad=0;const ok=(n,v)=>{if(!v)bad++;console.log(v?'ok  ':'FAIL',n)};
(async()=>{fs.mkdirSync(OUT,{recursive:true});const b=await chromium.launch(),x=await b.newContext({viewport:{width:1200,height:850}});
await x.route('**/*',r=>{const u=r.request().url();if(!u.startsWith(U))return r.abort();const f=path.join(ROOT,u.slice(U.length)||'index.html');return fs.existsSync(f)?r.fulfill({path:f}):r.fulfill({status:404})});
await x.addInitScript(()=>{navigator.canShare=()=>true;navigator.share=async d=>{window.shared=[d.files[0].type,d.text]}});
const p=await x.newPage();p.setDefaultTimeout(10000);p.on('pageerror',e=>ok('page error '+e.message,false));const S=e=>p.evaluate(e);
await p.goto(U);ok('link preview picture exists',fs.existsSync(path.join(ROOT,(await p.getAttribute('[property="og:image"]','content')).slice(U.length))));
ok('no saved roll at first',!await p.isVisible('#resume'));await p.click('#brief1');ok('five critics listed',await p.locator('#route .wants li').count()==5);await p.click('#begin');
await p.click('[data-z="2"]');await p.keyboard.press('Space');await p.waitForTimeout(200);ok('space shoots after a zoom click',await S(()=>twelve.S.roll.length)==1);
await p.click('#next');ok('leaving early asks',await S(()=>twelve.S.leg)==0);await p.click('#next');ok('second press leaves',await S(()=>twelve.S.leg)==1);
await p.reload();await p.click('#resume');ok('roll survives a reload',await S(()=>twelve.S.roll.length==1&&twelve.S.leg==1&&twelve.S.screen=='shoot'));
await S(()=>{const f=(p,t,x,y,z)=>({p,t,x,y,z,s:0});twelve.S={screen:'end',brief:1,route:[0,1,2],leg:2,seed:0,arg:null,roll:[f(0,2,720,738,2),f(0,8,330,560,1),f(0,25,800,500,0),f(1,15,880,560,1),f(2,20,1110,585,1),f(2,7,548,588,2)],cut:[0,1,2,4,5]};twelve.go('end')});
await p.click('#mkprint');await p.waitForFunction(()=>document.getElementById('printed').naturalWidth==1080);
const [d]=await Promise.all([p.waitForEvent('download'),p.click('#keep')]);await d.saveAs(OUT+'strip.png');ok('strip downloads',d.suggestedFilename()=='twelve-frames-strip.png'&&fs.statSync(OUT+'strip.png').size>1e5);
await p.click('#send');const sh=await S(()=>window.shared);ok('share sends picture and link',sh&&sh[0]=='image/png'&&sh[1].includes(U));
await p.reload();ok('verdict survives a reload',(await p.textContent('#resume')).includes('verdict'));
await S(()=>localStorage.setItem('twelve-roll','{"roll":[1]}'));await p.reload();ok('broken save is ignored',!await p.isVisible('#resume'));
await b.close();process.exit(bad?1:0)})().catch(e=>{console.log(e);process.exit(1)});
