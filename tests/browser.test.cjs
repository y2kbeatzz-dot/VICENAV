const assert=require('node:assert/strict');
const {spawn}=require('node:child_process');
const {chromium}=require('playwright');
(async()=>{
 const server=spawn('python3',['-m','http.server','8765','--directory','www'],{stdio:'ignore'});let browser;
 try{
 await new Promise(r=>setTimeout(r,700));browser=await chromium.launch({headless:true,...(process.env.CHROMIUM_PATH?{executablePath:process.env.CHROMIUM_PATH}:{}),args:['--no-sandbox']});
 const page=await browser.newPage({viewport:{width:390,height:844},isMobile:true,hasTouch:true,deviceScaleFactor:1,reducedMotion:'reduce'});const nav=page.getByRole('navigation',{name:'Main navigation'});const errors=[];page.on('pageerror',e=>errors.push(e.message));
 await page.goto('http://127.0.0.1:8765');await page.waitForTimeout(350);
 assert.ok(await page.getByRole('heading',{name:'My map'}).isVisible());assert.ok(await page.getByRole('region',{name:'Interactive world map'}).isVisible());
 await page.locator('[data-action=addPin]').click();await page.keyboard.press('Enter');await page.locator('#pinName').fill('Personal ATM');await page.locator('#pinCategory').selectOption('service');await page.locator('[data-modal=createPin]').click();await page.locator('[data-action=complete]').click();assert.ok(await page.locator('[data-action=complete]').getByText('Undo').isVisible());
 await page.reload();await page.locator('#search').fill('Personal ATM');await page.locator('#searchResults').getByRole('button',{name:/Personal ATM/}).click();assert.ok(await page.locator('[data-action=complete]').getByText('Undo').isVisible());
 await page.locator('[data-action=back]').click();await page.locator('#packFile').setInputFiles('examples/fictional-map-pack.json');await page.getByRole('heading',{name:'Example Harbor'}).waitFor();
 await page.locator('#search').fill('Harbor task');await page.locator('#searchResults').getByRole('button',{name:/Harbor task/}).click();assert.equal(await page.locator('[data-action=route]').count(),0);await page.locator('[data-action=complete]').click();
 await page.reload();await page.getByRole('heading',{name:'Example Harbor'}).waitFor();await nav.getByRole('button',{name:'Missions',exact:true}).click();await page.locator('#panelContent').getByRole('button',{name:/Harbor task/}).click();assert.ok(await page.locator('[data-action=complete]').getByText('Undo').isVisible());
 await nav.getByRole('button',{name:'Reference',exact:true}).click();assert.equal(await page.getByRole('region',{name:'Interactive world map'}).count(),0);
 await page.evaluate(()=>window.VICENAVOpenSource=async url=>{window.__lastSource=url});
 await page.locator('[data-source=all]').click();assert.equal(await page.evaluate(()=>window.__lastSource),'https://www.gtabase.com/gta-6/map/?');
 await page.locator('[data-source=side-mission]').click();assert.equal(await page.evaluate(()=>window.__lastSource),'https://www.gtabase.com/gta-6/map/?feature=side-mission');await page.locator('.browse-menu summary').click();await page.locator('[data-source=atm]').click();assert.equal(await page.evaluate(()=>window.__lastSource),'https://www.gtabase.com/gta-6/map/?feature=atm');
 await nav.getByRole('button',{name:'Progress',exact:true}).click();await page.locator('#gameCheckName').fill('ATM near my character');await page.locator('#gameCheckForm button').click();assert.ok(await page.locator('.check-row').getByText('ATM near my character').isVisible());
 await page.locator('[data-check]').check();await page.reload();await nav.getByRole('button',{name:'Progress',exact:true}).click();assert.ok(await page.locator('[data-check]').isChecked());await page.locator('[data-check-filter=todo]').click();assert.equal(await page.locator('[data-check]').count(),0);await page.locator('[data-check-filter=done]').click();assert.equal(await page.locator('[data-check]').count(),1);await page.locator('#checkCategory').selectOption('Mission');assert.equal(await page.locator('[data-check]').count(),0);await page.locator('#checkCategory').selectOption('Location');assert.equal(await page.locator('[data-check]').count(),1);
 await nav.getByRole('button',{name:'Map',exact:true}).click();await page.locator('[data-action=toggleDemo]').click();await page.locator('.marker:visible').first().waitFor();assert.ok(await page.getByRole('region',{name:'Interactive world map'}).isVisible());
 await nav.getByRole('button',{name:'Missions',exact:true}).click();await page.locator('[data-action=demoQuests]').click();await page.locator('#panelContent').getByRole('button',{name:/First Light/}).click();
 await page.locator('[data-action=save]').click();await page.locator('[data-action=complete]').click();await page.locator('[data-action=route]').click();
 await page.locator('#routeToggle').click();assert.ok(await page.locator('#routeSteps').isVisible());await page.locator('#stopRoute').click();assert.ok(!(await page.locator('#routeBanner').isVisible()));
 await page.locator('#tilt').click();await page.locator('[data-pitch="0"]').click();assert.equal(await page.locator('#tiltValue').textContent(),'0°');
 await page.locator('#pitchRange').focus();await page.keyboard.press('ArrowRight');assert.equal(await page.locator('#tiltValue').textContent(),'1°');await page.locator('#tilt').click();
 await nav.getByRole('button',{name:'Saved',exact:true}).click();assert.equal(await page.locator('#panelContent').getByText('First Light').count(),1);
 await page.reload();await page.locator('[data-action=toggleDemo]').click();await nav.getByRole('button',{name:'Saved',exact:true}).click();assert.equal(await page.locator('#panelContent').getByText('First Light').count(),1);
 await page.locator('[data-action=addPin]').click();await page.keyboard.press('Enter');await page.locator('#pinName').fill('QA marker');await page.locator('[data-modal=createPin]').click();assert.equal(await page.locator('#panelContent').getByRole('heading',{name:'QA marker'}).count(),1);
 await nav.getByRole('button',{name:'Progress',exact:true}).click();assert.ok((await page.locator('.feature-card').first().innerText()).includes('100%'));await page.locator('.browse-menu summary').click();assert.ok((await page.locator('.stat').first().innerText()).includes('9%'));
 await nav.getByRole('button',{name:'Map',exact:true}).click();await page.locator('#search').fill('marina');assert.equal(await page.locator('#searchResults').getByText('South Marina').count(),1);await page.locator('#clearSearch').click();
 await page.locator('#filterBtn').click();await page.locator('[data-layer="mission"]').uncheck();await page.locator('[data-modal=apply]').click();assert.equal(await page.locator('.marker[aria-label$="Missions"]').count(),0);
 await page.setViewportSize({width:1366,height:850});await page.reload();await page.waitForTimeout(200);assert.ok((await page.locator('canvas').boundingBox()).width>700);assert.equal(errors.length,0);
 console.log('PASS: touch-size layout, map markers, routes, keyboard pitch, persistent saves, custom waypoints, completion, search, filters, desktop, reduced motion, no JS errors');
 }finally{await browser?.close();server.kill()}
})().catch(e=>{console.error(e);process.exitCode=1});
