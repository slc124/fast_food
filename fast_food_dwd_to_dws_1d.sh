#! /bin/bash
#dwd_to_dws_1d.sh all/表名 [日期]
#1、判断参数是否传入
if [ $# -lt 1 ]
then
	echo "必须传入all/表名..."
	exit
fi
#2、判断日期是否传入
[ "$2" ] && datestr=$2 || datestr=$(date -d'-1 day' +%F)

dws_trade_shop_order_1d_sql="
with od as (
    select
        shop_id,
        sum(split_actual_amount) order_amount,
        count(distinct order_info_id) order_count,
        count(distinct customer_id) order_user_count,
        sum(split_reduce_amount) order_reduce_amount,
        count(distinct if(promotion_id is not null, order_info_id,null)) order_reduce_count
    from dwd_trade_order_detail_inc where dt='${datestr}'
    group by shop_id
),sp as (
    select id,
           name,
           type,
           region_id
    from dim_shop_full where dt='${datestr}'
),rg as (
    select id,
           level,
           name,
           superior_region,
           zip_code
    from dim_region_full where dt='${datestr}'
)
insert overwrite table dws_trade_shop_order_1d partition (dt='${datestr}')
select
    od.shop_id,
    sp.name,
    sp.type,
    rg1.id,
    rg1.name,
    rg2.id,
    rg2.name,
    order_amount,
    order_count,
    order_user_count,
    order_reduce_amount,
    order_reduce_count
from od left join sp
on od.shop_id = sp.id
left join rg rg1
on sp.region_id = rg1.id
left join rg rg2
on rg1.superior_region = rg2.id;
"

dws_trade_shop_pay_suc_1d_sql="
with od as (
    select
        shop_id,
        sum(split_actual_amount) pay_suc_amount,
        sum( split_reduce_amount * (1-company_share)  ) reduce_shop_share_amount,
        sum(split_reduce_amount * company_share) reduce_company_share_amount
    from (
             select shop_id,
                    promotion_id,
                    split_actual_amount,
                    split_reduce_amount,
                    dt
             from dwd_trade_pay_suc_detail_inc
             where dt = '${datestr}'
         ) t1 left join(
             select id,
                    company_share
             from dim_promotion_full where dt='${datestr}'
        ) t2 on t1.promotion_id = t2.id
    group by shop_id
),sp as (
    select id,
           name,
           type,
           region_id
    from dim_shop_full where dt='${datestr}'
),rg as (
    select id,
           name,
           superior_region
    from dim_region_full where dt='${datestr}'
)
insert overwrite table dws_trade_shop_pay_suc_1d partition (dt='${datestr}')
select
    od.shop_id,
    sp.name,
    type,
    city.id,
    city.name,
    pv.id,
    pv.name,
    pay_suc_amount,
    reduce_shop_share_amount,
    reduce_company_share_amount
from od left join sp
on od.shop_id = sp.id
left join rg city
on sp.region_id = city.id
left join rg pv
on city.superior_region = pv.id;
"

dws_trade_shop_refund_pay_suc_1d_sql="
with rp as (
    select
        shop_id,
        sum(split_actual_amount) refund_pay_suc_amount
    from dwd_trade_refund_payment_inc where dt='${datestr}'
    group by shop_id
),sp as (
    select id,
           name,
           type,
           region_id
    from dim_shop_full where dt='${datestr}'
),rg as (
    select id,
           name,
           superior_region
    from dim_region_full where dt='${datestr}'
)
insert overwrite table dws_trade_shop_refund_pay_suc_1d partition (dt='${datestr}')
select
    rp.shop_id,
    sp.name,
    type,
    city.id,
    city.name,
    pv.id,
    pv.name,
    refund_pay_suc_amount
from rp left join sp
on rp.shop_id = sp.id
left join rg city
on sp.region_id = city.id
left join rg pv
on city.superior_region = pv.id;
"

dws_trade_promotion_order_1d_sql="
with od as (
    select
        promotion_id,
        sum(split_reduce_amount) total_reduce_amount,
        count(distinct order_info_id) total_activity_order_count,
        count(distinct customer_id) total_activity_user_count
    from dwd_trade_order_detail_inc where dt='${datestr}' and promotion_id is not null
    group by promotion_id
),pt as (
    select id,
           company_share,
           name,
           reduce_amount,
           threshold_amount
    from dim_promotion_full where dt='${datestr}'
)
insert overwrite table dws_trade_promotion_order_1d partition (dt='${datestr}')
select
    od.promotion_id,
    company_share,
    pt.name,
    pt.reduce_amount,
    pt.threshold_amount,
    total_reduce_amount,
    total_activity_order_count,
    total_activity_user_count
from od left join pt
on od.promotion_id = pt.id;
"

dws_trade_product_sku_order_1d_sql="
with od as (
    select
        product_sku_id,
        sum(split_actual_amount) order_amount,
        count(distinct customer_id) order_user_count,
        count(distinct if(promotion_id is not null,order_info_id,null)) order_reduce_count,
        sum(split_reduce_amount) order_reduce_amount
    from dwd_trade_order_detail_inc where dt='${datestr}' and product_sku_id is not null
    group by product_sku_id
),sku as (
    select id,
           name,
           price,
           product_category_id,
           product_category_description,
           product_category_name,
           product_spu_id,
           product_spu_description,
           product_spu_name
    from dim_product_sku_full where dt='${datestr}'
)
insert overwrite table dws_trade_product_sku_order_1d partition (dt='${datestr}')
select
    od.product_sku_id,
    sku.name,
    sku.price,
    sku.product_spu_id,
    product_spu_description,
    product_spu_name,
    product_category_id,
    product_category_description,
    product_category_name,
    order_amount,
    order_user_count,
    order_reduce_count,
    order_reduce_amount
from od left join sku
on od.product_sku_id = sku.id;
"

dws_trade_product_group_order_1d_sql="
with od as (
    select
        product_group_id,
        sum(split_actual_amount) order_amount,
        count(distinct customer_id) order_user_count,
        sum(split_reduce_amount) order_reduce_amount
    from dwd_trade_order_detail_inc where dt='${datestr}'
    group by product_group_id
),gg as (
    select id,
           name,
           original_price,
           price,
           product_sku_ids
    from dim_product_group_full where dt='${datestr}'
)
insert overwrite table dws_trade_product_group_order_1d partition (dt='${datestr}')
select
    od.product_group_id,
    name,
    original_price,
    price,
    product_sku_ids,
    order_amount,
    order_user_count,
    order_reduce_amount
from od left join gg
on od.product_group_id = gg.id;
"

dws_interaction_product_spu_comment_1d_sql="
with cm as (
    select
        product_sku_id,
        rating,
        order_info_id
    from dwd_interaction_comment_inc where dt='${datestr}' and product_sku_id is not null
),sku as (
    select id,
           product_spu_id,
           product_spu_description,
           product_spu_name
    from dim_product_sku_full where dt='${datestr}'
)
insert overwrite table dws_interaction_product_spu_comment_1d partition (dt='${datestr}')
select
    product_spu_id,product_spu_name,product_spu_description,
    count(distinct order_info_id),
    count(distinct if(rating=5,order_info_id,null))
from cm left join sku
on cm.product_sku_id = sku.id
group by product_spu_id,product_spu_name,product_spu_description;
"

dws_interaction_product_group_comment_1d_sql="
with cm as (
    select
        product_group_id,
        count(order_info_id) comment_count,
        count(if(rating=5,order_info_id,null)) good_comment_count,
        sum(rating) total_comment_rating
    from dwd_interaction_comment_inc where dt='${datestr}' and product_group_id is not null
    group by product_group_id
),gg as (
    select id,
           name,
           original_price,
           price,
           product_sku_ids
    from dim_product_group_full where dt='${datestr}'
)
insert overwrite table dws_interaction_product_group_comment_1d partition (dt='${datestr}')
select
    cm.product_group_id,
    name,
    original_price,
    price,
    product_sku_ids,
    comment_count,
    good_comment_count,
    total_comment_rating
from cm left join gg
on cm.product_group_id = gg.id;
"

dws_interaction_shop_comment_1d_sql="
with cm as (
    select
        shop_id,
        count(distinct order_info_id) comment_count,
        count(distinct  if(rating=5,order_info_id,null)) good_comment_count
    from dwd_interaction_comment_inc where dt='${datestr}'
    group by shop_id
),sp as (
    select id,
           name,
           type
    from dim_shop_full where dt='${datestr}'
)
insert overwrite table dws_interaction_shop_comment_1d partition (dt='${datestr}')
select
    cm.shop_id,
    name,
    type,
    comment_count,
    good_comment_count
from cm left join sp
on cm.shop_id = sp.id;
"
#3、根据表名匹配加载数据
case $1 in
"all")
	/opt/module/hive/bin/hive -e "use fast_food;set hive.exec.dynamic.partition.mode=nonstrict;${dws_interaction_product_group_comment_1d_sql};${dws_interaction_product_spu_comment_1d_sql};${dws_interaction_shop_comment_1d_sql};${dws_trade_product_group_order_1d_sql};${dws_trade_product_sku_order_1d_sql};${dws_trade_promotion_order_1d_sql};${dws_trade_shop_order_1d_sql};${dws_trade_shop_pay_suc_1d_sql};${dws_trade_shop_refund_pay_suc_1d_sql}"
