(()=>{const canvas=document.getElementById('earthCanvas');if(!canvas)return;
const THREE_URL='https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.min.js';
const load=()=>new Promise((resolve,reject)=>{if(window.THREE)return resolve();const s=document.createElement('script');s.src=THREE_URL;s.onload=resolve;s.onerror=reject;document.head.appendChild(s)});
const start=async()=>{try{
await load();const THREE=window.THREE;
const renderer=new THREE.WebGLRenderer({canvas,alpha:true,antialias:true});
renderer.setPixelRatio(Math.min(window.devicePixelRatio||1,2));
const scene=new THREE.Scene();const camera=new THREE.PerspectiveCamera(32,1,.1,100);camera.position.z=5.25;
const root=new THREE.Group();scene.add(root);
const globeRadius=1.42;
const ocean=new THREE.Mesh(new THREE.SphereGeometry(globeRadius,128,96),new THREE.MeshPhongMaterial({color:0x211916,shininess:5,specular:0x49352d}));
root.add(ocean);
const landCanvas=document.createElement('canvas');landCanvas.width=4096;landCanvas.height=2048;
const ctx=landCanvas.getContext('2d');ctx.clearRect(0,0,4096,2048);
ctx.strokeStyle='rgba(222,195,163,.78)';ctx.lineWidth=1.5;ctx.fillStyle='rgba(201,171,137,.86)';
const project=p=>[(p[0]+180)/360*4096,(90-p[1])/180*2048];
const drawRing=ring=>{ctx.beginPath();ring.forEach((p,i)=>{const q=project(p);if(i===0)ctx.moveTo(q[0],q[1]);else ctx.lineTo(q[0],q[1])});ctx.closePath();ctx.fill();ctx.stroke()};
const response=await fetch('assets/ne_110m_land.geojson');if(!response.ok)throw new Error('Could not load Natural Earth geography');
const geo=await response.json();geo.features.forEach(f=>{const geom=f.geometry;if(!geom)return;if(geom.type==='Polygon')geom.coordinates.slice(0,1).forEach(drawRing);if(geom.type==='MultiPolygon')geom.coordinates.forEach(poly=>poly.slice(0,1).forEach(drawRing))});
const texture=new THREE.CanvasTexture(landCanvas);texture.colorSpace=THREE.SRGBColorSpace;texture.anisotropy=renderer.capabilities.getMaxAnisotropy();
const land=new THREE.Mesh(new THREE.SphereGeometry(globeRadius+.009,128,96),new THREE.MeshPhongMaterial({map:texture,transparent:true,depthWrite:false,shininess:3}));
root.add(land);
const grid=new THREE.Mesh(new THREE.SphereGeometry(globeRadius+.016,48,32),new THREE.MeshBasicMaterial({color:0xb58b70,wireframe:true,transparent:true,opacity:.16}));
root.add(grid);
scene.add(new THREE.AmbientLight(0xbba18b,.72));
const key=new THREE.DirectionalLight(0xe8c7a6,1.2);key.position.set(-3,2,4);scene.add(key);
const rim=new THREE.DirectionalLight(0x8c3d38,.6);rim.position.set(3,-1,-3);scene.add(rim);
const resize=()=>{const w=Math.max(1,canvas.clientWidth||560),h=Math.max(1,canvas.clientHeight||560);renderer.setSize(w,h,false);camera.aspect=w/h;camera.updateProjectionMatrix()};
if('ResizeObserver'in window)new ResizeObserver(resize).observe(canvas);else window.addEventListener('resize',resize);resize();
// Solar-time meridian: longitude whose local mean solar time is 21:00 faces the viewer.
// Three.js' equirectangular sphere places -90° longitude at the centre when rotation is zero.
const syncToNinePm=()=>{const now=new Date();const utcSeconds=now.getUTCHours()*3600+now.getUTCMinutes()*60+now.getUTCSeconds()+now.getUTCMilliseconds()/1000;let longitude=(21*3600-utcSeconds)/240;longitude=((longitude+180)%360+360)%360-180;const frontFacingLongitude=-90;root.rotation.y=THREE.MathUtils.degToRad(frontFacingLongitude-longitude)};
syncToNinePm();setInterval(syncToNinePm,1000);
const render=()=>{renderer.render(scene,camera);requestAnimationFrame(render)};render();
}catch(e){console.error('METAiculous globe:',e);canvas.classList.add('globe-fallback')}};
start()})();