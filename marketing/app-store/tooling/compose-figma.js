await figma.setCurrentPageAsync(await figma.getNodeByIdAsync('2:5'));
await Promise.all(['Bold','Regular','Semi Bold'].map(style=>figma.loadFontAsync({family:'Inter',style})));
const created=[];const frames=[];const parts=[];
const variables={};for(const [name,id] of Object.entries({cream:'VariableID:2:7',surface:'VariableID:2:8',ink:'VariableID:2:9',orange:'VariableID:2:10',peach:'VariableID:2:11',secondary:'VariableID:2:12',green:'VariableID:2:13'})){variables[name]=await figma.variables.getVariableByIdAsync(id);}
const paint=name=>figma.variables.setBoundVariableForPaint({type:'SOLID',color:{r:0,g:0,b:0}},'color',variables[name]);
const master=await figma.getNodeByIdAsync('4:7');const phoneMaster=await figma.getNodeByIdAsync('6:2');const badgeMaster=await figma.getNodeByIdAsync('4:10');
const specs=[
 ['01 / Your training','Your training,\nclearly tracked.','Your routine. Your next workout.','cream',110,700,930,false],
 ['02 / Every set','Make every\nset count.','Record reps. Keep your targets in view.','peach',310,710,930,false],
 ['03 / Visible progress','See your progress\ntake shape.','Insights from your recorded workouts.','cream',300,760,930,true],
 ['04 / Your routine','Build your routine,\nyour way.','Your exercises. Your sets. Your notes.','peach',310,740,900,false],
 ['05 / Your lifts','Follow the lifts\nthat matter.','Explore estimated 1RM over time.','ink',230,780,930,true],
 ['06 / Your history','Your workouts,\nworth remembering.','Revisit your sets, notes, and session details.','cream',310,780,900,true]
];
function rect(parent,name,x,y,w,h,fill,r=0){const n=figma.createRectangle();created.push(n.id);parent.appendChild(n);n.name=name;n.x=x;n.y=y;n.resize(w,h);n.cornerRadius=r;n.fills=fill?[paint(fill)]:[];return n;}
function label(parent,name,chars,x,y,w,size,color){const t=figma.createText();created.push(t.id);parent.appendChild(t);t.name=name;t.fontName={family:'Inter',style:'Semi Bold'};t.fontSize=size;t.characters=chars;t.textAutoResize='HEIGHT';t.resize(w,60);t.x=x;t.y=y;t.fills=[paint(color)];return t;}
for(let i=0;i<specs.length;i++){
 const [name,headline,sub,bg,px,py,pw,pro]=specs[i];
 const f=figma.createFrame();created.push(f.id);f.name=name;f.x=80+i*1440;f.y=80;f.resize(1320,2868);f.fills=[paint(bg)];f.clipsContent=true;f.exportSettings=[{format:'PNG',constraint:{type:'SCALE',value:1}}];frames.push(f.id);
 const dark=bg==='ink';label(f,'Brand / category','SUMMIT  /  WORKOUT TRACKER',96,100,1128,32,dark?'cream':'ink');
 const header=master.createInstance();created.push(header.id);f.appendChild(header);header.name='Message';header.x=96;header.y=218;
 const ht=header.findOne(n=>n.type==='TEXT'&&n.name==='Headline');const st=header.findOne(n=>n.type==='TEXT'&&n.name==='Supporting copy');
 ht.characters=headline;ht.fills=[paint(dark?'cream':'ink')];st.characters=sub;st.fills=[paint(dark?'cream':'secondary')];created.push(ht.id,st.id);
 const contour=figma.createNodeFromSvg(`<svg width="1320" height="2868" xmlns="http://www.w3.org/2000/svg"><g fill="none" stroke="${dark?'#FF7417':'#D1BA9C'}" stroke-width="3" opacity="0.36"><path d="M-160 1760 C380 850 1120 850 1500 1680 S1800 2960 650 3190"/><path d="M-190 1850 C300 1040 1060 1010 1430 1750 S1650 2860 650 3060"/><path d="M-160 1980 C330 1200 1010 1190 1330 1890 S1540 2790 700 2940"/><path d="M-100 2110 C390 1440 1030 1400 1210 2050 S1320 2740 760 2820"/></g></svg>`);created.push(contour.id);f.appendChild(contour);contour.name='Alpine / editable contour lines';contour.x=0;contour.y=0;
 // A large quiet halo gives depth without simulated data graphics.
 const halo=figma.createEllipse();created.push(halo.id);f.appendChild(halo);halo.name='Atmosphere / sunlit halo';halo.resize(1450,1450);halo.x=-200;halo.y=1080;halo.fills=[paint('orange')];halo.opacity=dark?0.10:0.08;
 const phone=phoneMaster.createInstance();created.push(phone.id);f.appendChild(phone);phone.name='Product / authentic iPhone capture';phone.rescale(pw/1360);phone.x=px;phone.y=py;
 const screen=phone.findOne(n=>n.name==='Screen / authentic capture');created.push(screen.id);
 let badge=null;if(pro){badge=badgeMaster.createInstance();created.push(badge.id);f.appendChild(badge);badge.name='Required / purchase disclosure';badge.x=96;badge.y=618;const t=badge.findOne(n=>n.type==='TEXT');t.fills=[paint(dark?'cream':'ink')];created.push(t.id);}
 const part={frame:f.id,phone:phone.id,screen:screen.id,header:header.id,badge:badge?.id};
 if(i===0){const mascot=rect(f,'Brand / flexing mascot',970,2135,330,330,null);part.mascot=mascot.id;}
 if(i===1){const inset=rect(f,'Detail / recorded & pending sets',96,1750,1128,850,null,52);inset.effects=[{type:'DROP_SHADOW',color:{r:0.12,g:0.09,b:0.06,a:0.16},offset:{x:0,y:28},radius:48,spread:0,visible:true,blendMode:'NORMAL'}];part.inset=inset.id;}
 if(i===2){const inset=rect(f,'Detail / supported estimated 1RM insight',80,1795,1160,600,null,50);inset.effects=[{type:'DROP_SHADOW',color:{r:0.12,g:0.09,b:0.06,a:0.18},offset:{x:0,y:26},radius:48,spread:0,visible:true,blendMode:'NORMAL'}];part.inset=inset.id;}
 if(i===3){const inset=rect(f,'Detail / custom plan workout list',70,1840,730,805,null,44);inset.effects=[{type:'DROP_SHADOW',color:{r:0.12,g:0.09,b:0.06,a:0.16},offset:{x:0,y:28},radius:48,spread:0,visible:true,blendMode:'NORMAL'}];part.inset=inset.id;}
 if(i===5){const inset=rect(f,'Detail / completed Push Day',70,1870,850,745,null,44);inset.effects=[{type:'DROP_SHADOW',color:{r:0.12,g:0.09,b:0.06,a:0.16},offset:{x:0,y:28},radius:48,spread:0,visible:true,blendMode:'NORMAL'}];part.inset=inset.id;}
 parts.push(part);
}
return {createdNodeIds:created,frames,parts};
