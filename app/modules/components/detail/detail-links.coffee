###
# This source code is licensed under the GNU Affero General Public License.
###

# Handle rendered links before Angular routing or rich-text window.open handlers.
DetailLinks = ($document, $window, $rootScope, projectService, repo, popup, confirm) ->
    routes = {
        us: 'project-userstories-detail'
        task: 'project-tasks-detail'
        issue: 'project-issues-detail'
        epic: 'project-epics-detail'
    }
    generation = 0
    listener = (event) ->
        return if event.button != 0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey || event.defaultPrevented
        anchor = event.target.closest?('a[href]')
        return unless anchor
        return if anchor.hasAttribute('download') || anchor.closest('[contenteditable="true"], .ck-editor__editable, .ck-balloon-panel')
        try
            url = new URL(anchor.href, $window.location.href)
            return unless url.origin == $window.location.origin
            match = url.pathname.match(/^(?:\/project\/([^/]+))?\/(us|task|issue|epic|t)\/(\d+)\/?$/)
            return unless match
            project = if match[1] then decodeURIComponent(match[1]) else projectService.project?.get('slug')
            return unless project
            type = match[2]
            ref = Number(match[3])
        catch
            return
        event.preventDefault()
        event.stopImmediatePropagation()
        request = ++generation
        $rootScope.$evalAsync ->
            if type != 't'
                popup.open(routes[type], {project: project, ref: ref})
            else
                repo.resolve({pslug: project, ref: ref}).then (result) ->
                    return unless request == generation
                    for kind, route of routes when result[kind]
                        popup.open(route, {project: project, ref: ref})
                        return
                    confirm.notify('error')
                .catch -> confirm.notify('error') if request == generation
    $document[0].addEventListener('click', listener, true)
    $rootScope.$on '$destroy', -> $document[0].removeEventListener('click', listener, true)

DetailLinks.$inject = ['$document', '$window', '$rootScope', 'tgProjectService', '$tgRepo', 'tgDetailPopup', '$tgConfirm']
angular.module('taigaComponents').run(DetailLinks)
