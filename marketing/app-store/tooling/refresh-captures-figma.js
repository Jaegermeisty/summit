// Run through figma-use in the existing marketing file after uploading refreshed captures.
// Replace this array with the nine imageHash values from the Capture Library, in capture order.
const CAPTURE_HASHES = ["17894cf156b8cfad469ea35b6a531dc2e94346ad","5c0405a21367fac06d44e1de3957ea87ca29b774","78f0a5017829f8082cbae1bddc3ac9b864ed0eda","a0994f4a0b7f0b8bd5aa4c1ae330671edb841db6","189b1adec6c5bd1be825aa089d3a3bad5824f8ad","66325de096371179d6deed7e9c3720b263741e21","53c1b4e628994f9914b41de84cf7d4f6f3ec6942","604e6166e36bdb1085b7fa4cb3e2c5f96eda65cc","e2fe05256139f238ea57cfe6b134e3f80b16d0b6"];
await figma.setCurrentPageAsync(await figma.getNodeByIdAsync('2:5'));
const images = [
 ['I7:15;6:3',0],['I7:31;6:3',1],['I7:47;6:3',2],['I7:65;6:3',3],['I7:98;6:3',5],
 ['11:30',1],['11:32',2],['11:34',6],['11:36',7],['11:38',4],['11:40',4],['7:18',8]
];
const mutatedNodeIds=[];
for (const [id,index] of images) {
 const node = await figma.getNodeByIdAsync(id);
 if (!node || !('fills' in node)) throw new Error('Missing image layer: '+id);
 node.fills=[{type:'IMAGE',imageHash:CAPTURE_HASHES[index],scaleMode:id==='7:18'?'FIT':'FILL'}];
 mutatedNodeIds.push(id);
}
return {mutatedNodeIds};
