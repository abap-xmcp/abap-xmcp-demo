"! <p class="shorttext synchronized" lang="en">XMCP demo: Order server on a RAP object</p>
"! Example of a server on top of a RAP business object: the tools call
"! <em>ZXMCP_R_DemoOrder</em> with EML and change nothing in the object.
"! A tool that changes data ends with COMMIT ENTITIES; such a server is
"! reached through an HTTP adapter, not through the RAP tunnel.
"! Registered as <em>demo/orders</em> by {@link zcl_xmcp_demo_install}.
"! {@link zcl_xmcp_demo_orders_act} is the same server for a caller that
"! owns the transaction itself.
CLASS zcl_xmcp_demo_orders DEFINITION
  PUBLIC
  INHERITING FROM zcl_xmcp_server
  CREATE PUBLIC.

  PUBLIC SECTION.
    CONSTANTS:
      BEGIN OF c_tool,
        get_order     TYPE string VALUE `get_order`,
        create_order  TYPE string VALUE `create_order`,
        release_order TYPE string VALUE `release_order`,
        delete_order  TYPE string VALUE `delete_order`,
      END OF c_tool.

    TYPES:
      "! An order as the client sees it: orderId, description, status
      BEGIN OF ty_order,
        order_id    TYPE string,
        description TYPE string,
        status      TYPE string,
      END OF ty_order.

  PROTECTED SECTION.
    METHODS define REDEFINITION.
    METHODS call_tool REDEFINITION.

    "! Ends the transaction of a tool that has changed data. Here the tool
    "! owns the transaction: nobody else commits.
    "! @parameter result | False when the business object refused to save
    METHODS save
      RETURNING VALUE(result) TYPE abap_bool.

    "! Takes a refused change out of the buffer of the business object
    METHODS undo.

  PRIVATE SECTION.
    TYPES ty_key TYPE zxmcp_demo_order-order_id.

    "! @parameter result | Initial when there is no such order
    METHODS read_order
      IMPORTING order_id      TYPE ty_key
      RETURNING VALUE(result) TYPE ty_order.

    "! Accepts 7 as well as 000007; anything that is no number becomes 000000
    METHODS key_of
      IMPORTING order_id      TYPE string
      RETURNING VALUE(result) TYPE ty_key.

ENDCLASS.


