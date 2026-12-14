*"* use this source file for your ABAP unit test classes

"! Shows how a server is tested: with the test client, without HTTP. The
"! table is replaced by a test double; nothing is written to the database.
CLASS ltc_tasks DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    CLASS-DATA environment TYPE REF TO if_osql_test_environment.

    DATA client TYPE REF TO zcl_xmcp_test_client.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.

    METHODS creates_task FOR TESTING RAISING zcx_xmcp_error.
    METHODS numbers_tasks FOR TESTING RAISING zcx_xmcp_error.
    METHODS lists_newest_first FOR TESTING RAISING zcx_xmcp_error.
    METHODS lists_by_status FOR TESTING RAISING zcx_xmcp_error.
    METHODS limits_rows FOR TESTING RAISING zcx_xmcp_error.
    METHODS reads_task_by_short_number FOR TESTING RAISING zcx_xmcp_error.
    METHODS reports_unknown_task FOR TESTING RAISING zcx_xmcp_error.
    METHODS rejects_wrong_priority FOR TESTING RAISING zcx_xmcp_error.
    METHODS completes_task FOR TESTING RAISING zcx_xmcp_error.
    METHODS deletes_task FOR TESTING RAISING zcx_xmcp_error.
    METHODS fills_summary_prompt FOR TESTING RAISING zcx_xmcp_error.
    METHODS plans_day_with_open_tasks FOR TESTING RAISING zcx_xmcp_error.
    METHODS reads_guide FOR TESTING RAISING zcx_xmcp_error.
    METHODS reads_task_resource FOR TESTING RAISING zcx_xmcp_error.
    METHODS finds_no_resource_for_gap FOR TESTING RAISING zcx_xmcp_error.
    METHODS proposes_task_numbers FOR TESTING RAISING zcx_xmcp_error.
    METHODS proposes_focus_values FOR TESTING RAISING zcx_xmcp_error.
    METHODS is_registered_by_installer FOR TESTING RAISING zcx_xmcp_error.

ENDCLASS.


