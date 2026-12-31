// Curated outbound links. No GTABase assets, locations, or database are copied.
const base='https://www.gtabase.com/gta-6/map/';
export const SOURCES=[
 {id:'all',name:'Full interactive game map',description:'Browse the complete map on GTABase.',icon:'map',color:'#dcfb81',url:base+'?'},
 {id:'atm',name:'ATMs',description:'Find cash deposit locations.',icon:'wallet',color:'#f7cf74',url:base+'?feature=atm'},
 {id:'towable-atm',name:'Towable ATMs',description:'Browse the separate in-game towable ATM category.',icon:'store',color:'#ff927d',url:base+'?feature=towable-atm'},
 {id:'easter-eggs',name:'Easter eggs',description:'Discover hidden references and secrets.',icon:'spark',color:'#bca6ff',url:base+'?feature=easter-eggs'},
 {id:'standout-vehicle',name:'Standout vehicles',description:'Find unusual vehicles on the game map.',icon:'car',color:'#64e3cb',url:base+'?feature=standout-vehicle'},
 {id:'magazine',name:'Magazines and comics',description:'Find collectible reading items.',icon:'gem',color:'#bca6ff',url:base+'?feature=magazine'},
 {id:'style-magazine',name:'Style magazines',description:'Browse style magazine locations.',icon:'gem',color:'#bca6ff',url:base+'?feature=style-magazine'},
 {id:'bar',name:'Bars',description:'Find social venues in the game.',icon:'store',color:'#f7cf74',url:base+'?feature=bar'}
];
export function sourceById(id){return SOURCES.find(s=>s.id===id)}
export function isSourceUrl(url){return SOURCES.some(s=>s.url===url)}