CLASS zcl_xmcp_demo_orders IMPLEMENTATION.

  METHOD define.
    " English by design: the texts of a server go to the model
    server->set_title( `Orders` )->set_version( `1.0.0` ) ##NO_TEXT.

    DATA(tool) = server->add_tool( name        = c_tool-get_order
                                   description = `Reads one order.` ) ##NO_TEXT.
    tool->read_only( )->open_world( abap_false ).
    tool->input( )->add_string( name        = `orderId`
                                description = `Number of the order` ##NO_TEXT
                                required    = abap_true ).
    tool->output_from( VALUE ty_order( ) ).

    tool = server->add_tool( name        = c_tool-create_order
                             description = `Creates an open order under the given number.` ) ##NO_TEXT.
    tool->destructive( abap_false )->open_world( abap_false ).
    tool->input( )->add_string( name        = `orderId`
                                description = `Number of the new order, up to 6 digits` ##NO_TEXT
                                required    = abap_true
               )->add_string( name        = `description`
                              description = `What is ordered` ##NO_TEXT
                              required    = abap_true
                              max_length  = 80 ).
    tool->output_from( VALUE ty_order( ) ).

    tool = server->add_tool( name        = c_tool-release_order
                             description = `Releases an open order.` ) ##NO_TEXT.
    tool->destructive( abap_false )->open_world( abap_false ).
    tool->input( )->add_string( name        = `orderId`
                                description = `Number of the order` ##NO_TEXT
                                required    = abap_true ).

    tool = server->add_tool( name        = c_tool-delete_order
                             description = `Deletes an order for good.` ) ##NO_TEXT.
    tool->destructive( )->idempotent( )->open_world( abap_false ).
    tool->input( )->add_string( name        = `orderId`
                                description = `Number of the order` ##NO_TEXT
                                required    = abap_true ).
  ENDMETHOD.

  METHOD call_tool.
    DATA(order_id) = key_of( call->get( `orderId` )->as_string( ) ).

    CASE call->name( ).
      WHEN c_tool-get_order.
        DATA(order) = read_order( order_id ).
        IF order IS INITIAL.
          result->fail( |Order { order_id } does not exist| ) ##NO_TEXT.
        ELSE.
          result->set_data( order ).
        ENDIF.

      WHEN c_tool-create_order.
        MODIFY ENTITIES OF zxmcp_r_demoorder
               ENTITY order
               CREATE FIELDS ( orderid description )
               WITH VALUE #( ( %cid        = `new`
                               orderid     = order_id
                               description = call->get( `description` )->as_string( ) ) )
               FAILED DATA(create_failed).
        IF create_failed IS NOT INITIAL.
          undo( ).
          result->fail( |Order { order_id } could not be created| ) ##NO_TEXT.
          RETURN.
        ENDIF.
        " Read before the commit: the status is set by the business object
        order = read_order( order_id ).
        IF save( ) = abap_false.
          result->fail( |Order { order_id } could not be saved| ) ##NO_TEXT.
          RETURN.
        ENDIF.
        result->set_data( order ).

      WHEN c_tool-release_order.
        MODIFY ENTITIES OF zxmcp_r_demoorder
               ENTITY order
               EXECUTE release FROM VALUE #( ( orderid = order_id ) )
               FAILED DATA(release_failed).
        IF release_failed IS NOT INITIAL.
          undo( ).
          result->fail( |Order { order_id } could not be released| ) ##NO_TEXT.
          RETURN.
        ENDIF.
        IF save( ) = abap_false.
          result->fail( |Order { order_id } could not be saved| ) ##NO_TEXT.
          RETURN.
        ENDIF.
        result->set_text( |Order { order_id } is released| ) ##NO_TEXT.

      WHEN c_tool-delete_order.
        " Deleting what is not there is no error: the tool is idempotent
        IF read_order( order_id ) IS NOT INITIAL.
          MODIFY ENTITIES OF zxmcp_r_demoorder
                 ENTITY order
                 DELETE FROM VALUE #( ( orderid = order_id ) )
                 FAILED DATA(delete_failed).
          IF delete_failed IS NOT INITIAL.
            undo( ).
            result->fail( |Order { order_id } could not be deleted| ) ##NO_TEXT.
            RETURN.
          ENDIF.
          IF save( ) = abap_false.
            result->fail( |Order { order_id } could not be saved| ) ##NO_TEXT.
            RETURN.
          ENDIF.
        ENDIF.
        result->set_text( |Order { order_id } is deleted| ) ##NO_TEXT.
    ENDCASE.
  ENDMETHOD.

  METHOD read_order.
    READ ENTITIES OF zxmcp_r_demoorder
         ENTITY order
         ALL FIELDS WITH VALUE #( ( orderid = order_id ) )
         RESULT DATA(orders).
    IF orders IS NOT INITIAL.
      result = VALUE #( order_id    = orders[ 1 ]-orderid
                        description = orders[ 1 ]-description
                        status      = orders[ 1 ]-status ).
    ENDIF.
  ENDMETHOD.

  METHOD key_of.
    IF order_id CO `0123456789` AND strlen( order_id ) <= 6.
      result = order_id.
    ENDIF.
  ENDMETHOD.

  METHOD save.
    COMMIT ENTITIES.
    result = xsdbool( sy-subrc = 0 ).
  ENDMETHOD.

  METHOD undo.
    ROLLBACK ENTITIES.
  ENDMETHOD.

ENDCLASS.
