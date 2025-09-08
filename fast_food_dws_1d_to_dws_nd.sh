#! /bin/bash
#dws_1d_to_dws_nd.sh all/表名 [日期]
#1、判断参数是否传入
if [ $# -lt 1 ]
then
	echo "必须传入all/表名..."
	exit
fi
#2、判断日期是否传入
[ "$2" ] && datestr=$2 || datestr=$(date -d '-1 day' +%F)

dws_trade_shop_order_nd_sql="
with so as (
    select shop_id,
           shop_name,
           shop_type,
           city_id,
           city_name,
           province_id,
           province_name,
           if(recent_days=7,order_amount_7d,order_amount_30d) order_amount,
           if(recent_days=7,order_count_7d,order_count_30d) order_count,
           if(recent_days=7,order_reduce_amount_7d,order_reduce_amount_30d) order_reduce_amount,
           if(recent_days=7,order_reduce_count_7d,order_reduce_count_30d) order_reduce_count,
           recent_days
    from (
             select shop_id,
                    shop_name,
                    shop_type,
                    city_id,
                    city_name,
                    province_id,
                    province_name,
                    sum(if(dt >= date_sub('${datestr}', 6), order_amount, 0.0))      order_amount_7d,
                    sum(order_amount)                                                order_amount_30d,
                    sum(if(dt >= date_sub('${datestr}', 6), order_count, 0))         order_count_7d,
                    sum(order_count)                                                 order_count_30d,
                    sum(if(dt >= date_sub('${datestr}', 6), order_reduce_amount, 0)) order_reduce_amount_7d,
                    sum(order_reduce_amount)                                         order_reduce_amount_30d,
                    sum(if(dt >= date_sub('${datestr}', 6), order_reduce_count, 0))  order_reduce_count_7d,
                    sum(order_reduce_count)                                          order_reduce_count_30d
             from dws_trade_shop_order_1d
             where dt <= '${datestr}'
               and dt >= date_sub('${datestr}', 29)
             group by shop_id, shop_name, shop_type, city_id, city_name, province_id, province_name
         ) t1 lateral view explode(array(7,30)) tmp as recent_days
),od as (
    select
        shop_id,
        recent_days,
        if(recent_days=7,order_user_count_7d,order_user_count_30d) order_user_count

    from (
             select shop_id,
                    count(distinct if(dt >= date_sub('${datestr}', 6), customer_id, null)) order_user_count_7d,
                    count(distinct customer_id)                                            order_user_count_30d
             from dwd_trade_order_detail_inc
             where dt <= '${datestr}'
               and dt >= date_sub('${datestr}', 29)
             group by shop_id
         ) t1 lateral view explode(array(7,30)) tmp as recent_days
)
insert overwrite table dws_trade_shop_order_nd partition (dt='${datestr}')
select
    so.shop_id,
    shop_name,
    shop_type,
    city_id,
    city_name,
    province_id,
    province_name,
    order_amount,
    order_count,
    order_user_count,
    order_reduce_amount,
    order_reduce_count,
    so.recent_days
from so join od
on so.shop_id = od.shop_id
and so.recent_days = od.recent_days;
"

dws_trade_shop_pay_suc_nd_sql="
insert overwrite table dws_trade_shop_pay_suc_nd partition (dt='${datestr}')
select shop_id,
       shop_name,
       shop_type,
       city_id,
       city_name,
       province_id,
       province_name,
       if(recent_days=7,pay_suc_amount_7d,pay_suc_amount_30d),
       if(recent_days=7,reduce_shop_share_amount_7d,reduce_shop_share_amount_30d),
       if(recent_days=7,reduce_company_share_amount_7d,reduce_company_share_amount_30d),
       recent_days
from (
         select shop_id,
                shop_name,
                shop_type,
                city_id,
                city_name,
                province_id,
                province_name,
                sum(if(dt >= date_sub('${datestr}', 6), pay_suc_amount, 0.0))                  pay_suc_amount_7d,
                sum(pay_suc_amount)                                                            pay_suc_amount_30d,
                sum(
                        if(dt >= date_sub('${datestr}', 6), reduce_shop_share_amount, 0.0))    reduce_shop_share_amount_7d,
                sum(reduce_shop_share_amount)                                                  reduce_shop_share_amount_30d,
                sum(
                        if(dt >= date_sub('${datestr}', 6), reduce_company_share_amount, 0.0)) reduce_company_share_amount_7d,
                sum(reduce_company_share_amount)                                               reduce_company_share_amount_30d
         from dws_trade_shop_pay_suc_1d
         where dt <= '${datestr}'
           and dt >= date_sub('${datestr}', 29)
         group by shop_id, shop_name, shop_type, city_id, city_name, province_id, province_name
     ) t1 lateral view explode(array(7,30)) tmp as recent_days;
"

dws_trade_shop_refund_pay_suc_nd_sql="
insert overwrite table dws_trade_shop_refund_pay_suc_nd partition (dt='${datestr}')
select
    shop_id,
    shop_name,
    shop_type,
    city_id,
    city_name,
    province_id,
    province_name,
    if(recent_days=7,refund_pay_suc_amount_7d,refund_pay_suc_amount_30d),
    recent_days
from (
         select shop_id,
                shop_name,
                shop_type,
                city_id,
                city_name,
                province_id,
                province_name,
                sum(if(dt >= date_sub('${datestr}', 6), refund_pay_suc_amount, 0.0)) refund_pay_suc_amount_7d,
                sum(refund_pay_suc_amount)                                           refund_pay_suc_amount_30d
         from dws_trade_shop_refund_pay_suc_1d
         where dt <= '${datestr}'
           and dt >= date_sub('${datestr}', 29)
         group by shop_id, shop_name, shop_type, city_id, city_name, province_id, province_name
     ) t1 lateral view explode(array(7,30)) tmp as recent_days;
"

dws_trade_promotion_order_nd_sql="
with po as (
     select promotion_id,
            company_share,
            promotion_name,
            promotion_reduce_amount,
            promotion_threshold_amount,
            sum(if(dt >= date_sub('${datestr}', 6), total_reduce_amount, 0.0))            total_reduce_amount_7d,
            sum(total_reduce_amount)                                                      total_reduce_amount_30d,
            sum(
                    if(dt >= date_sub('${datestr}', 6), total_activity_order_count, 0.0)) total_activity_order_count_7d,
            sum(total_activity_order_count)                                               total_activity_order_count_30d
     from dws_trade_promotion_order_1d
     where dt <= '${datestr}'
       and dt >= date_sub('${datestr}', 29)
     group by promotion_id, company_share, promotion_name, promotion_reduce_amount,promotion_threshold_amount
),od as (
    select
        promotion_id,
        count(distinct if(dt>=date_sub('${datestr}',6),customer_id,null))  total_activity_user_count_7d,
        count(distinct customer_id)  total_activity_user_count_30d
    from dwd_trade_order_detail_inc where dt <= '${datestr}' and dt >= date_sub('${datestr}', 29) and promotion_id is not null
    group by promotion_id
)
insert overwrite table dws_trade_promotion_order_nd partition (dt='${datestr}')
select t1.promotion_id,
       company_share,
       promotion_name,
       promotion_reduce_amount,
       promotion_threshold_amount,
       if(recent_days=7,total_reduce_amount_7d,total_reduce_amount_30d),
       if(recent_days=7,total_activity_order_count_7d,total_activity_order_count_30d),
       if(recent_days=7,total_activity_user_count_7d,total_activity_user_count_30d),
       recent_days
from (
         select po.promotion_id,
                company_share,
                promotion_name,
                promotion_reduce_amount,
                promotion_threshold_amount,
                total_reduce_amount_7d,
                total_reduce_amount_30d,
                total_activity_order_count_7d,
                total_activity_order_count_30d,
                total_activity_user_count_7d,
                total_activity_user_count_30d
         from po
                  inner join od
                             on po.promotion_id = od.promotion_id
     ) t1 lateral view explode(array(7,30)) tmp as recent_days;
"

dws_trade_product_sku_order_nd_sql="
with po as (
    select
        product_sku_id,product_sku_name,product_sku_price,product_spu_id,product_spu_description,product_spu_name,product_category_id,product_category_description,product_category_name,
        sum(if(dt>=date_sub('${datestr}',6),order_amount,0.0)) order_amount_7d,
        sum(order_amount) order_amount_30d,
        sum(if(dt>=date_sub('${datestr}',6),order_reduce_count,0.0)) order_reduce_count_7d,
        sum(order_reduce_count) order_reduce_count_30d,
        sum(if(dt>=date_sub('${datestr}',6),order_reduce_amount,0.0)) order_reduce_amount_7d,
        sum(order_reduce_amount) order_reduce_amount_30d
    from dws_trade_product_sku_order_1d where dt<='${datestr}' and dt>=date_sub('${datestr}',29)
    group by product_sku_id,product_sku_name,product_sku_price,product_spu_id,product_spu_description,product_spu_name,product_category_id,product_category_description,product_category_name
),od as (
    select
        product_sku_id,
        count(distinct if(dt>=date_sub('${datestr}',6),customer_id,null)) order_user_count_7d,
        count(distinct customer_id) order_user_count_30d
    from dwd_trade_order_detail_inc where dt<='${datestr}' and dt>=date_sub('${datestr}',29) and product_sku_id is not null
    group by product_sku_id
)
insert overwrite table dws_trade_product_sku_order_nd partition (dt='${datestr}')
select t1.product_sku_id,
       product_sku_name,
       product_sku_price,
       product_spu_id,
       product_spu_description,
       product_spu_name,
       product_category_id,
       product_category_description,
       product_category_name,
       if(recent_days=7,order_amount_7d,order_amount_30d),
       if(recent_days=7,order_user_count_7d,order_user_count_30d),
       if(recent_days=7,order_reduce_count_7d,order_reduce_count_30d),
       if(recent_days=7,order_reduce_amount_7d,order_reduce_amount_30d),
       recent_days
from (
         select po.product_sku_id,
                product_sku_name,
                product_sku_price,
                product_spu_id,
                product_spu_description,
                product_spu_name,
                product_category_id,
                product_category_description,
                product_category_name,
                order_amount_7d,
                order_amount_30d,
                order_reduce_count_7d,
                order_reduce_count_30d,
                order_reduce_amount_7d,
                order_reduce_amount_30d,
                order_user_count_7d,
                order_user_count_30d
         from po
                  inner join od
                             on po.product_sku_id = od.product_sku_id
     ) t1 lateral view explode(array(7,30)) tmp as recent_days;
"

dws_trade_product_group_order_nd_sql="
with go as (
    select
        product_group_id,product_group_name,product_group_original_price,product_group_price,product_group_sku_ids,
        sum(if(dt>=date_sub('${datestr}',6), order_amount,0.0)) order_amount_7d,
        sum( order_amount) order_amount_30d,
        sum(if(dt>=date_sub('${datestr}',6), order_reduce_amount,0.0)) order_reduce_amount_7d,
        sum( order_reduce_amount) order_reduce_amount_30d
    from dws_trade_product_group_order_1d where dt<='${datestr}' and dt>=date_sub('${datestr}',29)
    group by product_group_id,product_group_name,product_group_original_price,product_group_price,product_group_sku_ids
),od as (
    select
        product_group_id,
        count(distinct if(dt>=date_sub('${datestr}',6),customer_id,null)) order_user_count_7d,
        count(distinct customer_id) order_user_count_30d
    from dwd_trade_order_detail_inc where dt<='${datestr}' and dt>=date_sub('${datestr}',29) and product_group_id is not null
    group by product_group_id
)
insert overwrite table dws_trade_product_group_order_nd partition (dt='${datestr}')
select product_group_id,
       product_group_name,
       product_group_original_price,
       product_group_price,
       product_group_sku_ids,
       if(recent_days=7,order_amount_7d,order_amount_30d),
       if(recent_days=7,order_user_count_7d,order_user_count_30d),
       if(recent_days=7,order_reduce_amount_7d,order_reduce_amount_30d),
       recent_days
from (
         select go.product_group_id,
                product_group_name,
                product_group_original_price,
                product_group_price,
                product_group_sku_ids,
                order_amount_7d,
                order_amount_30d,
                order_reduce_amount_7d,
                order_reduce_amount_30d,
                order_user_count_7d,
                order_user_count_30d
         from go
                  inner join od
                             on go.product_group_id = od.product_group_id
     ) t1 lateral view explode(array(7,30)) tmp as recent_days;
"

dws_interaction_product_spu_comment_nd_sql="
insert overwrite table dws_interaction_product_spu_comment_nd partition (dt='${datestr}')
select product_spu_id,
       product_spu_description,
       product_spu_name,
       if(recent_days=7,comment_count_7d,comment_count_30d),
       if(recent_days=7,good_comment_count_7d,good_comment_count_30d),
       recent_days
from (
         select product_spu_id,
                product_spu_description,
                product_spu_name,
                sum(if(dt >= date_sub('${datestr}', 6), comment_count, 0))      comment_count_7d,
                sum(comment_count)                                              comment_count_30d,
                sum(if(dt >= date_sub('${datestr}', 6), good_comment_count, 0)) good_comment_count_7d,
                sum(good_comment_count)                                         good_comment_count_30d
         from dws_interaction_product_spu_comment_1d
         where dt <= '${datestr}'
           and dt >= date_sub('${datestr}', 29)
         group by product_spu_id, product_spu_description, product_spu_name
     ) t1 lateral view explode(array(7,30)) tmp as recent_days;
"

dws_interaction_product_group_comment_nd_sql="
insert overwrite table dws_interaction_product_group_comment_nd partition (dt='${datestr}')
select product_group_id,
       product_group_name,
       product_group_original_price,
       product_group_price,
       product_group_sku_ids,
       if(recent_days=7,comment_count_7d,comment_count_30d),
       if(recent_days=7,good_comment_count_7d,good_comment_count_30d),
       if(recent_days=7,total_comment_rating_7d, total_comment_rating_30d),
       recent_days
from (
         select product_group_id,
                product_group_name,
                product_group_original_price,
                product_group_price,
                product_group_sku_ids,
                sum(if(dt >= date_sub('${datestr}', 6), comment_count, 0))        comment_count_7d,
                sum(comment_count)                                                comment_count_30d,
                sum(if(dt >= date_sub('${datestr}', 6), good_comment_count, 0))   good_comment_count_7d,
                sum(good_comment_count)                                           good_comment_count_30d,
                sum(if(dt >= date_sub('${datestr}', 6), total_comment_rating, 0)) total_comment_rating_7d,
                sum(total_comment_rating)                                         total_comment_rating_30d
         from dws_interaction_product_group_comment_1d
         where dt <= '${datestr}'
           and dt >= date_sub('${datestr}', 29)
         group by product_group_id, product_group_name, product_group_original_price, product_group_price,
                  product_group_sku_ids
     ) t1 lateral view explode(array(7,30)) tmp as recent_days;
"

dws_interaction_shop_comment_nd_sql="
insert overwrite table dws_interaction_shop_comment_nd partition (dt='${datestr}')
select shop_id,
       shop_name,
       shop_type,
       if(recent_days=7,comment_count_7d,comment_count_30d),
       if(recent_days=7,good_comment_count_7d,good_comment_count_30d),
       recent_days
from (
         select shop_id,
                shop_name,
                shop_type,
                sum(if(dt >= date_sub('${datestr}', 6), comment_count, 0))      comment_count_7d,
                sum(comment_count)                                              comment_count_30d,
                sum(if(dt >= date_sub('${datestr}', 6), good_comment_count, 0)) good_comment_count_7d,
                sum(good_comment_count)                                         good_comment_count_30d
         from dws_interaction_shop_comment_1d
         where dt <= '${datestr}'
           and dt >= date_sub('${datestr}', 29)
         group by shop_id, shop_name, shop_type
     ) t1 lateral view explode(array(7,30)) tmp as recent_days;
"
#3、根据表名匹配加载数据
case $1 in
"all")
    /opt/module/hive/bin/hive -e "use fast_food;${dws_interaction_product_group_comment_nd_sql};${dws_interaction_product_spu_comment_nd_sql};${dws_interaction_shop_comment_nd_sql};${dws_trade_product_group_order_nd_sql};${dws_trade_product_sku_order_nd_sql};${dws_trade_promotion_order_nd_sql};${dws_trade_shop_order_nd_sql};${dws_trade_shop_pay_suc_nd_sql};${dws_trade_shop_refund_pay_suc_nd_sql}"
