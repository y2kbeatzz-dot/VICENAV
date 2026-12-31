import { Browser } from '@capacitor/browser';
import { isSourceUrl } from '../www/sources.js';
window.VICENAVOpenSource=async url=>{
 if(!isSourceUrl(url))throw new Error('Unapproved map source');
 await Browser.open({url,presentationStyle:'fullscreen',toolbarColor:'#201529'});
};
import '../www/app.js';

window.VICENAVNative=true;
// Open the unfiltered provider map on each cold app start; closing returns to the companion.
requestAnimationFrame(()=>window.VICENAVOpenSource('https://www.gtabase.com/gta-6/map/?').catch(()=>{}));
