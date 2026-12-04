###
# This source code is licensed under the terms of the
# GNU Affero General Public License found in the LICENSE file in
# the root directory of this source tree.
#
# Copyright (c) 2021-present Kaleidos INC
###

taiga = @.taiga

mixOf = @.taiga.mixOf
groupBy = @.taiga.groupBy
bindMethods = @.taiga.bindMethods

module = angular.module("taigaTasks")


#############################################################################
## Task Detail Controller
#############################################################################

class TaskDetailController extends mixOf(taiga.Controller, taiga.PageMixin)
    @.$inject = [
        "$scope",
        "$rootScope",
        "$tgRepo",
        "$tgConfirm",
        "$tgResources",
        "$routeParams",
        "$q",
        "$tgLocation",
        "$log",
        "tgAppMetaService",
        "$tgNavUrls",
        "$tgAnalytics",
        "$translate",
        "$tgQueueModelTransformation",
        "tgErrorHandlingService",
        "tgProjectService",
        "tgAttachmentsFullService",
    ]

    constructor: (@scope, @rootscope, @repo, @confirm, @rs, @params, @q, @location,
                  @log, @appMetaService, @navUrls, @analytics, @translate, @modelTransform, @errorHandlingService, @projectService, @attachmentsFullService) ->
        bindMethods(@)

        @scope.taskRef = @params.taskref
        @scope.sectionName = @translate.instant("TASK.SECTION_NAME")
        @scope.attachmentsReady = false
        @scope.$on "attachments:loaded", () =>
            @scope.attachmentsReady = true
        @.initializeEventHandlers()

        promise = @.loadInitialData()
        @scope.detailLoad = promise if @scope.detailPopup

        promise.then () =>
            @._setMeta()
            @.initializeOnDeleteGoToUrl()

        promise.then null, @.onInitialDataError.bind(@)

    _setMeta: ->
        return if @scope.detailPopup
        title = @translate.instant("TASK.PAGE_TITLE", {
            taskRef: "##{@scope.task.ref}"
            taskSubject: @scope.task.subject
            projectName: @scope.project.name
        })
        description = @translate.instant("TASK.PAGE_DESCRIPTION", {
            taskStatus: @scope.statusById[@scope.task.status]?.name or "--"
            taskDescription: angular.element(@scope.task.description_html or "").text()
        })
        @appMetaService.setAll(title, description)

    loadAttachments: ->
        @attachmentsFullService.loadAttachments('task', @scope.taskId, @scope.projectId)

    initializeEventHandlers: ->
        @scope.$on "task-story:moved", (event, task) =>
            return unless task.id == @scope.task?.id
            @scope.task = task
            @scope.us = null
            @scope.sprint = null
            @q.all([@.loadUserStory(), @.loadSprint()]).then => @.initializeOnDeleteGoToUrl()

        @scope.$on "promote-task-to-us:success", (e, ref) =>
            @analytics.trackEvent("task", "promoteToUserstory", "promote task to userstory", 1)
            ctx = {project: @scope.project.slug, ref: ref}
            @location.path(@navUrls.resolve("project-userstories-detail", ctx))

        @scope.$on "attachment:create", =>
            @analytics.trackEvent("attachment", "create", "create attachment on task", 1)
        @scope.$on "custom-attributes-values:edit", =>
            @rootscope.$broadcast("object:updated")
        @scope.$on "comment:new", =>
            @.loadTask()

    initializeOnDeleteGoToUrl: ->
        return if @scope.detailPopup
        ctx = {project: @scope.project.slug}
        @scope.onDeleteGoToUrl = @navUrls.resolve("project", ctx)
        if @scope.project.is_backlog_activated
            if @scope.task.milestone
                ctx.sprint = @scope.sprint.slug
                @scope.onDeleteGoToUrl = @navUrls.resolve("project-taskboard", ctx)
            else if @scope.task.us
                ctx.ref = @scope.us.ref
                @scope.onDeleteGoToUrl = @navUrls.resolve("project-userstories-detail", ctx)
        else if @scope.project.is_kanban_activated
            if @scope.us
                ctx.ref = @scope.us.ref
                @scope.onDeleteGoToUrl = @navUrls.resolve("project-userstories-detail", ctx)

    loadProject: ->
        project = @projectService.project.toJS()

        @scope.projectId = project.id
        @scope.project = project
        @scope.$emit('project:loaded', project)
        @scope.statusList = project.task_statuses
        @scope.statusById = groupBy(project.task_statuses, (x) -> x.id)
        return project

    loadTask: ->
        return @rs.tasks.getByRef(@scope.projectId, @params.taskref).then (task) =>
            @scope.task = task
            @scope.taskId = task.id
            @scope.commentModel = task

            @.loadAttachments()

            window.legacyChannel.next({
                type: 'SET_DETAIL_OBJ',
                value: task._attrs
            })

            @modelTransform.setObject(@scope, 'task')

            if @scope.task.neighbors.previous?.ref?
                ctx = {
                    project: @scope.project.slug
                    ref: @scope.task.neighbors.previous.ref
                }
                @scope.previousUrl = @navUrls.resolve("project-tasks-detail", ctx)

            if @scope.task.neighbors.next?.ref?
                ctx = {
                    project: @scope.project.slug
                    ref: @scope.task.neighbors.next.ref
                }
                @scope.nextUrl = @navUrls.resolve("project-tasks-detail", ctx)
            return task

    loadSprint: ->
        if @scope.task.milestone
            return @rs.sprints.get(@scope.task.project, @scope.task.milestone).then (sprint) =>
                @scope.sprint = sprint
                return sprint

    loadUserStory: ->
        if @scope.task.user_story
            return @rs.userstories.get(@scope.task.project, @scope.task.user_story).then (us) =>
                @scope.us = us
                return us

    loadInitialData: ->
        project = @.loadProject()

        @.fillUsersAndRoles(project.members, project.roles)
        primaryLoad = @.loadTask()
        @scope.detailContentLoad = primaryLoad if @scope.detailPopup
        return primaryLoad.then(=> @q.all([@.loadSprint(), @.loadUserStory()]))

    ###
    # Note: This methods (onUpvote() and onDownvote()) are related to tg-vote-button.
    #       See app/modules/components/vote-button for more info
    ###
    onUpvote: ->
        onSuccess = =>
            @.loadTask()
            @rootscope.$broadcast("object:updated")
        onError = =>
            @confirm.notify("error")

        return @rs.tasks.upvote(@scope.taskId).then(onSuccess, onError)

    onDownvote: ->
        onSuccess = =>
            @.loadTask()
            @rootscope.$broadcast("object:updated")
        onError = =>
            @confirm.notify("error")

        return @rs.tasks.downvote(@scope.taskId).then(onSuccess, onError)

    ###
    # Note: This methods (onWatch() and onUnwatch()) are related to tg-watch-button.
    #       See app/modules/components/watch-button for more info
    ###
    onWatch: ->
        onSuccess = =>
            @.loadTask()
            @rootscope.$broadcast("object:updated")
        onError = =>
            @confirm.notify("error")

        return @rs.tasks.watch(@scope.taskId).then(onSuccess, onError)

    onUnwatch: ->
        onSuccess = =>
            @.loadTask()
            @rootscope.$broadcast("object:updated")
        onError = =>
            @confirm.notify("error")

        return @rs.tasks.unwatch(@scope.taskId).then(onSuccess, onError)

