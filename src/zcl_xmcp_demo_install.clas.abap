"! <p class="shorttext synchronized" lang="en">XMCP demo: Registers the example servers</p>
"! Console app: run it once (F9) to make the example servers reachable.
CLASS zcl_xmcp_demo_install DEFINITION
  PUBLIC
  INHERITING FROM zcl_xmcp_installer
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    CONSTANTS c_area TYPE string VALUE `demo`.

  PROTECTED SECTION.
    METHODS install REDEFINITION.

ENDCLASS.


CLASS zcl_xmcp_demo_install IMPLEMENTATION.

  METHOD install.
    register( area        = c_area
              name        = `tasks`
              class_name  = `ZCL_XMCP_DEMO_TASKS`
              description = `Example: task list` ) ##NO_TEXT.
    register( area        = c_area
              name        = `orders`
              class_name  = `ZCL_XMCP_DEMO_ORDERS`
              description = `Example: orders on a RAP object` ) ##NO_TEXT.
    register( area        = c_area
              name        = `orders-action`
              class_name  = `ZCL_XMCP_DEMO_ORDERS_ACT`
              description = `Example: orders, for the action of the RAP tunnel` ) ##NO_TEXT.
  ENDMETHOD.

ENDCLASS.