CLASS ltc_tasks IMPLEMENTATION.

  METHOD class_setup.
    environment = cl_osql_test_environment=>create( VALUE #( ( 'ZXMCP_DEMO_TASK' ) ( 'ZXMCP_SERVER' ) ) ).
  ENDMETHOD.

  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.

  METHOD setup.
    DATA rows TYPE STANDARD TABLE OF zxmcp_demo_task WITH EMPTY KEY.

    environment->clear_doubles( ).
    rows = VALUE #( ( task_id = '000001' title = `Write the offer` status = `open` priority = 1 owner = `ANNA` )
                    ( task_id = '000002' title = `Book the room` status = `done` priority = 3 owner = `BEN` )
                    ( task_id = '000015' title = `Call the customer` status = `open` priority = 2 owner = `ANNA` ) ).
    environment->insert_test_data( rows ).

    client = zcl_xmcp_test_client=>for_server( NEW zcl_xmcp_demo_tasks( ) )->with_context( VALUE #( user = `CLARA` ) ).
  ENDMETHOD.

  METHOD creates_task.
    DATA(answer) = client->call_tool( name      = `create_task`
                                      arguments = `{"title":"Send the invoice","priority":1}` ).
    cl_abap_unit_assert=>assert_false( answer->is_error( ) ).
    DATA(task) = answer->structured( ).
    cl_abap_unit_assert=>assert_equals( exp = `000016`
                                        act = task->get( `taskId` )->as_string( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Send the invoice`
                                        act = task->get( `title` )->as_string( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `open`
                                        act = task->get( `status` )->as_string( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = task->get( `priority` )->as_integer( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `CLARA`
                                        act = task->get( `owner` )->as_string( ) ).
  ENDMETHOD.

  METHOD numbers_tasks.
    client->call_tool( name      = `create_task`
                       arguments = `{"title":"First"}` ).
    DATA(answer) = client->call_tool( name      = `create_task`
                                      arguments = `{"title":"Second"}` ).
    cl_abap_unit_assert=>assert_equals( exp = `000017`
                                        act = answer->structured( )->get( `taskId` )->as_string( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = answer->structured( )->get( `priority` )->as_integer( ) ).
  ENDMETHOD.

  METHOD lists_newest_first.
    DATA(answer) = client->call_tool( `list_tasks` ).
    DATA(tasks) = answer->structured( )->get( `tasks` ).
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( tasks->items( ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `000015`
                                        act = tasks->get( `0/taskId` )->as_string( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `000001`
                                        act = tasks->get( `2/taskId` )->as_string( ) ).
  ENDMETHOD.

  METHOD lists_by_status.
    DATA(answer) = client->call_tool( name      = `list_tasks`
                                      arguments = `{"status":"done"}` ).
    DATA(tasks) = answer->structured( )->get( `tasks` ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( tasks->items( ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Book the room`
                                        act = tasks->get( `0/title` )->as_string( ) ).

    " The schema knows the two statuses; anything else never reaches the handler
    answer = client->call_tool( name      = `list_tasks`
                                arguments = `{"status":"waiting"}` ).
    cl_abap_unit_assert=>assert_true( answer->is_error( ) ).
  ENDMETHOD.

  METHOD limits_rows.
    DATA(answer) = client->call_tool( name      = `list_tasks`
                                      arguments = `{"maxRows":2}` ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( answer->structured( )->get( `tasks` )->items( ) ) ).
  ENDMETHOD.

  METHOD reads_task_by_short_number.
    DATA(answer) = client->call_tool( name      = `get_task`
                                      arguments = `{"taskId":"15"}` ).
    cl_abap_unit_assert=>assert_false( answer->is_error( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Call the customer`
                                        act = answer->structured( )->get( `title` )->as_string( ) ).
  ENDMETHOD.

  METHOD reports_unknown_task.
    DATA(answer) = client->call_tool( name      = `get_task`
                                      arguments = `{"taskId":"99"}` ).
    cl_abap_unit_assert=>assert_true( answer->is_error( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Task 99 does not exist`
                                        act = answer->text( ) ).

    answer = client->call_tool( name      = `complete_task`
                                arguments = `{"taskId":"abc"}` ).
    cl_abap_unit_assert=>assert_true( answer->is_error( ) ).
  ENDMETHOD.

  METHOD rejects_wrong_priority.
    DATA(answer) = client->call_tool( name      = `create_task`
                                      arguments = `{"title":"Too urgent","priority":0}` ).
    cl_abap_unit_assert=>assert_true( answer->is_error( ) ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*priority*`
                                         act = answer->text( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( client->call_tool( `list_tasks` )->structured( )->get( `tasks` )->items( ) ) ).
  ENDMETHOD.

  METHOD completes_task.
    DATA(answer) = client->call_tool( name      = `complete_task`
                                      arguments = `{"taskId":"1"}` ).
    cl_abap_unit_assert=>assert_equals( exp = `Task 000001 is done`
                                        act = answer->text( ) ).
    " Doing it again changes nothing and is no error
    answer = client->call_tool( name      = `complete_task`
                                arguments = `{"taskId":"1"}` ).
    cl_abap_unit_assert=>assert_false( answer->is_error( ) ).

    answer = client->call_tool( name      = `get_task`
                                arguments = `{"taskId":"1"}` ).
    cl_abap_unit_assert=>assert_equals( exp = `done`
                                        act = answer->structured( )->get( `status` )->as_string( ) ).
  ENDMETHOD.

  METHOD deletes_task.
    DATA(answer) = client->call_tool( name      = `delete_task`
                                      arguments = `{"taskId":"2"}` ).
    cl_abap_unit_assert=>assert_false( answer->is_error( ) ).
    answer = client->call_tool( name      = `delete_task`
                                arguments = `{"taskId":"2"}` ).
    cl_abap_unit_assert=>assert_false( answer->is_error( ) ).

    answer = client->call_tool( name      = `get_task`
                                arguments = `{"taskId":"2"}` ).
    cl_abap_unit_assert=>assert_true( answer->is_error( ) ).
  ENDMETHOD.

  METHOD fills_summary_prompt.
    DATA(answer) = client->get_prompt( name      = `summarize_task`
                                       arguments = `{"taskId":"15"}` ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( answer->messages ) ).
    cl_abap_unit_assert=>assert_char_cp( exp = `Read task 15 with get_task*`
                                         act = answer->messages[ 1 ]-text ).
  ENDMETHOD.

  METHOD plans_day_with_open_tasks.
    DATA(answer) = client->get_prompt( name      = `plan_day`
                                       arguments = `{"focus":"quick wins"}` ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( answer->messages ) ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*Focus on: quick wins.*`
                                         act = answer->messages[ 1 ]-text ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*Call the customer*Write the offer*`
                                         act = answer->messages[ 2 ]-text ).
    cl_abap_unit_assert=>assert_char_np( exp = `*Book the room*`
                                         act = answer->messages[ 2 ]-text ).
  ENDMETHOD.

  METHOD reads_guide.
    DATA(answer) = client->read_resource( `xmcp://tasks/guide` ).
    cl_abap_unit_assert=>assert_equals( exp = `text/markdown`
                                        act = answer->mime_type ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*Priority 1 is highest*`
                                         act = answer->text ).
  ENDMETHOD.

  METHOD reads_task_resource.
    DATA(answer) = client->read_resource( `xmcp://tasks/000001` ).
    cl_abap_unit_assert=>assert_equals( exp = `application/json`
                                        act = answer->mime_type ).
    cl_abap_unit_assert=>assert_equals( exp = `Write the offer`
                                        act = zcl_xmcp_json=>parse( answer->text )->get( `title` )->as_string( ) ).
  ENDMETHOD.

  METHOD finds_no_resource_for_gap.
    TRY.
        client->read_resource( `xmcp://tasks/000099` ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_xmcp_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = zcx_xmcp_error=>c_category-not_found
                                            act = error->category ).
    ENDTRY.
  ENDMETHOD.

  METHOD proposes_task_numbers.
    DATA(answer) = client->complete( uri_template = `xmcp://tasks/{taskId}`
                                     argument     = `taskId`
                                     prefix       = `00001` ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE zif_xmcp_json=>ty_names( ( `000015` ) )
                                        act = answer->values ).

    answer = client->complete( prompt   = `summarize_task`
                               argument = `taskId` ).
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( answer->values ) ).
  ENDMETHOD.

  METHOD proposes_focus_values.
    DATA(answer) = client->complete( prompt   = `plan_day`
                                     argument = `focus`
                                     prefix   = `q` ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE zif_xmcp_json=>ty_names( ( `quick wins` ) )
                                        act = answer->values ).
  ENDMETHOD.

  METHOD is_registered_by_installer.
    NEW zcl_xmcp_demo_install( )->run( IMPORTING failed = DATA(failed) ).
    cl_abap_unit_assert=>assert_false( failed ).
    cl_abap_unit_assert=>assert_bound( zcl_xmcp_registry=>server( area = `demo`
                                                                  name = `tasks` ) ).
  ENDMETHOD.

ENDCLASS.
