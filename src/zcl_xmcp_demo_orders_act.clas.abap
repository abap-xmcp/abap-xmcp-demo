"! <p class="shorttext synchronized" lang="en">XMCP demo: Order server without a commit of its own</p>
"! The tools of {@link zcl_xmcp_demo_orders} for a caller that owns the
"! transaction, as the action <em>Call</em> of the RAP tunnel does: the tools
"! change the business object and leave commit and rollback to the caller.
"! Called through an HTTP adapter, this server saves nothing.
"! Registered as <em>demo/orders-action</em> by {@link zcl_xmcp_demo_install}.
CLASS zcl_xmcp_demo_orders_act DEFINITION
  PUBLIC
  INHERITING FROM zcl_xmcp_demo_orders
  FINAL
  CREATE PUBLIC.

  PROTECTED SECTION.
    METHODS save REDEFINITION.
    METHODS undo REDEFINITION.

ENDCLASS.


CLASS zcl_xmcp_demo_orders_act IMPLEMENTATION.

  METHOD save.
    " The caller commits
    result = abap_true.
  ENDMETHOD.

  METHOD undo.
    " The caller rolls back; ROLLBACK ENTITIES is not allowed inside an action
    RETURN.
  ENDMETHOD.

ENDCLASS.
