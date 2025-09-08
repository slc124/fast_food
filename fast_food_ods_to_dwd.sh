#! /bin/bash
#ods_to_dwd.sh all/表名 [日期]
#1、判断表名是否传入
if [ $# -lt 1 ]
then
	echo "必须输入all/表名..."
	exit
fi
#2、日期是否传入
[ "$2" ] && datestr=$2 || datestr=$(date -d '-1 day' +%F)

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
    from ods_order_detail_inc where dt='${datestr}' and type='insert'
),oi as (
    select
        data.id,
        data.actual_amount,
        data.original_amount,
        data.reduce_amount,
        data.promotion_id
    from ods_order_info_inc where dt='${datestr}' and type='insert'
)
insert overwrite table dwd_trade_order_detail_inc partition (dt='${datestr}')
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
    promotion_id
from od left join oi
on od.order_info_id = oi.id;
"

dwd_trade_pay_suc_detail_inc_sql="
with od as (
    --今天支付的订单可能是昨天下的,也可能是今天下的
    select
        data.id,
        data.amount split_original_amount,
        data.sku_num,
        data.customer_id,
        data.order_info_id,
        data.product_group_id,
        data.product_sku_id,
        data.shop_id
    from ods_order_detail_inc where dt in ('${datestr}',date_sub('${datestr}',1)) and type in ('bootstrap-insert','insert')
),oi as (
    select
        data.id,
        data.promotion_id,
        data.actual_amount,
        data.original_amount,
        data.reduce_amount,
        data.update_time payment_time,
        date_format(data.update_time,'yyyy-MM-dd') payment_date
    from ods_order_info_inc where dt = '${datestr}' and type='update' and array_contains(  map_keys(old) , 'status') and data.status=2
)
insert overwrite table dwd_trade_pay_suc_detail_inc partition (dt='${datestr}')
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
    promotion_id
from od inner join oi
on od.order_info_id = oi.id;
"

dwd_trade_refund_detail_inc_sql="
with od as (
    --今天推的订单可能是今天下的,也可能是昨天下的
    select
        data.id,
        data.amount,
        data.sku_num,
        data.customer_id,
        data.order_info_id,
        data.product_group_id,
        data.product_sku_id,
        data.shop_id
    from ods_order_detail_inc where dt in ('${datestr}',date_sub('${datestr}',1)) and type in('insert','bootstrap-insert')
),oi as (
    select
        data.id,
        data.actual_amount,
        data.original_amount,
        data.reduce_amount,
        data.promotion_id,
        data.update_time,
        date_format(data.update_time,'yyyy-MM-dd') refund_date
    from ods_order_info_inc where dt='${datestr}' and type='update' and array_contains( map_keys(old),'status' ) and data.status=5
)
insert overwrite table dwd_trade_refund_detail_inc partition (dt='${datestr}')
select
    od.id,
    update_time,
    refund_date,
    od.amount,
    reduce_amount * od.amount / oi.original_amount,
    actual_amount * od.amount / oi.original_amount,
    sku_num,
    customer_id,
    od.order_info_id,
    product_group_id,
    product_sku_id,
    shop_id,
    promotion_id
from od inner join oi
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
    from ods_order_detail_inc where dt in ('${datestr}',date_sub('${datestr}',1)) and type in ('insert','bootstrap-insert')
),oi as (
    select
        data.id,
        data.original_amount,
        data.reduce_amount,
        data.actual_amount,
        data.promotion_id,
        data.update_time,
        date_format(data.update_time,'yyyy-MM-dd') refund_pay_suc_date
    from ods_order_info_inc where dt='${datestr}' and type='update' and array_contains(map_keys(old),'status') and data.status=6
)
insert overwrite table dwd_trade_refund_payment_inc partition (dt='${datestr}')
select
    od.id,
    update_time,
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
    promotion_id
from od inner join oi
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
    from ods_order_detail_inc where dt<='${datestr}' and dt>=date_sub('${datestr}',3) and type in ('insert','bootstrap-insert')
),oi as (
    select
        data.id,
        data.original_amount,
        data.reduce_amount,
        data.actual_amount,
        data.promotion_id,
        data.rating,
        data.update_time,
        date_format(data.update_time,'yyyy-MM-dd') comment_date
    from ods_order_info_inc where dt='${datestr}' and type='update' and array_contains(map_keys(old),'status') and data.status=4
)
insert overwrite table dwd_interaction_comment_inc partition (dt='${datestr}')
select
    od.id,
    update_time,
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
    promotion_id
from od inner join oi
on od.order_info_id = oi.id;with od as (
    select
        data.id,
        data.amount,
        data.sku_num,
        data.customer_id,
        data.order_info_id,
        data.product_group_id,
        data.product_sku_id,
        data.shop_id
    from ods_order_detail_inc where dt<='${datestr}' and dt>=date_sub('${datestr}',3) and type in ('insert','bootstrap-insert')
),oi as (
    select
        data.id,
        data.original_amount,
        data.reduce_amount,
        data.actual_amount,
        data.promotion_id,
        data.rating,
        data.update_time,
        date_format(data.update_time,'yyyy-MM-dd') comment_date
    from ods_order_info_inc where dt='${datestr}' and type='update' and array_contains(map_keys(old),'status') and data.status=4
)
insert overwrite table dwd_interaction_comment_inc partition (dt='${datestr}')
select
    od.id,
    update_time,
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
    promotion_id
from od inner join oi
on od.order_info_id = oi.id;
"
#3、根据表名匹配加载数据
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