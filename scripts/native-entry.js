import { Browser } from '@capacitor/browser';
import { isSourceUrl } from '../www/sources.js';
window.VICENAVOpenSource=async url=>{
 if(!isSourceUrl(url))throw new Error('Unapproved map source');
 await Browser.open({url,presentationStyle:'fullscreen',toolbarColor:'#10262d'});
};
import '../www/app.js';
