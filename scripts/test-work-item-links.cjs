const fs=require('fs'),path=require('path'),assert=require('assert');
process.chdir(path.resolve(__dirname,'..'));
const {JSDOM}=require('jsdom'),coffee=require('coffeescript');
const dom=new JSDOM('<body></body>',{url:'http://localhost/project/demo/wiki/home',runScripts:'outside-only'}),w=dom.window;
w.eval(fs.readFileSync('node_modules/angular/angular.js','utf8'));
const app=w.angular.module('taigaComponents',[]),opened=[],resolved=[];let errors=0,normal=0,pending;
app.value('tgProjectService',{project:{get:()=> 'demo'}}).value('tgDetailPopup',{open:(route,options)=>opened.push({route,options})}).value('$tgConfirm',{notify:()=>errors++});
app.factory('$tgRepo',['$q',q=>({resolve:args=>{resolved.push(args);pending=q.defer();return pending.promise;}})]);
w.eval(coffee.compile(fs.readFileSync('app/modules/components/detail/detail-links.coffee','utf8')));
const injector=w.angular.injector(['ng','taigaComponents']),root=injector.get('$rootScope');
w.document.addEventListener('click',e=>{normal++;e.preventDefault();});
function click(href,attrs='',options={}){const box=w.document.createElement('div');box.innerHTML=`<a href="${href}" ${attrs}><span>Link</span></a>`;w.document.body.append(box);const e=new w.MouseEvent('click',{bubbles:true,cancelable:true,button:0,...options});box.querySelector('span').dispatchEvent(e);root.$digest();box.remove();return e;}
for(const type of ['us','task','issue','epic']){
 const count=opened.length;click(`/project/demo/${type}/94`,'target="_blank"');assert.equal(opened.length,count+1);assert.equal(normal,0);
 click(`/project/demo/t/95`);assert.equal(opened.length,count+1);pending.resolve({[type]:123});root.$digest();assert.equal(opened.length,count+2);assert.equal(opened.at(-1).route,opened.at(-2).route);assert.equal(opened.at(-1).options.ref,95);
}
click('/us/94');assert.equal(opened.at(-1).options.project,'demo');
click('/project/other/t/95');assert.equal(resolved.at(-1).pslug,'other');pending.resolve({task:1});root.$digest();assert.equal(opened.at(-1).options.project,'other');
const count=opened.length;
for(const options of [{ctrlKey:true},{metaKey:true},{shiftKey:true},{altKey:true},{button:1},{button:2}])click('/us/94','',options);
click('https://example.com/project/demo/us/94');click('/project/demo/wiki/home');click('/us/94','download');click('/us/94','contenteditable="true"');assert.equal(opened.length,count);assert.equal(normal,10);
click('/t/95');const stale=pending;click('/task/94');stale.resolve({task:1});root.$digest();assert.equal(opened.at(-1).options.ref,94);
click('/t/95');pending.reject();root.$digest();assert.equal(errors,1);
root.$destroy();dom.window.close();console.log('PASS: page/reference links for four types, target=_blank interception, project resolution, modifiers/external/editor/download exclusions, stale lookup and errors');
