"! <p class="shorttext synchronized" lang="en">XMCP demo: Task list server</p>
"! Example of a complete server: tools that read and change, prompts with
"! and without code, a fixed resource, a resource template and value help.
"! The data is a small table of its own, so the example runs everywhere.
"! Registered as <em>demo/tasks</em> by {@link zcl_xmcp_demo_install}.
CLASS zcl_xmcp_demo_tasks DEFINITION
  PUBLIC
  INHERITING FROM zcl_xmcp_server
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    CONSTANTS:
      BEGIN OF c_tool,
        list_tasks    TYPE string VALUE `list_tasks`,
        get_task      TYPE string VALUE `get_task`,
        create_task   TYPE string VALUE `create_task`,
        complete_task TYPE string VALUE `complete_task`,
        delete_task   TYPE string VALUE `delete_task`,
      END OF c_tool.

    CONSTANTS:
      BEGIN OF c_prompt,
        summarize_task TYPE string VALUE `summarize_task`,
        plan_day       TYPE string VALUE `plan_day`,
      END OF c_prompt.

    CONSTANTS:
      BEGIN OF c_uri,
        guide TYPE string VALUE `xmcp://tasks/guide`,
        task  TYPE string VALUE `xmcp://tasks/{taskId}`,
      END OF c_uri.

    CONSTANTS:
      BEGIN OF c_status,
        open TYPE string VALUE `open`,
        done TYPE string VALUE `done`,
      END OF c_status.

    TYPES:
      "! A task as the client sees it: taskId, title, status, priority, owner
      BEGIN OF ty_task,
        task_id  TYPE string,
        title    TYPE string,
        status   TYPE string,
        priority TYPE i,
        owner    TYPE string,
      END OF ty_task.
    TYPES ty_tasks TYPE STANDARD TABLE OF ty_task WITH EMPTY KEY.

  PROTECTED SECTION.
    METHODS define REDEFINITION.
    METHODS call_tool REDEFINITION.
    METHODS get_prompt REDEFINITION.
    METHODS read_resource REDEFINITION.
    METHODS complete REDEFINITION.

  PRIVATE SECTION.
    TYPES ty_key TYPE n LENGTH 6.

    CONSTANTS c_default_rows TYPE i VALUE 50.
    CONSTANTS c_default_priority TYPE i VALUE 2.
    CONSTANTS c_proposals TYPE i VALUE 20.

    "! @parameter status | Only this status; all tasks when empty
    METHODS read_tasks
      IMPORTING status        TYPE string OPTIONAL
                max_rows      TYPE i DEFAULT c_default_rows
      RETURNING VALUE(result) TYPE ty_tasks.

    "! @parameter result | Initial when there is no such task
    METHODS read_task
      IMPORTING task_id       TYPE string
      RETURNING VALUE(result) TYPE ty_task.

    METHODS create_task
      IMPORTING title         TYPE string
                priority      TYPE i
      RETURNING VALUE(result) TYPE ty_task.

    METHODS key_of
      IMPORTING task_id       TYPE string
      RETURNING VALUE(result) TYPE ty_key.

ENDCLASS.


