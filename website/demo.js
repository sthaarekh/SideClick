const actions = {
  'Go Back':['#147efb','M19 12H5m7-7-7 7 7 7'],
  'Go Forward':['#13af79','M5 12h14m-7-7 7 7-7 7'],
  'Mission Control':['#8655ef','M2 4h20v7H2zM2 14h9v6H2zM14 14h8v6h-8z'],
  'Spotlight':['#ef8724','M16 16l6 6M18 10a8 8 0 1 1-16 0 8 8 0 1 1 16 0'],
  'Screenshot':['#ef4872','M3 8h18v12H3zM8 8l2-4h4l2 4M15 14a3 3 0 1 1-6 0 3 3 0 1 1 6 0'],
  'Copy':['#147efb','M8 8h13v13H8zM5 16H3V3h13v2']
}
document.querySelectorAll('select').forEach((select,i)=>{
  for(const name of Object.keys(actions)) select.add(new Option(name))
  select.selectedIndex=i
  const display=document.createElement('span')
  select.before(display)
  display.style.display='contents'
  function render(){
    const [color,path]=actions[select.value]
    display.innerHTML='<svg aria-hidden="true" style="background:'+color+'" viewBox="0 0 24 24"><path d="'+path+'"/></svg>'+select.value
  }
  select.onchange=render
  render()
})
const dialog=document.querySelector('dialog')
document.querySelectorAll('#install p').forEach(p=>dialog.querySelector('div').append(p.cloneNode(true)))
document.querySelectorAll('[download]').forEach(a=>a.onclick=()=>dialog.showModal())
document.querySelector('.require').onclick=()=>document.querySelector('#install').open=true

// Seeded ridgelines keep the same landscape when the viewport changes.
function landscape(canvas){
  const ctx=canvas.getContext('2d')
  let seed=347
  const random=()=> (seed=seed*16807%2147483647)/2147483647
  const w=canvas.clientWidth,h=canvas.clientHeight
  const scale=Math.min(2,devicePixelRatio)
  canvas.width=w*scale
  canvas.height=h*scale
  ctx.scale(scale,scale)
  const unit=Math.min(h,w*1.5)
  const glow=ctx.createRadialGradient(w*.66,h*.63,0,w*.66,h*.63,h*.5)
  glow.addColorStop(0,'#fff5ce')
  glow.addColorStop(1,'#fff8ec00')
  ctx.fillStyle=glow
  ctx.fillRect(0,0,w,h)
  function pine(x,y,size){
    ctx.beginPath()
    ctx.moveTo(x,y-size)
    for(const sign of [-1,1]){
      ctx.moveTo(x,y-size)
      for(let j=1;j<32;j++){
        const dx=sign*size*(j+4)*(.002+random()*.003)
        ctx.lineTo(x+dx,y-size+j*size/31)
        ctx.lineTo(x+dx*.3,y-size+(j-2)*size/31)
      }
      ctx.lineTo(x,y+2)
      ctx.closePath()
    }
    ctx.fill()
  }
  const colors=['#aacad9','#85b4c9','#649db7','#42819b','#28677e','#12465b','#072d3e']
  colors.forEach((color,i)=>{
    const ridge=[]
    const top=.49+i*.083
    const gradient=ctx.createLinearGradient(0,h*top,0,h*(top+.22))
    gradient.addColorStop(0,color)
    gradient.addColorStop(1,i<5?'#b9d9e4':color)
    ctx.fillStyle=gradient
    const phases=Array.from({length:9},()=>random()*6.28)
    ctx.beginPath()
    ctx.moveTo(0,h)
    for(let x=0;x<=w;x++){
      const t=x/w
      const noise=phases.reduce((v,p,n)=>v+Math.sin(p+t*12*2**n)*.039*.57**n,0)
      const y=h*(top+.12*(1-Math.abs(2*t-1))+noise*Math.min(1,w/h)+(i%2?1:-1)*.085*(t-.5))
      ridge.push(y)
      ctx.lineTo(x,y)
    }
    ctx.lineTo(w,h)
    ctx.fill()
    if(i>1)for(let x=0;x<w;x+=1+random()*i*.45){
      pine(x,ridge[Math.floor(x)]+2,unit*.003*2**(i-2)*(.3+random()**2*1.9))
    }
  })
}
const observer = new ResizeObserver(entries => {
  for (const entry of entries) landscape(entry.target)
})
document.querySelectorAll('.hero canvas, .support canvas').forEach(canvas => observer.observe(canvas))