;;
"dws_interaction_product_group_comment_1d")
    /opt/module/hive/bin/hive -e "use fast_food;set hive.exec.dynamic.partition.mode=nonstrict;${dws_interaction_product_group_comment_1d_sql}"
;;
"dws_interaction_product_spu_comment_1d")
    /opt/module/hive/bin/hive -e "use fast_food;set hive.exec.dynamic.partition.mode=nonstrict;${dws_interaction_product_spu_comment_1d_sql}"
;;
"dws_interaction_shop_comment_1d")
    /opt/module/hive/bin/hive -e "use fast_food;set hive.exec.dynamic.partition.mode=nonstrict;${dws_interaction_shop_comment_1d_sql}"
;;
"dws_trade_product_group_order_1d")
    /opt/module/hive/bin/hive -e "use fast_food;set hive.exec.dynamic.partition.mode=nonstrict;${dws_trade_product_group_order_1d_sql}"
;;
"dws_trade_product_sku_order_1d")
    /opt/module/hive/bin/hive -e "use fast_food;set hive.exec.dynamic.partition.mode=nonstrict;${dws_trade_product_sku_order_1d_sql}"
;;
"dws_trade_promotion_order_1d")
    /opt/module/hive/bin/hive -e "use fast_food;set hive.exec.dynamic.partition.mode=nonstrict;${dws_trade_promotion_order_1d_sql}"
;;
"dws_trade_shop_order_1d")
    /opt/module/hive/bin/hive -e "use fast_food;set hive.exec.dynamic.partition.mode=nonstrict;${dws_trade_shop_order_1d_sql}"
;;
"dws_trade_shop_pay_suc_1d")
    /opt/module/hive/bin/hive -e "use fast_food;set hive.exec.dynamic.partition.mode=nonstrict;${dws_trade_shop_pay_suc_1d_sql}"
;;
"dws_trade_shop_refund_pay_suc_1d")
    /opt/module/hive/bin/hive -e "use fast_food;set hive.exec.dynamic.partition.mode=nonstrict;${dws_trade_shop_refund_pay_suc_1d_sql}"
;;
*)
	echo "表名输入错误..."
;;
esac
