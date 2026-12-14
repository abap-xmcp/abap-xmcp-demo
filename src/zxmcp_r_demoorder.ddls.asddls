@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'XMCP demo: Order'
define root view entity ZXMCP_R_DemoOrder
  as select from zxmcp_demo_order
{
  key order_id    as OrderId,
      description as Description,
      status      as Status
}