module.controller("TaskDetailController", TaskDetailController)


#############################################################################
## Task status display directive
#############################################################################

TaskStatusDisplayDirective = ($template, $compile) ->
    # Display if a Task is open or closed and its taskboard status.
    #
    # Example:
    #     tg-task-status-display(ng-model="task")
    #
    # Requirements:
    #   - Task object (ng-model)
    #   - scope.statusById object

    template = $template.get("common/components/status-display.html", true)

    link = ($scope, $el, $attrs) ->
        render = (task) ->
            status =  $scope.statusById[task.status]

            html = template({
                is_closed: status.is_closed
                status: status
            })

            html = $compile(html)($scope)
            $el.html(html)

        $scope.$watch $attrs.ngModel, (task) ->
            render(task) if task?

        $scope.$on "$destroy", ->
            $el.off()

    return {
        link: link
        restrict: "EA"
        require: "ngModel"
    }

module.directive("tgTaskStatusDisplay", ["$tgTemplate", "$compile", TaskStatusDisplayDirective])


#############################################################################
## Task status button directive
#############################################################################

TaskStatusButtonDirective = ($rootScope, $repo, $confirm, $loading, $modelTransform, $compile, $translate, $template) ->
    # Display the status of Task and you can edit it.
    #
    # Example:
    #     tg-task-status-button(ng-model="task")
    #
    # Requirements:
    #   - Task object (ng-model)
    #   - scope.statusById object
    #   - $scope.project.my_permissions

    template = $template.get("common/components/status-button.html", true)

    link = ($scope, $el, $attrs, $model) ->
        isEditable = ->
            return !$scope.project.archived_code && $scope.project.my_permissions.indexOf("modify_task") != -1

        render = (task) =>
            status = $scope.statusById[task.status]

            html = $compile(template({
                status: status
                statuses: $scope.statusList
                editable: isEditable()
            }))($scope)

            $el.html(html)

        save = (status) ->
            currentLoading = $loading()
                .target($el)
                .start()

            transform = $modelTransform.save (task) ->
                task.status = status

                return task

            onSuccess = ->
                $rootScope.$broadcast("object:updated")
                currentLoading.finish()

            onError = ->
                $confirm.notify("error")
                currentLoading.finish()

            transform.then(onSuccess, onError)

        $el.on "click", ".js-edit-status", (event) ->
            event.preventDefault()
            event.stopPropagation()
            return if not isEditable()

            $el.find(".pop-status").popover().open()

        $el.on "click", ".status", (event) ->
            event.preventDefault()
            event.stopPropagation()
            return if not isEditable()

            target = angular.element(event.currentTarget)

            $.fn.popover().closeAll()

            save(target.data("status-id"))

        $scope.$watch () ->
            return $model.$modelValue?.status
        , () ->
            task = $model.$modelValue
            render(task) if task

        $scope.$on "$destroy", ->
            $el.off()

    return {
        link: link
        restrict: "EA"
        require: "ngModel"
    }

