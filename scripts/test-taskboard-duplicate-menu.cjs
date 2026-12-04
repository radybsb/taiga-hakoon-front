const fs=require('fs'),path=require('path'),assert=require('assert');
process.chdir(path.resolve(__dirname,'..'));
const {JSDOM}=require('jsdom'),coffee=require('coffeescript'),jade=require('jade'),Immutable=require('immutable'),_=require('lodash');
const w=new JSDOM('<body></body>',{runScripts:'outside-only'}).window;w.$=require('jquery')(w);w._=_;w.CardSvgTemplate='';w.taiga={globalPopover:(target,items,options,close)=>{actions=items;onClose=close;}};
w.eval(fs.readFileSync('node_modules/angular/angular.js','utf8'));let factory,actions,onClose;
w.module={directive:(name,args)=>{factory=args.at(-1);}};
const source=fs.readFileSync('app/coffee/modules/kanban/main.coffee','utf8');const start=source.indexOf('CardActionsDirective ='),end=source.indexOf('CardActionsDirective])',start)+'CardActionsDirective])'.length;
w.eval(coffee.compile(source.slice(start,end)));
const i=w.angular.injector(['ng']),root=i.get('$rootScope'),q=i.get('$q');let pending,loads=0,dialogs=[],errors=0,allowed=new Set(['add_task']);
const template=_.template(jade.renderFile('app/modules/components/card/card-templates/card-actions.jade'));
const d=factory({get:()=>template},{instant:key=>key},{canEdit:permission=>allowed.has(permission)},{userstories:{get:(project,id)=>{pending=q.defer();return pending.promise;}},tasks:{get:(project,id)=>{assert.equal(project,1);assert.equal(id,10);loads++;pending=q.defer();return pending.promise;}}},{create:(...args)=>dialogs.push(args)},{notify:()=>errors++});
function fixture(taskboard=true,type='task',kanbanStory=false){
 const s=root.$new();s.vm={type,kanbanStory,taskboardTask:taskboard,zoomLevel:3,isFirst:true,project:{id:1},item:Immutable.fromJS({id:10}),getModifyPermisionKey:()=>type==='task'?'modify_task':'modify_us',getDeletePermisionKey:()=>type==='task'?'delete_task':'delete_us'};s.item=s.vm.item;s.zoomLevel=3;
 const el=w.$('<div>');d.link(s,el);root.$digest();return {s,el};
}
const f=fixture();assert.equal(f.el.find('.js-popup-button').length,1,'add_task permits duplication without modify/delete');f.el.find('button').trigger('click');assert.equal(actions.length,1);assert.equal(actions[0].text,'TASK.DUPLICATE.TITLE');
actions[0].event();actions[0].event();assert.equal(loads,1);const task={id:10,subject:'Full task',description:'Description',user_story:null};pending.resolve(task);root.$digest();assert.equal(dialogs.length,1);assert.equal(dialogs[0][0],'tg-task-duplicate');assert.equal(dialogs[0][1]['open-on-load'],'true');assert.equal(dialogs[0][1]['ng-model'],'task');assert.equal(dialogs[0][2].task,task);assert.equal(dialogs[0][2].project.id,1);
onClose();f.el.find('button').trigger('click');actions[0].event();pending.reject({});root.$digest();assert.equal(errors,1);assert.equal(dialogs.length,1);
allowed=new Set(['modify_task','delete_task','modify_us','delete_us']);const readonly=fixture();readonly.el.find('button').trigger('click');assert(!actions.some(action=>action.text==='TASK.DUPLICATE.TITLE'));
allowed.add('add_task');for(const [board,type] of [[false,'task'],[true,'us'],[false,'us']]){const x=fixture(board,type);x.el.find('button').trigger('click');assert(!actions.some(action=>action.text==='TASK.DUPLICATE.TITLE'));x.s.$destroy();}
allowed=new Set(['add_us']);const kanban=fixture(false,'us',true);kanban.el.find('button').trigger('click');const duplicateStory=actions.find(action=>action.text==='US.DUPLICATE.KANBAN_TITLE');assert(duplicateStory);duplicateStory.event();pending.resolve({id:10,subject:'Story'});root.$digest();assert.equal(dialogs.at(-1)[0],'tg-story-duplicate');assert.equal(dialogs.at(-1)[1]['open-on-load'],'true');assert.equal(dialogs.at(-1)[2].story.id,10);kanban.s.$destroy();
assert.equal(JSON.parse(fs.readFileSync('app/locales/taiga/locale-en.json','utf8')).US.DUPLICATE.KANBAN_TITLE,'Duplicate Story');
f.s.$destroy();readonly.s.$destroy();w.close();console.log('PASS: taskboard menu reuses full-task duplicate dialog, add_task permission, duplicate-click guard, error handling and no story/kanban menu changes');
