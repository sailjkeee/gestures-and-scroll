const demo = document.querySelector('.device')
const shortcut = demo.querySelector('.chord')
const keys = demo.querySelectorAll('button')
const result=demo.querySelector('[role=status]')
for(const key of keys){
  key.addEventListener('click',()=>{
    for(const k of keys) k.setAttribute('aria-pressed',String(key===k))
    demo.dataset.motion=key.dataset.mode
    const names=key.dataset.keys.split('+')
    shortcut.replaceChildren(...names.map(name=>{
      const tag=document.createElement('kbd')
      tag.textContent=name
      return tag
    }))
    result.textContent = key.dataset.explanation
    if(!matchMedia('(prefers-reduced-motion: reduce)').matches){
      for(const path of demo.querySelectorAll('.ink path,.ink .end,.touch i')){
        for(const a of path.getAnimations()) { a.currentTime=0; a.play() }
      }
    }
  })
}
const panels = Array.from(document.querySelectorAll('.features details'))
const preview = document.querySelector('.window img')
for(const panel of panels) panel.addEventListener('toggle',()=>{
  if (!panel.open) return
  for(const other of panels) if(other!==panel) other.open=false
  preview.src=panel.dataset.shot
  preview.alt=panel.dataset.alt
})
