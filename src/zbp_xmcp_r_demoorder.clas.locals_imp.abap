CLASS lhc_order DEFINITION INHERITING FROM cl_abap_behavior_handler FINAL.

  PRIVATE SECTION.
    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR order RESULT result.

    METHODS release FOR MODIFY
      IMPORTING keys FOR ACTION order~release RESULT result.

    METHODS set_open FOR DETERMINE ON MODIFY
      IMPORTING keys FOR order~setopen.

ENDCLASS.


CLASS lhc_order IMPLEMENTATION.

  METHOD get_global_authorizations.
    " An example without roles: every user may do everything. A real
    " business object checks its authorization object here.
    RETURN.
  ENDMETHOD.

  METHOD release.
    READ ENTITIES OF zxmcp_r_demoorder IN LOCAL MODE
         ENTITY order
         FIELDS ( status ) WITH CORRESPONDING #( keys )
         RESULT DATA(orders).

    " The framework does not refuse an action on an order that does not exist
    LOOP AT keys ASSIGNING FIELD-SYMBOL(<key>).
      IF NOT line_exists( orders[ KEY entity COMPONENTS %tky = <key>-%tky ] ).
        APPEND VALUE #( %tky        = <key>-%tky
                        %fail-cause = if_abap_behv=>cause-not_found ) TO failed-order.
      ENDIF.
    ENDLOOP.

    LOOP AT orders ASSIGNING FIELD-SYMBOL(<order>) WHERE status = zbp_xmcp_r_demoorder=>c_status-released.
      APPEND VALUE #( %tky = <order>-%tky ) TO failed-order.
      APPEND VALUE #( %tky = <order>-%tky
                      %msg = new_message_with_text( severity = if_abap_behv_message=>severity-error
                                                    text     = |Order { <order>-orderid } is already released| ) )
             TO reported-order ##NO_TEXT.
    ENDLOOP.
    DELETE orders WHERE status = zbp_xmcp_r_demoorder=>c_status-released.

    MODIFY ENTITIES OF zxmcp_r_demoorder IN LOCAL MODE
           ENTITY order
           UPDATE FIELDS ( status )
           WITH VALUE #( FOR order IN orders
                         ( %tky   = order-%tky
                           status = zbp_xmcp_r_demoorder=>c_status-released ) ).

    READ ENTITIES OF zxmcp_r_demoorder IN LOCAL MODE
         ENTITY order
         ALL FIELDS WITH VALUE #( FOR order IN orders ( %tky = order-%tky ) )
         RESULT DATA(released).
    result = VALUE #( FOR order IN released
                      ( %tky   = order-%tky
                        %param = order ) ).
  ENDMETHOD.

  METHOD set_open.
    MODIFY ENTITIES OF zxmcp_r_demoorder IN LOCAL MODE
           ENTITY order
           UPDATE FIELDS ( status )
           WITH VALUE #( FOR key IN keys
                         ( %tky   = key-%tky
                           status = zbp_xmcp_r_demoorder=>c_status-open ) ).
  ENDMETHOD.

ENDCLASS.
