*"* use this source file for your ABAP unit test classes

"! The test plays the caller that owns the transaction: it calls a tool,
"! looks into the table, commits and looks again. View and table of the
"! business object are replaced as in the tests of the superclass.
CLASS ltc_orders_act DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    CLASS-DATA read_side TYPE REF TO if_cds_test_environment.
    CLASS-DATA save_side TYPE REF TO if_osql_test_environment.

    DATA client TYPE REF TO zcl_xmcp_test_client.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.

    METHODS status_in_table
      IMPORTING order_id      TYPE zxmcp_demo_order-order_id
      RETURNING VALUE(result) TYPE string.

    METHODS create_waits_for_the_caller FOR TESTING RAISING zcx_xmcp_error.
    METHODS release_waits_for_the_caller FOR TESTING RAISING zcx_xmcp_error.
    METHODS delete_waits_for_the_caller FOR TESTING RAISING zcx_xmcp_error.
    METHODS rollback_of_caller_drops_order FOR TESTING RAISING zcx_xmcp_error.
    METHODS refuses_number_in_use FOR TESTING RAISING zcx_xmcp_error.
    METHODS is_registered_by_installer FOR TESTING RAISING zcx_xmcp_error.

ENDCLASS.


CLASS ltc_orders_act IMPLEMENTATION.

  METHOD class_setup.
    read_side = cl_cds_test_environment=>create( i_for_entity = 'ZXMCP_R_DEMOORDER' ).
    save_side = cl_osql_test_environment=>create( VALUE #( ( 'ZXMCP_DEMO_ORDER' ) ( 'ZXMCP_SERVER' ) ) ).
  ENDMETHOD.

  METHOD class_teardown.
    ROLLBACK ENTITIES.
    read_side->destroy( ).
    save_side->destroy( ).
  ENDMETHOD.

  METHOD setup.
    DATA rows TYPE STANDARD TABLE OF zxmcp_demo_order WITH EMPTY KEY.

    ROLLBACK ENTITIES.
    read_side->clear_doubles( ).
    save_side->clear_doubles( ).
    rows = VALUE #( ( order_id = '000001' description = `Ten chairs` status = `open` )
                    ( order_id = '000002' description = `One table` status = `released` ) ).
    read_side->insert_test_data( rows ).
    save_side->insert_test_data( rows ).

    client = zcl_xmcp_test_client=>for_server( NEW zcl_xmcp_demo_orders_act( ) ).
  ENDMETHOD.

  METHOD status_in_table.
    SELECT SINGLE status FROM zxmcp_demo_order
      WHERE order_id = @order_id
      INTO @DATA(status).
    result = status.
  ENDMETHOD.

  METHOD create_waits_for_the_caller.
    DATA(answer) = client->call_tool( name      = `create_order`
                                      arguments = `{"orderId":"7","description":"Two lamps"}` ).
    cl_abap_unit_assert=>assert_false( answer->is_error( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `open`
                                        act = answer->structured( )->get( `status` )->as_string( ) ).
    " Not in the table yet: the tool has not committed
    cl_abap_unit_assert=>assert_initial( status_in_table( '000007' ) ).

    COMMIT ENTITIES.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = `open`
                                        act = status_in_table( '000007' ) ).
  ENDMETHOD.

  METHOD release_waits_for_the_caller.
    DATA(answer) = client->call_tool( name      = `release_order`
                                      arguments = `{"orderId":"1"}` ).
    cl_abap_unit_assert=>assert_false( answer->is_error( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `open`
                                        act = status_in_table( '000001' ) ).

    COMMIT ENTITIES.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = `released`
                                        act = status_in_table( '000001' ) ).
  ENDMETHOD.

  METHOD delete_waits_for_the_caller.
    DATA(answer) = client->call_tool( name      = `delete_order`
                                      arguments = `{"orderId":"2"}` ).
    cl_abap_unit_assert=>assert_false( answer->is_error( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `released`
                                        act = status_in_table( '000002' ) ).

    COMMIT ENTITIES.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_initial( status_in_table( '000002' ) ).
  ENDMETHOD.

  METHOD rollback_of_caller_drops_order.
    client->call_tool( name      = `create_order`
                       arguments = `{"orderId":"7","description":"Two lamps"}` ).

    ROLLBACK ENTITIES.
    COMMIT ENTITIES.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_initial( status_in_table( '000007' ) ).
  ENDMETHOD.

  METHOD refuses_number_in_use.
    DATA(answer) = client->call_tool( name      = `create_order`
                                      arguments = `{"orderId":"1","description":"Again"}` ).
    cl_abap_unit_assert=>assert_true( answer->is_error( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Order 000001 could not be created`
                                        act = answer->text( ) ).

    " Nothing of the refused order is saved by the commit of the caller
    COMMIT ENTITIES.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = `open`
                                        act = status_in_table( '000001' ) ).
  ENDMETHOD.

  METHOD is_registered_by_installer.
    NEW zcl_xmcp_demo_install( )->run( IMPORTING failed = DATA(failed) ).
    cl_abap_unit_assert=>assert_false( failed ).
    cl_abap_unit_assert=>assert_bound( zcl_xmcp_registry=>server( area = `demo`
                                                                  name = `orders-action` ) ).
  ENDMETHOD.

ENDCLASS.
