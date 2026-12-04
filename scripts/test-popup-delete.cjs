const fs=require('fs'),path=require('path'),assert=require('assert');
process.chdir(path.resolve(__dirname,'..'));
const {JSDOM}=require('jsdom'),coffee=require('coffeescript'),jade=require('jade');
const dom=new JSDOM('<body></body>',{url:'http://localhost/',runScripts:'outside-only'}),w=dom.window;
w.$=require('jquery')(w);w.eval(fs.readFileSync('node_modules/angular/angular.js','utf8'));
let directive;w.module={directive:(name,args)=>{directive=args.at(-1);}};
let source=fs.readFileSync('app/coffee/modules/common/components.coffee','utf8');
source=source.slice(source.indexOf('DeleteButtonDirective ='),source.indexOf('#############################################################################\n## Common list'));
w.eval(coffee.compile(source));
const injector=w.angular.injector(['ng']),root=injector.get('$rootScope'),q=injector.get('$q');
let confirmation,removal,removed=0,closed=0,navigated=0,failed=0,finished=[];
const d=directive({error:message=>{throw Error(message);}}, {remove:()=>{removed++;removal=q.defer();return removal.promise;}}, {askOnDelete:()=>{confirmation=q.defer();return confirmation.promise;},notify:()=>failed++},{path:url=>{assert.equal(url,'/board');navigated++;}},{get:()=>'<button class="button-delete"></button>'});
function fixture(popup){const scope=root.$new();scope.detailPopup=popup;scope.onDetailDeleted=()=>{closed++;return true;};scope.onDeleteGoToUrl='/board';const el=w.$("<div>"+d.template+"</div>");d.link(scope,el,{onDelete:'detailPopup && onDetailDeleted()',onDeleteTitle:'Delete',onDeleteGoToUrl:'onDeleteGoToUrl'},{$modelValue:{subject:'Example'}});return {scope,el};}
const popup=fixture(true);popup.el.find('button').trigger('click');assert.equal(removed,0,'confirmation required');
confirmation.resolve({finish:value=>finished.push(value)});root.$digest();assert.equal(removed,1);assert.equal(closed,0);
removal.resolve();root.$digest();assert.equal(closed,1);assert.equal(navigated,0);
const page=fixture(false);page.el.find('button').trigger('click');confirmation.resolve({finish:()=>{}});root.$digest();removal.resolve();root.$digest();assert.equal(navigated,1);
const error=fixture(true);error.el.find('button').trigger('click');confirmation.resolve({finish:value=>finished.push(value)});root.$digest();removal.reject();root.$digest();assert.equal(closed,1);assert.equal(failed,1);assert.equal(finished.at(-1),false);
for(const [folder,file,type] of [['epic','epic-metadata','epic'],['us','us-metadata','us'],['task','task-metadata','task'],['issue','issue-metadata','issue']]){
 const template=fs.readFileSync(`app/partials/${folder}/${file}.jade`,'utf8');
 const name={epic:'epicSettings',us:'storySettings',task:'taskSettings',issue:'issueSettings'}[type];
 const rendered=jade.render(template+'\n+'+name+'()');
 const container=w.document.createElement('div');container.innerHTML=rendered;
 const button=container.querySelector('tg-delete-button');assert(button,type);assert(!button.hasAttribute('ng-if'),type+' visible in popup');assert.equal(button.getAttribute('tg-check-permission'),'delete_'+type);assert.equal(button.getAttribute('on-delete'),'detailPopup && onDetailDeleted()');
}
for(const f of ['app/modules/components/detail/detail-popup.coffee','app/coffee/modules/tasks/detail-lightbox.coffee'])coffee.compile(fs.readFileSync(f,'utf8'));
for(const x of [popup,page,error])x.scope.$destroy();dom.window.close();
console.log('PASS: all four popup delete buttons retain permissions; confirmation precedes deletion; success closes popup or navigates page; failure keeps popup open');
