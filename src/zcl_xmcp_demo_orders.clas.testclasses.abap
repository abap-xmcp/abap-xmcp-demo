*"* use this source file for your ABAP unit test classes

"! Runs the tools against the real business object without writing to the
"! database. The business object reads through its CDS view and saves into
"! its table, so both are replaced: the view by a CDS test double, the
"! table by an SQL test double. The two doubles do not know each other;
"! what a tool has saved is therefore checked in the table.
CLASS ltc_orders DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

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

    METHODS reads_order FOR TESTING RAISING zcx_xmcp_error.
    METHODS reports_unknown_order FOR TESTING RAISING zcx_xmcp_error.
    METHODS creates_open_order FOR TESTING RAISING zcx_xmcp_error.
    METHODS refuses_number_in_use FOR TESTING RAISING zcx_xmcp_error.
    METHODS releases_order FOR TESTING RAISING zcx_xmcp_error.
    METHODS refuses_second_release FOR TESTING RAISING zcx_xmcp_error.
    METHODS refuses_release_of_unknown FOR TESTING RAISING zcx_xmcp_error.
    METHODS deletes_order FOR TESTING RAISING zcx_xmcp_error.
    METHODS deletes_unknown_without_error FOR TESTING RAISING zcx_xmcp_error.
    METHODS is_registered_by_installer FOR TESTING RAISING zcx_xmcp_error.

ENDCLASS.


CLASS ltc_orders IMPLEMENTATION.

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

    " Empties the buffer of the business object left by the test before
    ROLLBACK ENTITIES.
    read_side->clear_doubles( ).
    save_side->clear_doubles( ).
    rows = VALUE #( ( order_id = '000001' description = `Ten chairs` status = `open` )
                    ( order_id = '000002' description = `One table` status = `released` ) ).
    read_side->insert_test_data( rows ).
    save_side->insert_test_data( rows ).

    client = zcl_xmcp_test_client=>for_server( NEW zcl_xmcp_demo_orders( ) ).
  ENDMETHOD.

  METHOD status_in_table.
    SELECT SINGLE status FROM zxmcp_demo_order
      WHERE order_id = @order_id
      INTO @DATA(status).
    result = status.
  ENDMETHOD.

  METHOD reads_order.
    DATA(answer) = client->call_tool( name      = `get_order`
                                      arguments = `{"orderId":"2"}` ).
    cl_abap_unit_assert=>assert_false( answer->is_error( ) ).
    DATA(order) = answer->structured( ).
    cl_abap_unit_assert=>assert_equals( exp = `000002`
                                        act = order->get( `orderId` )->as_string( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `One table`
                                        act = order->get( `description` )->as_string( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `released`
                                        act = order->get( `status` )->as_string( ) ).
  ENDMETHOD.

  METHOD reports_unknown_order.
    DATA(answer) = client->call_tool( name      = `get_order`
                                      arguments = `{"orderId":"99"}` ).
    cl_abap_unit_assert=>assert_true( answer->is_error( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Order 000099 does not exist`
                                        act = answer->text( ) ).
  ENDMETHOD.

  METHOD creates_open_order.
    DATA(answer) = client->call_tool( name      = `create_order`
                                      arguments = `{"orderId":"7","description":"Two lamps"}` ).
    cl_abap_unit_assert=>assert_false( answer->is_error( ) ).
    DATA(order) = answer->structured( ).
    cl_abap_unit_assert=>assert_equals( exp = `000007`
                                        act = order->get( `orderId` )->as_string( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Two lamps`
                                        act = order->get( `description` )->as_string( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `open`
                                        act = order->get( `status` )->as_string( ) ).

    " The order is in the table: the tool has committed
    cl_abap_unit_assert=>assert_equals( exp = `open`
                                        act = status_in_table( '000007' ) ).
  ENDMETHOD.

  METHOD refuses_number_in_use.
    DATA(answer) = client->call_tool( name      = `create_order`
                                      arguments = `{"orderId":"1","description":"Again"}` ).
    cl_abap_unit_assert=>assert_true( answer->is_error( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Order 000001 could not be created`
                                        act = answer->text( ) ).
  ENDMETHOD.

  METHOD releases_order.
    DATA(answer) = client->call_tool( name      = `release_order`
                                      arguments = `{"orderId":"1"}` ).
    cl_abap_unit_assert=>assert_false( answer->is_error( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Order 000001 is released`
                                        act = answer->text( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `released`
                                        act = status_in_table( '000001' ) ).
  ENDMETHOD.

  METHOD refuses_second_release.
    DATA(answer) = client->call_tool( name      = `release_order`
                                      arguments = `{"orderId":"2"}` ).
    cl_abap_unit_assert=>assert_true( answer->is_error( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Order 000002 could not be released`
                                        act = answer->text( ) ).
  ENDMETHOD.

  METHOD refuses_release_of_unknown.
    DATA(answer) = client->call_tool( name      = `release_order`
                                      arguments = `{"orderId":"99"}` ).
    cl_abap_unit_assert=>assert_true( answer->is_error( ) ).
    cl_abap_unit_assert=>assert_initial( status_in_table( '000099' ) ).
  ENDMETHOD.

  METHOD deletes_order.
    DATA(answer) = client->call_tool( name      = `delete_order`
                                      arguments = `{"orderId":"2"}` ).
    cl_abap_unit_assert=>assert_false( answer->is_error( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Order 000002 is deleted`
                                        act = answer->text( ) ).
    cl_abap_unit_assert=>assert_initial( status_in_table( '000002' ) ).
    cl_abap_unit_assert=>assert_equals( exp = `open`
                                        act = status_in_table( '000001' ) ).
  ENDMETHOD.

  METHOD deletes_unknown_without_error.
    DATA(answer) = client->call_tool( name      = `delete_order`
                                      arguments = `{"orderId":"99"}` ).
    cl_abap_unit_assert=>assert_false( answer->is_error( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `released`
                                        act = status_in_table( '000002' ) ).
  ENDMETHOD.

  METHOD is_registered_by_installer.
    NEW zcl_xmcp_demo_install( )->run( IMPORTING failed = DATA(failed) ).
    cl_abap_unit_assert=>assert_false( failed ).
    cl_abap_unit_assert=>assert_bound( zcl_xmcp_registry=>server( area = `demo`
                                                                  name = `orders` ) ).
  ENDMETHOD.

ENDCLASS.
