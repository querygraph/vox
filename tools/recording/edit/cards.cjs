const {chromium,fs,path}=require('../connect.cjs')
const root=process.cwd(), cover=process.env.HOME+'/src/vox/cover/vox-headboard.png'
const url='data:image/png;base64,'+fs.readFileSync(cover).toString('base64')
;(async()=>{
 const b=await chromium.launch({headless:true})
 const p=await b.newPage({viewport:{width:1920,height:960}})
 for(const k of ['title','end']){
    const last=k==='end'
    const card=`<!doctype html><style>
    body{margin:0;background:#03293c;color:#fcf9ef;font:34px "Avenir Next",sans-serif;}
    img{display:block;width:1920px;height:640px}
    h1{font:700 91px/1.05 Georgia,serif;letter-spacing:-2.8px;margin:12px 0 0}
    .line{margin:53px 82px 0;display:flex;justify-content:space-between;align-items:center;color:#ffbf45;font-size:28px;font-weight:650;letter-spacing:4px;text-transform:uppercase}
    .by{color:#cfe6ec;font-size:26px;letter-spacing:.7px;font-weight:500;text-transform:none}
    main{margin:0 82px}p{margin:17px 0 0;color:#d1e4ee;font-size:36px}
    </style><img src="${url}">
    <div class="line"><span>${last?'The Vox Guide':'Vox 0.7.1  /  Verified OxCaml'}</span><span class="by">QueryGraph</span></div>
    <main><h1>${last?'Try the search rule yourself':'TypeSec from scratch'}</h1>
    <p>${last?'firstpair.org/read/vox/#typesec-from-scratch':'Verify a vault search in Visual Studio Code'}</p></main>`
    await p.setContent(card)
    await p.evaluate(()=>document.fonts.ready)
    await p.screenshot({path:'edit/'+k+'.png'})
 }
 await b.close()
})().catch(e=>{console.error(e);process.exit(1)})