;;
"dws_interaction_product_group_comment_nd")
    /opt/module/hive/bin/hive -e "use fast_food;${dws_interaction_product_group_comment_nd_sql}"
;;
"dws_interaction_product_spu_comment_nd")
    /opt/module/hive/bin/hive -e "use fast_food;${dws_interaction_product_spu_comment_nd_sql}"
;;
"dws_interaction_shop_comment_nd")
    /opt/module/hive/bin/hive -e "use fast_food;${dws_interaction_shop_comment_nd_sql}"
;;
"dws_trade_product_group_order_nd")
    /opt/module/hive/bin/hive -e "use fast_food;${dws_trade_product_group_order_nd_sql}"
;;
"dws_trade_product_sku_order_nd")
    /opt/module/hive/bin/hive -e "use fast_food;${dws_trade_product_sku_order_nd_sql}"
;;
"dws_trade_promotion_order_nd")
    /opt/module/hive/bin/hive -e "use fast_food;${dws_trade_promotion_order_nd_sql}"
;;
"dws_trade_shop_order_nd")
    /opt/module/hive/bin/hive -e "use fast_food;${dws_trade_shop_order_nd_sql}"
;;
"dws_trade_shop_pay_suc_nd")
    /opt/module/hive/bin/hive -e "use fast_food;${dws_trade_shop_pay_suc_nd_sql}"
;;
"dws_trade_shop_refund_pay_suc_nd")
    /opt/module/hive/bin/hive -e "use fast_food;${dws_trade_shop_refund_pay_suc_nd_sql}"
;;
*)
	echo "表名输入错误..."
;;
esac