module.directive("tgTaskStatusButton", ["$rootScope", "$tgRepo", "$tgConfirm", "$tgLoading", "$tgQueueModelTransformation",
                                        "$compile", "$translate", "$tgTemplate", TaskStatusButtonDirective])


TaskIsIocaineButtonDirective = ($rootscope, $tgrepo, $confirm, $loading, $modelTransform, $compile, $template) ->
    template = $template.get("issue/iocaine-button.html", true)

    link = ($scope, $el, $attrs, $model) ->
        isEditable = ->
            return !$scope.project.archived_code and $scope.project.my_permissions.indexOf("modify_task") != -1

        render = (task) ->
            if not isEditable() and not task.is_iocaine
                $el.html("")
                return

            ctx = {
                isIocaine: task.is_iocaine
                isEditable: isEditable()
            }
            html = $compile(template(ctx))($scope)
            $el.html(html)

        save = (is_iocaine) ->
            currentLoading = $loading()
                .target($el.find('label'))
                .start()

            transform = $modelTransform.save (task) ->
                task.is_iocaine = is_iocaine

                return task

            transform.then ->
                $rootscope.$broadcast("object:updated")

            transform.then null, ->
                $confirm.notify("error")

            transform.finally ->
                currentLoading.finish()

        $el.on "click", ".is-iocaine", (event) ->
            return if not isEditable()

            is_iocaine = not $model.$modelValue.is_iocaine
            save(is_iocaine)

        $scope.$watch () ->
            return $model.$modelValue?.is_iocaine
        , () ->
            task = $model.$modelValue
            render(task) if task

        $scope.$on "$destroy", ->
            $el.off()

    return {
        link: link
        restrict: "EA"
        require: "ngModel"
    }

module.directive("tgTaskIsIocaineButton", ["$rootScope", "$tgRepo", "$tgConfirm", "$tgLoading", "$tgQueueModelTransformation",
                                           "$compile", "$tgTemplate", TaskIsIocaineButtonDirective])

# Picker state is local to each task dialog, including stacked pop-ups.
TaskStoryPickerDirective = ($repo, $rootScope, $confirm, lightboxService) ->
    link = (scope, el) ->
        generation = 0
        selectOnly = null
        permitted = ->
            scope.task && scope.project && !scope.project.archived_code &&
                scope.project.my_permissions.indexOf(if selectOnly then 'add_task' else 'modify_task') != -1
        scope.$on 'task-story:open', (event, task, onSelect) ->
            return unless task == scope.task && !scope.saving
            selectOnly = onSelect || null
            return unless permitted()
            request = ++generation
            scope.search = ''
            scope.selectedStory = null
            scope.stories = []
            scope.loading = true
            lightboxService.open(el)
            # Query all pages without modifying saved backlog/kanban filters.
            $repo.queryMany('userstories', {project: scope.project.id}).then (stories) ->
                return if scope.$$destroyed || request != generation
                scope.stories = stories.filter((story) -> story.id != scope.task.user_story)
            .catch ->
                $confirm.notify('error') unless scope.$$destroyed || request != generation
            .finally ->
                scope.loading = false unless scope.$$destroyed || request != generation
        scope.matchesStory = (story) ->
            query = (scope.search || '').trim().toLowerCase()
            return !query || ("##{story.ref} #{story.subject}").toLowerCase().indexOf(query) != -1
        scope.saveStory = ->
            return unless permitted() && !scope.loading && !scope.saving
            story = scope.stories.find((item) -> item.id == scope.selectedStory)
            return unless story && story.project == scope.project.id && story.id != scope.task.user_story
            if selectOnly
                selectOnly(story)
                return lightboxService.close(el)
            scope.saving = true
            # Isolate failed saves from the displayed task.
            task = scope.task.realClone()
            task.user_story = story.id
            task.milestone = story.milestone
            return $repo.save(task).then (saved) ->
                return if scope.$$destroyed
                scope.task = saved
                $rootScope.$broadcast('task-story:moved', saved)
                $rootScope.$broadcast('taskform:edit:success', saved)
                $rootScope.$broadcast('related-tasks:update')
                $rootScope.$broadcast('object:updated')
                lightboxService.close(el)
            .catch ->
                $confirm.notify('error') unless scope.$$destroyed
            .finally ->
                scope.saving = false unless scope.$$destroyed
        el.on 'click.task-story', '.close', (event) ->
            event.preventDefault()
            scope.$applyAsync -> lightboxService.close(el) unless scope.saving
        scope.$on '$destroy', ->
            generation++
            lightboxService.close(el) if el.hasClass('open')
            el.off('.task-story')
    return {
        scope: {task: '=ngModel', project: '='}
        templateUrl: 'task/task-story-picker.html'
        link: link
    }
