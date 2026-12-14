*"* use this source file for your ABAP unit test classes

"! A server of the company: it inherits from the company base class and
"! contains no authorization code
CLASS ltd_server DEFINITION INHERITING FROM zcl_xmcp_demo_base CREATE PUBLIC.

  PROTECTED SECTION.
    METHODS define REDEFINITION.
    METHODS call_tool REDEFINITION.

ENDCLASS.


CLASS ltd_server IMPLEMENTATION.

  METHOD define.
    server->add_tool( name        = `read_order`
                      description = `Reads an order.` )->read_only( ) ##NO_TEXT.
    server->add_tool( name        = `change_order`
                      description = `Changes an order.` ) ##NO_TEXT.
    server->add_prompt( name        = `explain_order`
                        description = `Explains an order.` ##NO_TEXT
      )->user_text( `Explain the order.` ) ##NO_TEXT.
  ENDMETHOD.

  METHOD call_tool.
    result->set_text( |{ call->name( ) } was called| ) ##NO_TEXT.
  ENDMETHOD.

ENDCLASS.


"! The same server with a stand-in for the authorization check of the
"! company: the test decides what the user may do and sees what was asked
CLASS ltd_checked_server DEFINITION INHERITING FROM ltd_server CREATE PUBLIC.

  PUBLIC SECTION.
    DATA allowed_activities TYPE string.
    DATA asked_area TYPE string.
    DATA asked_name TYPE string.

  PROTECTED SECTION.
    METHODS is_authorized REDEFINITION.

ENDCLASS.


CLASS ltd_checked_server IMPLEMENTATION.

  METHOD is_authorized.
    asked_area = area.
    asked_name = name.
    result = xsdbool( allowed_activities CS activity ).
  ENDMETHOD.

ENDCLASS.


CLASS ltc_base DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    DATA server TYPE REF TO ltd_checked_server.
    DATA client TYPE REF TO zcl_xmcp_test_client.

    METHODS setup.

    METHODS allows_reading_with_display FOR TESTING RAISING zcx_xmcp_error.
    METHODS allows_changing_with_change FOR TESTING RAISING zcx_xmcp_error.
    METHODS refuses_change_without_change FOR TESTING RAISING zcx_xmcp_error.
    METHODS refuses_tool_without_display FOR TESTING.
    METHODS refuses_prompt_without_display FOR TESTING.
    METHODS asks_for_registered_server FOR TESTING RAISING zcx_xmcp_error.
    METHODS example_allows_everything FOR TESTING RAISING zcx_xmcp_error.

ENDCLASS.


CLASS ltc_base IMPLEMENTATION.

  METHOD setup.
    server = NEW #( ).
    client = zcl_xmcp_test_client=>for_server( server )->with_context( VALUE #( user        = `CLARA`
                                                                                server_area = `sales`
                                                                                server_name = `orders` ) ).
  ENDMETHOD.

  METHOD allows_reading_with_display.
    server->allowed_activities = zcl_xmcp_demo_base=>c_activity-display.

    DATA(answer) = client->call_tool( `read_order` ).

    cl_abap_unit_assert=>assert_false( answer->is_error( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `read_order was called`
                                        act = answer->text( ) ).
  ENDMETHOD.

  METHOD allows_changing_with_change.
    server->allowed_activities = |{ zcl_xmcp_demo_base=>c_activity-display } { zcl_xmcp_demo_base=>c_activity-change }|.

    cl_abap_unit_assert=>assert_false( client->call_tool( `change_order` )->is_error( ) ).
  ENDMETHOD.

  METHOD refuses_change_without_change.
    " The user reaches the server, so the refusal is the answer of the tool
    server->allowed_activities = zcl_xmcp_demo_base=>c_activity-display.

    DATA(answer) = client->call_tool( `change_order` ).

    cl_abap_unit_assert=>assert_true( answer->is_error( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `You are not authorized to use the tool change_order: it changes data`
                                        act = answer->text( ) ).
  ENDMETHOD.

  METHOD refuses_tool_without_display.
    " The user does not reach the server at all: the request is refused
    TRY.
        client->call_tool( `read_order` ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_xmcp_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = zcx_xmcp_error=>c_category-forbidden
                                            act = error->category ).
        cl_abap_unit_assert=>assert_equals( exp = `You are not authorized to use the server sales/orders`
                                            act = error->text ).
    ENDTRY.
  ENDMETHOD.

  METHOD refuses_prompt_without_display.
    TRY.
        client->get_prompt( `explain_order` ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_xmcp_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = zcx_xmcp_error=>c_category-forbidden
                                            act = error->category ).
    ENDTRY.
  ENDMETHOD.

  METHOD asks_for_registered_server.
    server->allowed_activities = zcl_xmcp_demo_base=>c_activity-display.

    client->call_tool( `read_order` ).

    cl_abap_unit_assert=>assert_equals( exp = `sales`
                                        act = server->asked_area ).
    cl_abap_unit_assert=>assert_equals( exp = `orders`
                                        act = server->asked_name ).
  ENDMETHOD.

  METHOD example_allows_everything.
    " Without a check of the company the example refuses nobody
    DATA(open_client) = zcl_xmcp_test_client=>for_server( NEW ltd_server( ) ).

    cl_abap_unit_assert=>assert_false( open_client->call_tool( `change_order` )->is_error( ) ).
  ENDMETHOD.

ENDCLASS.
