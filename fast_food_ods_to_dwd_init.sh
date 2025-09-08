#! /bin/bash
#ods_to_dwd_init.sh all/表名 日期
#1、判断参数是否传入
if [ $# -lt 2 ]
then
	echo "必须传入all/表名以及数仓上线日期..."
	exit
fi

dwd_trade_order_detail_inc_sql="
with od as (
    select
        data.id,
        data.create_time,
        date_format(data.create_time,'yyyy-MM-dd') order_date,
        data.amount split_original_amount,
        data.sku_num,
        data.customer_id,
        data.order_info_id,
        data.product_group_id,
        data.product_sku_id,
        data.shop_id
    from ods_order_detail_inc where dt='$2' and type='bootstrap-insert'
),oi as (
    select
        data.id,
        data.actual_amount,
        data.original_amount,
        data.reduce_amount,
        data.promotion_id
    from ods_order_info_inc where dt='$2' and type='bootstrap-insert'
)
insert overwrite table dwd_trade_order_detail_inc partition (dt)
select
    od.id,
    create_time,
    order_date,
    split_original_amount,
    reduce_amount * split_original_amount / original_amount,
    reduce_amount * split_original_amount / original_amount,
    sku_num,
    customer_id,
    order_info_id,
    product_group_id,
    product_sku_id,
    shop_id,
    promotion_id,
    order_date
from od left join oi
on od.order_info_id = oi.id;
"

dwd_trade_pay_suc_detail_inc_sql="
with od as (
    select
        data.id,
        data.amount split_original_amount,
        data.sku_num,
        data.customer_id,
        data.order_info_id,
        data.product_group_id,
        data.product_sku_id,
        data.shop_id
    from ods_order_detail_inc where dt='$2' and type='bootstrap-insert'
),oi as (
    select
        data.id,
        data.promotion_id,
        data.actual_amount,
        data.original_amount,
        data.reduce_amount
    from ods_order_info_inc where dt='$2' and type='bootstrap-insert' and data.status!=1
),lg as (
    select
        data.create_time payment_time,
        date_format(data.create_time,'yyyy-MM-dd') payment_date,
        data.order_info_id
    from ods_order_status_log_inc where dt='$2' and type='bootstrap-insert' and data.status =2
)
insert overwrite table dwd_trade_pay_suc_detail_inc partition (dt)
select
    od.id,
    payment_time,
    payment_date,
    split_original_amount,
    reduce_amount * split_original_amount / original_amount,
    actual_amount * split_original_amount / original_amount,
    sku_num,
    customer_id,
    od.order_info_id,
    product_group_id,
    product_sku_id,
    shop_id,
    promotion_id,
    payment_date
from od inner join oi --只需要支付成功订单明细
on od.order_info_id = oi.id
left join lg
on od.order_info_id = lg.order_info_id;
"

dwd_trade_refund_detail_inc_sql="
with od as (
    select
        data.id,
        data.amount,
        data.sku_num,
        data.customer_id,
        data.order_info_id,
        data.product_group_id,
        data.product_sku_id,
        data.shop_id
    from ods_order_detail_inc where dt='$2' and type='bootstrap-insert'
),oi as (
    select
        data.id,
        data.actual_amount,
        data.original_amount,
        data.reduce_amount,
        data.promotion_id
    from ods_order_info_inc where dt='$2' and type='bootstrap-insert' and data.status in (4,5,6)
),og as (
    select
        data.order_info_id,
        data.create_time ,
        date_format(data.create_time,'yyyy-MM-dd') refund_date
    from ods_order_status_log_inc where dt='$2' and type='bootstrap-insert' and data.status=5
)
insert overwrite table dwd_trade_refund_detail_inc partition (dt)
select
    od.id,
    og.create_time,
    og.refund_date,
    od.amount,
    reduce_amount * od.amount / oi.original_amount,
    actual_amount * od.amount / oi.original_amount,
    sku_num,
    customer_id,
    od.order_info_id,
    product_group_id,
    product_sku_id,
    shop_id,
    promotion_id,
    refund_date
from od inner join og
on od.order_info_id = og.order_info_id
left join oi
on od.order_info_id = oi.id;
"

dwd_trade_refund_payment_inc_sql="
with od as (
    select
        data.id,
        data.amount,
        data.sku_num,
        data.customer_id,
        data.order_info_id,
        data.product_group_id,
        data.product_sku_id,
        data.shop_id
    from ods_order_detail_inc where dt='$2' and type='bootstrap-insert'
),oi as (
    select
        data.id,
        data.original_amount,
        data.reduce_amount,
        data.actual_amount,
        data.promotion_id
    from ods_order_info_inc where dt='$2' and type='bootstrap-insert' and data.status in(4,6)
),og as (
    select
        data.order_info_id,
        data.create_time,
        date_format(data.create_time,'yyyy-MM-dd') refund_pay_suc_date
    from ods_order_status_log_inc where dt='$2' and type='bootstrap-insert' and data.status=6
)
insert overwrite table dwd_trade_refund_payment_inc partition (dt)
select
    od.id,
    og.create_time,
    refund_pay_suc_date,
    od.amount,
    reduce_amount * od.amount / oi.original_amount,
    actual_amount * od.amount / oi.original_amount,
       sku_num,
    customer_id,
    od.order_info_id,
    product_group_id,
    product_sku_id,
    shop_id,
    promotion_id,
    refund_pay_suc_date
from od join og
on od.order_info_id = og.order_info_id
left join oi
on od.order_info_id = oi.id;
"

dwd_interaction_comment_inc_sql="
with od as (
    select
        data.id,
        data.amount,
        data.sku_num,
        data.customer_id,
        data.order_info_id,
        data.product_group_id,
        data.product_sku_id,
        data.shop_id
    from ods_order_detail_inc where dt='$2' and type='bootstrap-insert'
),oi as (
    select
        data.id,
        data.original_amount,
        data.reduce_amount,
        data.actual_amount,
        data.promotion_id,
        data.rating
    from ods_order_info_inc where dt='$2' and type='bootstrap-insert' and data.status in (4,5,6)
),og as (
    select
        data.order_info_id,
        data.create_time,
        date_format(data.create_time,'yyyy-MM-dd') comment_date
    from ods_order_status_log_inc where dt='$2' and type='bootstrap-insert' and data.status=4
)
insert overwrite table dwd_interaction_comment_inc partition (dt)
select
    od.id,
    create_time,
    comment_date,
    od.amount,
    reduce_amount * od.amount / oi.original_amount,
    actual_amount * od.amount / oi.original_amount,
    rating,
    sku_num,
    customer_id,
    od.order_info_id,
    product_group_id,
    product_sku_id,
    shop_id,
    promotion_id,
    comment_date
from od inner join og
on od.order_info_id = og.order_info_id
left join oi
on od.order_info_id = oi.id;
"
#2、根据表名匹配加载执行
case $1 in
"all")
	/opt/module/hive/bin/hive -e "use fast_food;set hive.exec.dynamic.partition.mode=nonstrict;${dwd_interaction_comment_inc_sql};${dwd_trade_order_detail_inc_sql};${dwd_trade_pay_suc_detail_inc_sql};${dwd_trade_refund_detail_inc_sql};${dwd_trade_refund_payment_inc_sql}"
;;
"dwd_interaction_comment_inc")
    /opt/module/hive/bin/hive -e "use fast_food;set hive.exec.dynamic.partition.mode=nonstrict;${dwd_interaction_comment_inc_sql}"
;;
"dwd_trade_order_detail_inc")
    /opt/module/hive/bin/hive -e "use fast_food;set hive.exec.dynamic.partition.mode=nonstrict;${dwd_trade_order_detail_inc_sql}"
;;
"dwd_trade_pay_suc_detail_inc")
    /opt/module/hive/bin/hive -e "use fast_food;set hive.exec.dynamic.partition.mode=nonstrict;${dwd_trade_pay_suc_detail_inc_sql}"
;;
"dwd_trade_refund_detail_inc")
    /opt/module/hive/bin/hive -e "use fast_food;set hive.exec.dynamic.partition.mode=nonstrict;${dwd_trade_refund_detail_inc_sql}"
;;
"dwd_trade_refund_payment_inc")
    /opt/module/hive/bin/hive -e "use fast_food;set hive.exec.dynamic.partition.mode=nonstrict;${dwd_trade_refund_payment_inc_sql}"
;;
*)
	echo "表名输入错误..."
;;
esac