const fs = require('fs'), path = require('path'), assert = require('assert');
process.chdir(path.resolve(__dirname, '..'));
const coffee = require('coffeescript'), jade = require('jade'), {JSDOM} = require('jsdom');
const dom = new JSDOM('<body></body>', {url: 'http://localhost/', runScripts: 'outside-only'}), w = dom.window;
w.eval(fs.readFileSync('node_modules/angular/angular.js', 'utf8'));
w.angular.module('taigaComponents', []);
w.eval(coffee.compile(fs.readFileSync('app/modules/components/card-slideshow/card-slideshow.controller.coffee', 'utf8')));
const injector = w.angular.injector(['ng', 'taigaComponents']), scope = injector.get('$rootScope').$new();
const vm = injector.get('$controller')('CardSlideshow', {});
const Immutable = require('immutable');
vm.images = Immutable.fromJS([{id: 1, thumbnail_card_url: '/photo.png'}, {id: 2, video_card_url: '/clip.MP4?token=signed#attachment=2'}]);
scope.vm = vm;
let html = jade.render(fs.readFileSync('app/modules/components/card-slideshow/card-slideshow.jade', 'utf8'));
// Use Angular's repeat with plain iteration for this isolated slideshow fixture.
html = html.replace('tg-repeat="image in vm.images track by image.get(\'id\')"', 'ng-repeat="image in vm.images.toArray() track by image.get(\'id\')"');
const el = injector.get('$compile')('<div>' + html + '</div>')(scope);
scope.$digest();
assert(el[0].querySelector('img')); assert(!el[0].querySelector('video'));
vm.next(); scope.$digest();
const video = el[0].querySelector('video'); assert(video); assert(!el[0].querySelector('img'));
assert.equal(video.getAttribute('src'), '/clip.MP4?token=signed#t=0.1');
assert.equal(video.getAttribute('preload'), 'metadata');
assert(!video.hasAttribute('controls')); assert(!video.hasAttribute('autoplay'));
vm.next(); scope.$digest(); assert(el[0].querySelector('img'));
vm.previous(); scope.$digest(); assert(el[0].querySelector('video'));
for (const file of ['kanban/kanban-usertories.coffee', 'taskboard/taskboard-tasks.coffee', 'taskboard/main.coffee']) {
  coffee.compile(fs.readFileSync('app/coffee/modules/' + file, 'utf8'));
}
// Shared gallery used by epic, story, task, issue and wiki detail views.
w.taiga = {isVideo: name => !!name && /\.mp4$/i.test(name)};
w.eval(coffee.compile(fs.readFileSync('app/modules/components/attachment/attachment.controller.coffee', 'utf8')));
const Controller = w.angular.injector(['ng', 'taigaComponents']).get('$controller');
// Bind the controller prototype without constructor dependencies for gallery rendering.
const deferred = Controller('Attachment', {$scope: scope, tgAttachmentsService: {}, $translate: {}}, true);
const galleryVm = deferred.instance;
galleryVm.attachment = Immutable.fromJS({file: {id: 4, name: 'sample.MP4', url: '/sample.mp4?token=abc#attachment=4'}});
scope.vm = galleryVm;
scope.vm.delete = () => {};
const galleryHtml = jade.render(fs.readFileSync('app/modules/components/attachment/attachment-gallery.jade', 'utf8'));
// Translation is independent of media selection.
w.angular.module('taigaComponents').filter('translate', () => value => value);
const galleryInjector = w.angular.injector(['ng', 'taigaComponents']);
const galleryScope = galleryInjector.get('$rootScope').$new(); galleryScope.vm = galleryVm;
const gallery = galleryInjector.get('$compile')('<div>' + galleryHtml + '</div>')(galleryScope);
galleryScope.$digest();
assert(gallery[0].querySelector('video')); assert(!gallery[0].querySelector('img'));
assert.equal(gallery[0].querySelector('video').getAttribute('src'), '/sample.mp4?token=abc#t=0.1');
galleryVm.attachment = Immutable.fromJS({file: {id: 5, name: 'photo.png', thumbnail_card_url: '/photo.png'}});
galleryScope.$digest(); assert(!gallery[0].querySelector('video')); assert(gallery[0].querySelector('img'));
galleryVm.attachment = Immutable.fromJS({file: {id: 6, name: 'notes.txt'}});
galleryScope.$digest(); assert(!gallery[0].querySelector('video')); assert(gallery[0].querySelector('img').getAttribute('src').includes('attachment-gallery.png'));
galleryScope.$destroy(); scope.$destroy(); dom.window.close();
console.log('PASS: mixed image/MP4 covers, signed URLs, paused video attributes, wraparound navigation and board compilation');
