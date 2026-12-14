"! <p class="shorttext synchronized" lang="en">XMCP demo: Behaviour of the order</p>
CLASS zbp_xmcp_r_demoorder DEFINITION
  PUBLIC
  ABSTRACT
  FINAL
  FOR BEHAVIOR OF zxmcp_r_demoorder.

  PUBLIC SECTION.
    CONSTANTS:
      BEGIN OF c_status,
        open     TYPE zxmcp_demo_order-status VALUE 'open',
        released TYPE zxmcp_demo_order-status VALUE 'released',
      END OF c_status.

ENDCLASS.


CLASS zbp_xmcp_r_demoorder IMPLEMENTATION.
ENDCLASS.