CLASS zcl_xmcp_demo_tasks IMPLEMENTATION.

  METHOD define.
    " English by design: the texts of a server go to the model
    server->set_title( `Task list` )->set_version( `1.0.0` ) ##NO_TEXT.
    server->set_instructions( `A small shared task list. Find a task with list_tasks before you change it.` ) ##NO_TEXT.

    DATA(tool) = server->add_tool( name        = c_tool-list_tasks
                                   description = `Lists tasks, newest first.` ) ##NO_TEXT.
    tool->read_only( )->open_world( abap_false ).
    tool->input( )->add_enum( name        = `status`
                              values      = `open,done`
                              description = `Only tasks in this status` ##NO_TEXT
               )->add_integer( name        = `maxRows`
                               description = `Largest number of tasks to return` ##NO_TEXT
                               minimum     = 1
                               maximum     = 200 ).

    tool = server->add_tool( name        = c_tool-get_task
                             description = `Reads one task.` ) ##NO_TEXT.
    tool->read_only( )->open_world( abap_false ).
    tool->input( )->add_string( name        = `taskId`
                                description = `Number of the task` ##NO_TEXT
                                required    = abap_true ).
    tool->output_from( VALUE ty_task( ) ).

    tool = server->add_tool( name        = c_tool-create_task
                             description = `Creates an open task for the current user.` ) ##NO_TEXT.
    tool->destructive( abap_false )->open_world( abap_false ).
    tool->input( )->add_string( name        = `title`
                                description = `What is to be done` ##NO_TEXT
                                required    = abap_true
                                max_length  = 80
               )->add_integer( name        = `priority`
                               description = `1 is highest, 3 is lowest; 2 when left out` ##NO_TEXT
                               minimum     = 1
                               maximum     = 3 ).
    tool->output_from( VALUE ty_task( ) ).

    tool = server->add_tool( name        = c_tool-complete_task
                             description = `Sets a task to done.` ) ##NO_TEXT.
    tool->destructive( abap_false )->idempotent( )->open_world( abap_false ).
    tool->input( )->add_string( name        = `taskId`
                                description = `Number of the task` ##NO_TEXT
                                required    = abap_true ).

    tool = server->add_tool( name        = c_tool-delete_task
                             description = `Deletes a task for good.` ) ##NO_TEXT.
    tool->destructive( )->idempotent( )->open_world( abap_false ).
    tool->input( )->add_string( name        = `taskId`
                                description = `Number of the task` ##NO_TEXT
                                required    = abap_true ).

    " A prompt that needs no code: text with a placeholder
    server->add_prompt( name        = c_prompt-summarize_task
                        description = `Summarizes one task for a status report.` ##NO_TEXT
      )->add_argument( name        = `taskId`
                       description = `Number of the task` ##NO_TEXT
                       required    = abap_true
      )->user_text( `Read task {{taskId}} with get_task and summarize it in two sentences for a status report.` ) ##NO_TEXT.

    " A prompt that is finished in get_prompt with data from the table
    server->add_prompt( name        = c_prompt-plan_day
                        description = `Proposes an order for the open tasks.` ##NO_TEXT
      )->add_argument( name        = `focus`
                       description = `What matters most today` ##NO_TEXT
                       values      = `urgent,quick wins` ) ##NO_TEXT.

    server->add_resource( uri         = c_uri-guide
                          name        = `How the task list works` ##NO_TEXT
                          mime_type   = `text/markdown`
      )->set_text( `# Task list` && |\n\n| &&
                   `A task is open or done. Priority 1 is highest, 3 is lowest.` && |\n| &&
                   `Tasks are shared by all users of the system; the owner is the user who created the task.` ) ##NO_TEXT.

    server->add_resource_template( uri_template = c_uri-task
                                   name         = `One task` ##NO_TEXT
                                   mime_type    = `application/json` ).
  ENDMETHOD.

  METHOD call_tool.
    DATA(task_id) = call->get( `taskId` )->as_string( ).

    CASE call->name( ).
      WHEN c_tool-list_tasks.
        result->set_table( rows = read_tasks( status   = call->get( `status` )->as_string( )
                                              max_rows = call->get( `maxRows` )->as_integer( c_default_rows ) )
                           name = `tasks` ).

      WHEN c_tool-get_task.
        DATA(task) = read_task( task_id ).
        IF task IS INITIAL.
          result->fail( |Task { task_id } does not exist| ) ##NO_TEXT.
        ELSE.
          result->set_data( task ).
        ENDIF.

      WHEN c_tool-create_task.
        result->set_data( create_task( title    = call->get( `title` )->as_string( )
                                       priority = call->get( `priority` )->as_integer( c_default_priority ) ) ).

      WHEN c_tool-complete_task.
        DATA(key) = key_of( task_id ).
        UPDATE zxmcp_demo_task SET status = @c_status-done WHERE task_id = @key.
        IF sy-subrc = 0.
          result->set_text( |Task { key } is done| ) ##NO_TEXT.
        ELSE.
          result->fail( |Task { task_id } does not exist| ) ##NO_TEXT.
        ENDIF.

      WHEN c_tool-delete_task.
        key = key_of( task_id ).
        DELETE FROM zxmcp_demo_task WHERE task_id = @key.
        " Deleting what is not there is no error: the tool is idempotent
        result->set_text( |Task { key } is deleted| ) ##NO_TEXT.
    ENDCASE.
  ENDMETHOD.

  METHOD get_prompt.
    CASE request->name( ).
      WHEN c_prompt-plan_day.
        DATA(focus) = request->get( `focus` )->as_string( `urgent` ).
        result->add_user_text( |Propose an order for these open tasks. Focus on: { focus }. Give one line of reasoning per task.| ) ##NO_TEXT.
        result->add_user_data( read_tasks( status = c_status-open ) ).
    ENDCASE.
  ENDMETHOD.

  METHOD read_resource.
    CASE request->template( ).
      WHEN c_uri-task.
        DATA(task) = read_task( request->get( `taskId` )->as_string( ) ).
        " Nothing set means: resource not found
        IF task IS NOT INITIAL.
          result->set_data( task ).
        ENDIF.
    ENDCASE.
  ENDMETHOD.

  METHOD complete.
    IF request->argument( ) <> `taskId`.
      RETURN.
    ENDIF.
    DATA(pattern) = request->prefix( ) && `%`.
    SELECT task_id FROM zxmcp_demo_task
      WHERE task_id LIKE @pattern
      ORDER BY task_id
      INTO TABLE @DATA(keys)
      UP TO @c_proposals ROWS.
    LOOP AT keys ASSIGNING FIELD-SYMBOL(<key>).
      result->add( CONV #( <key>-task_id ) ).
    ENDLOOP.
  ENDMETHOD.

  METHOD read_tasks.
    DATA statuses TYPE RANGE OF zxmcp_demo_task-status.

    IF status IS NOT INITIAL.
      APPEND VALUE #( sign   = 'I'
                      option = 'EQ'
                      low    = status ) TO statuses.
    ENDIF.
    SELECT task_id, title, status, priority, owner FROM zxmcp_demo_task
      WHERE status IN @statuses
      ORDER BY task_id DESCENDING
      INTO TABLE @DATA(rows)
      UP TO @max_rows ROWS.
    LOOP AT rows ASSIGNING FIELD-SYMBOL(<row>).
      APPEND VALUE #( task_id  = <row>-task_id
                      title    = <row>-title
                      status   = <row>-status
                      priority = <row>-priority
                      owner    = <row>-owner ) TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD read_task.
    DATA(key) = key_of( task_id ).
    SELECT SINGLE task_id, title, status, priority, owner FROM zxmcp_demo_task
      WHERE task_id = @key
      INTO @DATA(row).
    IF sy-subrc = 0.
      result = VALUE #( task_id  = row-task_id
                        title    = row-title
                        status   = row-status
                        priority = row-priority
                        owner    = row-owner ).
    ENDIF.
  ENDMETHOD.

  METHOD create_task.
    CONSTANTS c_no_task TYPE ty_key VALUE '000000'.

    DATA row TYPE zxmcp_demo_task.

    " Good enough for an example; a real application takes a number range
    SELECT MAX( task_id ) FROM zxmcp_demo_task
      WHERE task_id > @c_no_task
      INTO @DATA(highest).
    row-task_id = highest + 1.
    row-title = title.
    row-status = c_status-open.
    row-priority = priority.
    row-owner = context( )->user( ).
    INSERT zxmcp_demo_task FROM @row.

    result = read_task( CONV #( row-task_id ) ).
  ENDMETHOD.

  METHOD key_of.
    " Accepts 7 as well as 000007; anything that is no number becomes 000000
    IF task_id CO `0123456789` AND strlen( task_id ) <= 6.
      result = task_id.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