module.directive('tgTaskStoryPicker', ['$tgRepo', '$rootScope', '$tgConfirm', 'lightboxService', TaskStoryPickerDirective])


TaskDuplicateDirective = ($rs, $rootScope, $confirm, lightboxService, $repo) ->
    link = (scope, el) ->
        generation = 0
        permitted = ->
            scope.task && scope.project && !scope.project.archived_code &&
                scope.project.my_permissions.indexOf('add_task') != -1
        scope.fields = ['status', 'tags', 'assignees', 'watchers', 'description', 'comments', 'attachments']
        open = (task) ->
            return unless task == scope.task && permitted() && !scope.saving
            scope.options = {subject: task.subject}
            scope.options['maintain_' + field] = field not in ['status', 'comments', 'attachments'] for field in scope.fields
            scope.selectedStory = task.user_story || null
            scope.search = ''
            scope.stories = []
            scope.loadingStories = true
            scope.storyLoadFailed = false
            request = ++generation
            lightboxService.open(el)
            $repo.queryMany('userstories', {project: scope.project.id}).then (stories) ->
                return if scope.$$destroyed || request != generation
                parent = stories.filter((story) -> story.id == task.user_story)
                scope.stories = parent.concat(stories.filter((story) -> story.id != task.user_story))
            .catch ->
                return if scope.$$destroyed || request != generation
                scope.storyLoadFailed = true
                $confirm.notify('error')
            .finally ->
                scope.loadingStories = false unless scope.$$destroyed || request != generation
        scope.$on 'task-duplicate:open', (event, task) -> open(task)
        scope.$evalAsync(-> open(scope.task)) if scope.openOnLoad == 'true'
        scope.matchesStory = (story) ->
            # Pin the source parent first, including while searching.
            return true if story.id == scope.task.user_story
            query = (scope.search || '').trim().toLowerCase()
            return !query || ("##{story.ref} #{story.subject}").toLowerCase().indexOf(query) != -1
        scope.duplicate = ->
            return unless permitted() && !scope.saving && scope.options?.subject?.trim()
            return if scope.loadingStories || scope.storyLoadFailed
            destination = scope.stories.find((story) -> story.id == scope.selectedStory)
            return if scope.selectedStory && (!destination || destination.project != scope.project.id)
            return if scope.task.user_story && !destination
            data = angular.copy(scope.options)
            data.subject = data.subject.trim()
            data.user_story_id = destination.id if destination
            scope.saving = true
            return $rs.tasks.duplicate(scope.task.id, data).then (task) ->
                $rootScope.$broadcast('taskform:new:success', task)
                $rootScope.$broadcast('related-tasks:update')
                $rootScope.$broadcast('object:updated')
                unless scope.$$destroyed
                    lightboxService.close(el)
                    $confirm.notify('success')
            .catch ->
                $confirm.notify('error') unless scope.$$destroyed
            .finally -> scope.saving = false unless scope.$$destroyed
        el.on 'click.task-duplicate', '.close', (event) ->
            event.preventDefault()
            scope.$applyAsync -> lightboxService.close(el) unless scope.saving
        scope.$on '$destroy', ->
            generation++
            lightboxService.close(el) if el.hasClass('open') && !el.hasClass('close-started')
            el.off('.task-duplicate')
    return {
        scope: {task: '=ngModel', project: '=', openOnLoad: '@?'}
        templateUrl: 'task/task-duplicate.html'
        link: link
    }
module.directive('tgTaskDuplicate', ['$tgResources', '$rootScope', '$tgConfirm', 'lightboxService', '$tgRepo', TaskDuplicateDirective])
