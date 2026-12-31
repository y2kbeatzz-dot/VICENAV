// Curated outbound links. No GTABase assets, locations, or database are copied.
const base='https://www.gtabase.com/gta-6/map/';
export const SOURCES=[
 {id:'all',name:'Full interactive game map',description:'All regions, locations and categories; mark places found on the map.',icon:'map',color:'#dcfb81',url:base+'?'},
 {id:'side-mission',name:'Side missions',description:'Open the side mission map in one tap.',icon:'flag',color:'#ff9cdc',url:base+'?feature=side-mission'},
 {id:'story-missions',name:'Story missions',description:'Spoiler-free story mission checklist and guide.',icon:'flag',color:'#f8b5ff',url:'https://www.gtabase.com/gta-6/missions/'},
 {id:'hidden-packages',name:'Hidden packages',description:'Find hidden collectibles.',icon:'gem',color:'#62e8f4',url:base+'?feature=hidden-packages'},
 {id:'stunt-jumps',name:'Stunt jumps',description:'Find jump locations.',icon:'route',color:'#ffb876',url:base+'?feature=stunt-jumps'},
 {id:'vehicle-spawn',name:'Vehicle spawns',description:'Find vehicles across Leonida.',icon:'car',color:'#62e8f4',url:base+'?feature=vehicle-spawn'},
 {id:'under-the-bridge',name:'Under the bridge',description:'Find bridge challenges.',icon:'route',color:'#ffb876',url:base+'?feature=under-the-bridge'},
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
