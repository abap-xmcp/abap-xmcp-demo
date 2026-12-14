"! <p class="shorttext synchronized" lang="en">XMCP demo: Company base class with authorization</p>
"! Example of the layer between the add-on and the servers of a company:
"! the authorization is checked here once, and every server that inherits
"! from this class is protected without code of its own. Using a server
"! needs the activity display; a tool that is not declared as read-only
"! needs the activity change in addition.
"! <br/>The add-on delivers no authorization object, so the example allows
"! everything: a company replaces the body of is_authorized by the check
"! of its own authorization object.
CLASS zcl_xmcp_demo_base DEFINITION
  PUBLIC
  INHERITING FROM zcl_xmcp_server
  ABSTRACT
  CREATE PUBLIC.

  PUBLIC SECTION.
    TYPES ty_activity TYPE c LENGTH 2.

    CONSTANTS:
      BEGIN OF c_activity,
        change  TYPE ty_activity VALUE '02',
        display TYPE ty_activity VALUE '03',
      END OF c_activity.

  PROTECTED SECTION.
    " Final: a server cannot switch the check off. Raises the exception
    " with category forbidden when the user may not use the server.
    METHODS check_authorization FINAL REDEFINITION.

    " Final: a tool that changes data needs the activity change. A server
    " that needs a step of its own before a tool does it in call_tool.
    METHODS before_tool FINAL REDEFINITION.

    "! The one place that asks the authorization concept of the company
    "! @parameter activity | One of c_activity
    "! @parameter area     | Area of the server in the registry
    "! @parameter name     | Name of the server in the registry
    METHODS is_authorized
      IMPORTING activity      TYPE ty_activity
                area          TYPE string
                name          TYPE string
      RETURNING VALUE(result) TYPE abap_bool.

ENDCLASS.


CLASS zcl_xmcp_demo_base IMPLEMENTATION.

  METHOD check_authorization.
    IF is_authorized( activity = c_activity-display
                      area     = context->server_area( )
                      name     = context->server_name( ) ) = abap_false.
      " English by design: the text goes to the client
      RAISE EXCEPTION TYPE zcx_xmcp_error
        EXPORTING text     = |You are not authorized to use the server { context->server_area( ) }/{ context->server_name( ) }|
                  category = zcx_xmcp_error=>c_category-forbidden ##NO_TEXT.
    ENDIF.
  ENDMETHOD.

  METHOD before_tool.
    DATA(tool) = zif_xmcp_server~definition( )->tool( call->name( ) ).
    IF tool->read_only_hint = zcl_xmcp_tool=>c_hint-yes.
      RETURN.
    ENDIF.
    IF is_authorized( activity = c_activity-change
                      area     = context( )->server_area( )
                      name     = context( )->server_name( ) ) = abap_false.
      RAISE EXCEPTION TYPE zcx_xmcp_error
        EXPORTING text     = |You are not authorized to use the tool { call->name( ) }: it changes data|
                  category = zcx_xmcp_error=>c_category-forbidden ##NO_TEXT.
    ENDIF.
  ENDMETHOD.

  METHOD is_authorized.
    " Replace by the check of the company, for example AUTHORITY-CHECK with
    " the fields activity, area and name
    result = abap_true.
  ENDMETHOD.

ENDCLASS.

