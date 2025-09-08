_to_ads.sh all/表名 [日期]
#1、判断参数是否传入
if [ $# -lt 1 ]
then
	echo "必须传入all/表名..."
	exit
fi
#2、判断日期是否传入
[ "$2" ] && datestr=$2 || datestr=$(date -d'-1 day' +%F)

ads_shop_trade_stats_sql="
insert overwrite table ads_shop_trade_stats
select * from ads_shop_trade_stats where dt!='${datestr}'
union all
select
    '${datestr}',
    1,
    coalesce(t1.shop_id,t2.shop_id,t3.shop_id),
    coalesce(t1.shop_name,t2.shop_name,t3.shop_name),
    coalesce(t1.shop_type,t2.shop_type,t3.shop_type),
    nvl(order_amount,0.0),
    nvl(order_count,0),
    nvl(order_user_count,0),
    nvl(pay_suc_amount,0.0),
    nvl(refund_pay_suc_amount,0.0)
from (
--最近1日结果下单结果
         select shop_id,
                shop_name,
                shop_type,
                order_amount,
                order_count,
                order_user_count
         from dws_trade_shop_order_1d
         where dt = '${datestr}'
     ) t1 full join (

--最近1日支付结果
    select shop_id,
           shop_name,
           shop_type,
           pay_suc_amount
    from dws_trade_shop_pay_suc_1d
    where dt = '${datestr}'
) t2 on t1.shop_id = t2.shop_id
full join (

--最近1日退款成功金额
    select shop_id,
           shop_name,
           shop_type,
           refund_pay_suc_amount
    from dws_trade_shop_refund_pay_suc_1d
    where dt = '${datestr}'
) t3 on nvl(t1.shop_id,t2.shop_id) = t3.shop_id
union all
--最近7/30日订单统计
select
    '${datestr}',
    coalesce(t4.recent_days,t5.recent_days,t6.recent_days),
    coalesce(t4.shop_id,t5.shop_id,t6.shop_id),
    coalesce(t4.shop_name,t5.shop_name,t6.shop_name),
    coalesce(t4.shop_type,t5.shop_type,t6.shop_type),
    nvl(order_amount,0.0),
    nvl(order_count,0),
    nvl(order_user_count,0),
    nvl(pay_suc_amount,0.0),
    nvl(refund_pay_suc_amount,0.0)
from (
         select shop_id,
                shop_name,
                shop_type,
                order_amount,
                order_count,
                order_user_count,
                recent_days
         from dws_trade_shop_order_nd
         where dt = '${datestr}'
     ) t4 full join (

--最近7/30日支付统计
    select shop_id,
           shop_name,
           shop_type,
           pay_suc_amount,
           recent_days
    from dws_trade_shop_pay_suc_nd
    where dt = '${datestr}'
) t5 on t4.shop_id = t5.shop_id and t4.recent_days = t5.recent_days
full join (
--最近7/30退款成功统计
    select shop_id,
           shop_name,
           shop_type,
           refund_pay_suc_amount,
           recent_days
    from dws_trade_shop_refund_pay_suc_nd
    where dt = '${datestr}'
) t6 on nvl(t4.shop_id,t5.shop_id) = t6.shop_id and nvl(t4.recent_days,t5.recent_days) = t6.recent_days;
"

ads_shop_type_trade_stats_sql="
insert overwrite table ads_shop_type_trade_stats
select * from ads_shop_type_trade_stats where dt!='${datestr}'
union all
select
    '${datestr}',
    nvl(t7.recent_days,t8.recent_days),
    nvl(t7.shop_type,t8.type),
    nvl(t7.order_amount,0.0),
    nvl(t7.order_count,0),
    nvl(t8.user_count,0),
    nvl(pay_suc_amount,0.0),
    nvl(refund_pay_suc_amount,0.0)
from (
         select 1                                                  recent_days,
                coalesce(t1.shop_type, t2.shop_type, t3.shop_type) shop_type,
                nvl(order_amount, 0.0) order_amount,
                nvl(order_count, 0) order_count,
                nvl(pay_suc_amount, 0.0) pay_suc_amount,
                nvl(refund_pay_suc_amount, 0.0) refund_pay_suc_amount
         from (
                  select shop_type,
                         sum(order_amount) order_amount,
                         sum(order_count)  order_count
                  from dws_trade_shop_order_1d
                  where dt = '${datestr}'
                  group by shop_type
              ) t1
                  full join (
             select shop_type,
                    sum(pay_suc_amount) pay_suc_amount
             from dws_trade_shop_pay_suc_1d
             where dt = '${datestr}'
             group by shop_type
         ) t2 on t1.shop_type = t2.shop_type
                  full join (
             select shop_type,
                    sum(refund_pay_suc_amount) refund_pay_suc_amount
             from dws_trade_shop_refund_pay_suc_1d
             where dt = '${datestr}'
             group by shop_type
         ) t3 on nvl(t1.shop_type, t2.shop_type) = t3.shop_type
         union all
         select coalesce(t4.recent_days, t5.recent_days, t6.recent_days) recent_days,
                coalesce(t4.shop_type, t5.shop_type, t6.shop_type)       shop_type,
                nvl(order_amount, 0.0),
                nvl(order_count, 0),
                nvl(pay_suc_amount, 0.0),
                nvl(refund_pay_suc_amount, 0.0)
         from (
                  select shop_type,
                         recent_days,
                         sum(order_amount) order_amount,
                         sum(order_count)  order_count
                  from dws_trade_shop_order_nd
                  where dt = '${datestr}'
                  group by shop_type, recent_days
              ) t4
                  full join (
             select recent_days,
                    shop_type,
                    sum(pay_suc_amount) pay_suc_amount
             from dws_trade_shop_pay_suc_nd
             where dt = '${datestr}'
             group by shop_type, recent_days
         ) t5 on t4.shop_type = t5.shop_type and t4.recent_days = t5.recent_days
                  full join (
             select shop_type,
                    recent_days,
                    sum(refund_pay_suc_amount) refund_pay_suc_amount
             from dws_trade_shop_refund_pay_suc_nd
             where dt = '${datestr}'
             group by shop_type, recent_days
         ) t6 on nvl(t4.shop_type, t5.shop_type) = t6.shop_type and nvl(t4.recent_days, t5.recent_days) = t6.recent_days
     ) t7 full join (
    select type,
           recent_days,
           if(recent_days = 1, user_count_1d, if(recent_days = 7, user_count_7d, user_count_30d)) user_count
    from (
             select type,
                    count(distinct if(dt = '${datestr}', customer_id, null))               user_count_1d,
                    count(distinct if(dt >= date_sub('${datestr}', 6), customer_id, null)) user_count_7d,
                    count(distinct customer_id)                                            user_count_30d
             from (select shop_id,
                          customer_id,
                          dt
                   from dwd_trade_order_detail_inc
                   where dt <= '${datestr}'
                     and dt >= date_sub('${datestr}', 29)
                  ) t11
                      left join (select id, type from dim_shop_full where dt = '${datestr}') t22 on t11.shop_id = t22.id
             group by t22.type
         ) t7 lateral view explode(array(1, 7, 30)) tmp as recent_days
) t8 on t7.shop_type = t8.type and t7.recent_days = t8.recent_days;
"

ads_province_trade_stats_sql="
insert overwrite table ads_province_trade_stats
select * from ads_province_trade_stats where dt!='${datestr}'
union all
select
    '${datestr}',
    nvl(t11.recent_days,t21.recent_days),
    nvl(t11.province_id,t21.id),
    nvl(t11.province_name,t21.name),
    nvl(order_amount,0.0),
    nvl(order_count,0),
    nvl(user_count,0),
    nvl(pay_suc_amount,0.0),
    nvl(refund_pay_suc_amount,0.0)
from (
         select 1                                                              recent_days,
                coalesce(t1.province_id, t2.province_id, t3.province_id)       province_id,
                coalesce(t1.province_name, t2.province_name, t3.province_name) province_name,
                nvl(order_amount, 0.0)                                         order_amount,
                nvl(order_count, 0)                                            order_count,
                nvl(pay_suc_amount, 0.0)                                       pay_suc_amount,
                nvl(refund_pay_suc_amount, 0.0)                                refund_pay_suc_amount
         from (
                  select province_id,
                         province_name,
                         sum(order_amount) order_amount,
                         sum(order_count)  order_count
                  from dws_trade_shop_order_1d
                  where dt = '${datestr}'
                  group by province_id, province_name
              ) t1
                  full join (
             select province_id,
                    province_name,
                    sum(pay_suc_amount) pay_suc_amount
             from dws_trade_shop_pay_suc_1d
             where dt = '${datestr}'
             group by province_id, province_name
         ) t2 on t1.province_id = t2.province_id
                  full join (
             select province_name,
                    province_id,
                    sum(refund_pay_suc_amount) refund_pay_suc_amount
             from dws_trade_shop_refund_pay_suc_1d
             where dt = '${datestr}'
             group by province_name, province_id
         ) t3 on nvl(t1.province_id, t2.province_id) = t3.province_id
         union all
         select coalesce(t4.recent_days, t5.recent_days, t6.recent_days),
                coalesce(t4.province_id, t5.province_id, t6.province_id),
                coalesce(t4.province_name, t5.province_name, t6.province_name),
                nvl(order_amount, 0.0),
                nvl(order_count, 0),
                nvl(pay_suc_amount, 0.0),
                nvl(refund_pay_suc_amount, 0.0)
         from (
                  select province_id,
                         province_name,
                         recent_days,
                         sum(order_amount) order_amount,
                         sum(order_count)  order_count
                  from dws_trade_shop_order_nd
                  where dt = '${datestr}'
                  group by province_id, province_name, recent_days
              ) t4
                  full join (
             select province_id,
                    province_name,
                    recent_days,
                    sum(pay_suc_amount) pay_suc_amount
             from dws_trade_shop_pay_suc_nd
             where dt = '${datestr}'
             group by province_id, province_name, recent_days
         ) t5 on t4.province_id = t5.province_id and t4.recent_days = t5.recent_days
                  full join (
             select province_id,
                    province_name,
                    recent_days,
                    sum(refund_pay_suc_amount) refund_pay_suc_amount
             from dws_trade_shop_refund_pay_suc_nd
             where dt = '${datestr}'
             group by province_id, province_name, recent_days
         ) t6 on nvl(t4.province_id, t5.province_id) = t6.province_id and
                 nvl(t4.recent_days, t5.recent_days) = t6.recent_days
     ) t11 full join (
    select recent_days,id,name,
           if(recent_days = 1, user_count_1d, if(recent_days = 7, user_count_7d, user_count_30d)) user_count
    from (
             select pv.id,
                    pv.name,
                    count(distinct if(dt = '${datestr}', customer_id, null))               user_count_1d,
                    count(distinct if(dt >= date_sub('${datestr}', 6), customer_id, null)) user_count_7d,
                    count(distinct customer_id)                                            user_count_30d
             from (
                      select customer_id,
                             shop_id,
                             dt
                      from dwd_trade_order_detail_inc
                      where dt <= '${datestr}'
                        and dt >= date_sub('${datestr}', 29)
                  ) od
                      left join(
                 select id,
                        region_id
                 from dim_shop_full
                 where dt = '${datestr}'
             ) sp on od.shop_id = sp.id
                      left join(
                 select id,
                        superior_region
                 from dim_region_full
                 where dt = '${datestr}'
             ) city on sp.region_id = city.id
                      left join(
                 select id,
                        name
                 from dim_region_full
                 where dt = '${datestr}'
             ) pv on city.superior_region = pv.id
             group by pv.id, pv.name
         ) uc lateral view explode(array(1, 7, 30)) tmp as recent_days
) t21 on t11.recent_days = t21.recent_days and t11.province_id=t21.id;
"

ads_city_trade_stats_sql="
insert overwrite table ads_city_trade_stats
select * from ads_city_trade_stats where dt!='${datestr}'
union all
select
    '${datestr}',
    nvl(t11.recent_days,t21.recent_days),
    nvl(t11.city_id,t21.id),
    nvl(t11.city_name,t21.name),
    nvl(order_amount,0.0),
    nvl(order_count,0),
    nvl(user_count,0),
    nvl(pay_suc_amount,0.0),
    nvl(refund_pay_suc_amount,0.0)
from (
         select 1                                                  recent_days,
                coalesce(t1.city_id, t2.city_id, t3.city_id)       city_id,
                coalesce(t1.city_name, t2.city_name, t3.city_name) city_name,
                nvl(order_amount, 0.0)                             order_amount,
                nvl(order_count, 0)                                order_count,
                nvl(pay_suc_amount, 0.0)                           pay_suc_amount,
                nvl(refund_pay_suc_amount, 0.0)                    refund_pay_suc_amount
         from (
                  select city_id,
                         city_name,
                         sum(order_amount) order_amount,
                         sum(order_count)  order_count
                  from dws_trade_shop_order_1d
                  where dt = '${datestr}'
                  group by city_id, city_name
              ) t1
                  full join (
             select city_id,
                    city_name,
                    sum(pay_suc_amount) pay_suc_amount
             from dws_trade_shop_pay_suc_1d
             where dt = '${datestr}'
             group by city_id, city_name
         ) t2 on t1.city_id = t2.city_id
                  full join (
             select city_name,
                    city_id,
                    sum(refund_pay_suc_amount) refund_pay_suc_amount
             from dws_trade_shop_refund_pay_suc_1d
             where dt = '${datestr}'
             group by city_name, city_id
         ) t3 on nvl(t1.city_id, t2.city_id) = t3.city_id
         union all
         select coalesce(t4.recent_days, t5.recent_days, t6.recent_days),
                coalesce(t4.city_id, t5.city_id, t6.city_id),
                coalesce(t4.city_name, t5.city_name, t6.city_name),
                nvl(order_amount, 0.0),
                nvl(order_count, 0),
                nvl(pay_suc_amount, 0.0),
                nvl(refund_pay_suc_amount, 0.0)

         from (
                  select city_id,
                         city_name,
                         recent_days,
                         sum(order_amount) order_amount,
                         sum(order_count)  order_count
                  from dws_trade_shop_order_nd
                  where dt = '${datestr}'
                  group by city_id, city_name, recent_days
              ) t4
                  full join (
             select city_id,
                    city_name,
                    recent_days,
                    sum(pay_suc_amount) pay_suc_amount
             from dws_trade_shop_pay_suc_nd
             where dt = '${datestr}'
             group by city_id, city_name, recent_days
         ) t5 on t4.city_id = t5.city_id and t4.recent_days = t5.recent_days
                  full join (
             select city_id,
                    city_name,
                    recent_days,
                    sum(refund_pay_suc_amount) refund_pay_suc_amount
             from dws_trade_shop_refund_pay_suc_nd
             where dt = '${datestr}'
             group by city_id, city_name, recent_days
         ) t6 on nvl(t4.city_id, t5.city_id) = t6.city_id and nvl(t4.recent_days, t5.recent_days) = t6.recent_days
     ) t11 full join (
    select id,
           name,
           recent_days,
           if(recent_days = 1, user_count_1d, if(recent_days = 7, user_count_7d, user_count_30d)) user_count
    from (
             select city.id,
                    city.name,
                    count(distinct if(dt = '${datestr}', customer_id, null))               user_count_1d,
                    count(distinct if(dt >= date_sub('${datestr}', 6), customer_id, null)) user_count_7d,
                    count(distinct customer_id)                                            user_count_30d
             from (
                      select customer_id,
                             dt,
                             shop_id
                      from dwd_trade_order_detail_inc
                      where dt <= '${datestr}'
                        and dt >= date_sub('${datestr}', 29)
                  ) od
                      left join(
                 select id,
                        region_id
                 from dim_shop_full
                 where dt = '${datestr}'
             ) rg on od.shop_id = rg.id
                      left join(
                 select id,
                        name
                 from dim_region_full
                 where dt = '${datestr}'
             ) city on rg.region_id = city.id
             group by city.id, city.name
         ) uc lateral view explode(array(1, 7, 30)) tmp as recent_days
) t21 on t11.recent_days = t21.recent_days and t11.city_id = t21.id;
"

ads_hour_stats_sql="
insert overwrite table ads_hour_stats
select * from ads_hour_stats where dt!='${datestr}'
union all
select
    '${datestr}',
    date_format(order_time,'yyyy-MM-dd HH'),
    sum(split_actual_amount) ,
    count(distinct order_info_id),
    count(distinct customer_id)
from dwd_trade_order_detail_inc where dt='${datestr}'
group by date_format(order_time,'yyyy-MM-dd HH');
"

ads_order_reduce_stats_sql="
insert overwrite table ads_order_reduce_stats
select * from ads_order_reduce_stats where dt!='${datestr}'
union all
select
    '${datestr}',
    1 recent_days,
    sum(order_reduce_amount)
from dws_trade_shop_order_1d where dt='${datestr}'
union all
select
        '${datestr}',
    recent_days,sum(order_reduce_amount)
from dws_trade_shop_order_nd where dt='${datestr}'
group by recent_days;
"

ads_shop_order_reduce_stats_sql="
insert overwrite table ads_shop_order_reduce_stats
select * from ads_shop_order_reduce_stats where dt!='${datestr}'
union all
select
      '${datestr}',
       1 recent_days,
       shop_id,
       shop_name,
       shop_type,
       order_reduce_amount
from dws_trade_shop_order_1d where dt='${datestr}'
union all
select
      '${datestr}',
    recent_days,
   shop_id,
   shop_name,
   shop_type,
   order_reduce_amount
from dws_trade_shop_order_nd where dt='${datestr}';
"

ads_reduce_share_stats_sql="
insert overwrite table ads_reduce_share_stats
select * from ads_reduce_share_stats where dt!='${datestr}'
union all
select
    '${datestr}',1,
    sum(if(shop_type=1,reduce_shop_share_amount,0.0)),
    sum(if(shop_type=2,reduce_shop_share_amount,0.0)),
    sum(reduce_company_share_amount)
from dws_trade_shop_pay_suc_1d where dt='${datestr}'
union all
select
    '${datestr}',recent_days,
    sum(if(shop_type=1,reduce_shop_share_amount,0.0)),
    sum(if(shop_type=2,reduce_shop_share_amount,0.0)),
    sum(reduce_company_share_amount)
from dws_trade_shop_pay_suc_nd where dt='${datestr}'
group by recent_days;
"

ads_promotion_trade_stats_sql="
insert overwrite table ads_promotion_trade_stats
select * from ads_promotion_trade_stats where dt!='${datestr}'
union all
select
       '${datestr}',
       1 ,
       promotion_id,
       company_share,
       promotion_name,
       promotion_reduce_amount,
       promotion_threshold_amount,
       total_reduce_amount,
       total_activity_order_count,
       total_activity_user_count
from dws_trade_promotion_order_1d where dt='${datestr}'
union all
select
       '${datestr}',
       recent_days,
       promotion_id,
       company_share,
       promotion_name,
       promotion_reduce_amount,
       promotion_threshold_amount,
       total_reduce_amount,
       total_activity_order_count,
       total_activity_user_count
from dws_trade_promotion_order_nd where dt='${datestr}';
"

ads_product_sku_trade_stats_sql="
insert overwrite table ads_product_sku_trade_stats
select * from ads_product_sku_trade_stats where dt!='${datestr}'
union all
select
       '${datestr}',1,
       product_sku_id,
       product_sku_name,
       cast(product_sku_price as decimal(16,2)),
       order_amount,
       order_user_count,
       order_reduce_amount
from dws_trade_product_sku_order_1d where dt='${datestr}'
union all
select
       '${datestr}',recent_days,
       product_sku_id,
       product_sku_name,
       cast(product_sku_price as decimal(16,2)),
       order_amount,
       order_user_count,
       order_reduce_amount
from dws_trade_product_sku_order_nd where dt='${datestr}';
"

ads_product_spu_trade_stats_sql="
insert overwrite table ads_product_spu_trade_stats
select * from ads_product_spu_trade_stats where dt!='${datestr}'
union all
select
    '${datestr}',
    t2.recent_days,
    t2.product_spu_id,
    t2.product_spu_description,
    t2.product_spu_name,
    order_amount,
    user_count,
    order_reduce_amount
from (
         select 1                        recent_days,
                product_spu_id,
                product_spu_name,
                product_spu_description,
                sum(order_amount)        order_amount,
                sum(order_reduce_amount) order_reduce_amount
         from dws_trade_product_sku_order_1d
         where dt = '${datestr}'
         group by product_spu_id, product_spu_name, product_spu_description
         union all
         select recent_days,
                product_spu_id,
                product_spu_name,
                product_spu_description,
                sum(order_amount)        order_amount,
                sum(order_reduce_amount) order_reduce_amount
         from dws_trade_product_sku_order_nd
         where dt = '${datestr}'
         group by product_spu_id, product_spu_name, product_spu_description, recent_days
     ) t2 left join (
    select product_spu_id,
           product_spu_name,
           product_spu_description,
           recent_days,
           if(recent_days = 1, user_count_1d, if(recent_days = 7, user_count_7d, user_count_30d)) user_count
    from (
             select product_spu_id,
                    product_spu_name,
                    product_spu_description,
                    count(distinct if(dt = '${datestr}', customer_id, null))               user_count_1d,
                    count(distinct if(dt >= date_sub('${datestr}', 6), customer_id, null)) user_count_7d,
                    count(distinct customer_id)                                            user_count_30d
             from (
                      select product_sku_id,
                             split_actual_amount,
                             split_reduce_amount,
                             customer_id,
                             dt
                      from dwd_trade_order_detail_inc
                      where dt <= '${datestr}'
                        and dt >= date_sub('${datestr}', 29)
                        and product_sku_id is not null
                  ) od
                      left join(
                 select id,
                        product_spu_id,
                        product_spu_name,
                        product_spu_description
                 from dim_product_sku_full
                 where dt = '${datestr}'
             ) sku on od.product_sku_id = sku.id
             group by product_spu_id, product_spu_name, product_spu_description
         ) t1 lateral view explode(array(1, 7, 30)) tmp as recent_days
) t3 on t2.product_spu_id = t3.product_spu_id and t2.recent_days = t3.recent_days;
"

ads_product_category_trade_stats_sql="
insert overwrite table ads_product_category_trade_stats
select * from ads_product_category_trade_stats where dt!='${datestr}'
union all
select
    '${datestr}',
    t2.recent_days,
    t2.product_category_id,
    t2.product_category_description,
    t2.product_category_name,
    order_amount,
    user_count,
    order_reduce_amount
from (
         select 1                        recent_days,
                product_category_id,
                product_category_name,
                product_category_description,
                sum(order_amount)        order_amount,
                sum(order_reduce_amount) order_reduce_amount
         from dws_trade_product_sku_order_1d
         where dt = '${datestr}'
         group by product_category_id, product_category_name, product_category_description
         union all
         select recent_days,
                product_category_id,
                product_category_name,
                product_category_description,
                sum(order_amount)        order_amount,
                sum(order_reduce_amount) order_reduce_amount
         from dws_trade_product_sku_order_nd
         where dt = '${datestr}'
         group by product_category_id, product_category_name, product_category_description, recent_days
     ) t2 left join(
    select product_category_id,
           product_category_name,
           product_category_description,
           recent_days,
           if(recent_days = 1, user_count_1d, if(recent_days = 7, user_count_7d, user_count_30d)) user_count
    from (
             select product_category_id,
                    product_category_name,
                    product_category_description,
                    count(distinct if(dt = '${datestr}', customer_id, null))               user_count_1d,
                    count(distinct if(dt >= date_sub('${datestr}', 6), customer_id, null)) user_count_7d,
                    count(distinct customer_id)                                            user_count_30d
             from (
                      select product_sku_id,
                             customer_id,
                             dt
                      from dwd_trade_order_detail_inc
                      where dt <= '${datestr}'
                        and dt >= date_sub('${datestr}', 29)
                        and product_sku_id is not null
                  ) od
                      left join(
                 select id,
                        product_category_id,
                        product_category_name,
                        product_category_description
                 from dim_product_sku_full
                 where dt = '${datestr}'
             ) sku on od.product_sku_id = sku.id
             group by product_category_id, product_category_name, product_category_description
         ) t1 lateral view explode(array(1, 7, 30)) tmp as recent_days
) t3 on t2.recent_days = t3.recent_days and t2.product_category_id = t3.product_category_id;
"

ads_product_sku_hour_stats_sql="
insert overwrite table ads_product_sku_hour_stats
select * from ads_product_sku_hour_stats where dt!='${datestr}'
union all
select
    '${datestr}',
    hour,
    od.product_sku_id,
    name,
    price,
    order_amount,
    order_count,
    order_user_count
from (
         select product_sku_id,
                date_format(order_time, 'yyyy-MM-dd HH') hour,
                sum(split_actual_amount)      order_amount,
                count(distinct order_info_id) order_count,
                count(distinct customer_id)   order_user_count
         from dwd_trade_order_detail_inc
         where dt = '${datestr}'
           and product_sku_id is not null
         group by product_sku_id, date_format(order_time, 'yyyy-MM-dd HH')
     ) od left join( select id,name,price from dim_product_sku_full where dt='${datestr}') sku
on od.product_sku_id = sku.id;
"

ads_product_group_trade_stats_sql="
insert overwrite table ads_product_group_trade_stats
select * from ads_product_group_trade_stats where dt!='${datestr}'
union all
select
       '${datestr}',1,
       product_group_id,
       product_group_name,
       product_group_original_price,
       product_group_price,
       product_group_sku_ids,
       order_amount,
       order_user_count,
       order_reduce_amount
from dws_trade_product_group_order_1d where dt='${datestr}'
union all
select
       '${datestr}',recent_days,
       product_group_id,
       product_group_name,
       product_group_original_price,
       product_group_price,
       product_group_sku_ids,
       order_amount,
       order_user_count,
       order_reduce_amount
from dws_trade_product_group_order_nd where dt='${datestr}';
"

ads_product_group_hour_stats_sql="
insert overwrite table ads_product_group_hour_stats
select * from ads_product_group_hour_stats where dt!='${datestr}'
union all
select
    '${datestr}',
    hour,
    t1.product_group_id,
    name,
    original_price,
    price,
    product_sku_ids,
    order_amount,
    order_count,
    order_user_count
from (
         select product_group_id,
                date_format(order_time, 'yyyy-MM-dd HH') hour,
                sum(split_actual_amount)      order_amount,
                count(distinct order_info_id) order_count,
                count(distinct customer_id)   order_user_count
         from dwd_trade_order_detail_inc
         where dt = '${datestr}'
           and product_group_id is not null
         group by product_group_id, date_format(order_time, 'yyyy-MM-dd HH')
     ) t1 left join (select  id,name,original_price,price,product_sku_ids from dim_product_group_full where dt='${datestr}') gg
on t1.product_group_id = gg.id;
"

ads_product_sku_reduce_amount_top10_sql="
insert overwrite table ads_product_sku_reduce_amount_top10
select * from ads_product_sku_reduce_amount_top10 where dt!='${datestr}'
union all
select
       '${datestr}',
       product_sku_id,
       product_sku_name,
       cast(product_sku_price as decimal(16,2)),
       order_reduce_amount,
       rk
from (
         select product_sku_id,
                product_sku_name,
                product_sku_price,
                order_reduce_amount,
                dense_rank() over ( order by order_reduce_amount desc) rk
         from dws_trade_product_sku_order_1d
         where dt = '${datestr}'
     ) t1 where rk<=10;
"

ads_product_sku_reduce_order_count_top10_sql="
insert overwrite table ads_product_sku_reduce_order_count_top10
select * from ads_product_sku_reduce_order_count_top10 where dt!='${datestr}'
union all
select
    '${datestr}',
    product_sku_id,
    product_sku_name,
    cast(product_sku_price as decimal(16,2)),
    order_reduce_count,
    rk
from (
         select product_sku_id,
                product_sku_name,
                product_sku_price,
                order_reduce_count,
                dense_rank() over (order by order_reduce_count desc) rk
         from dws_trade_product_sku_order_1d
         where dt = '${datestr}'
     ) t1 where rk<=10;
"

ads_shop_reduce_amount_top10_sql="
insert overwrite table ads_shop_reduce_amount_top10
select * from ads_shop_reduce_amount_top10 where dt!='${datestr}'
union all
select
       '${datestr}',
       shop_id,
       shop_name,
       shop_type,
       order_reduce_amount,
       rk
from (
         select shop_id,
                shop_name,
                shop_type,
                order_reduce_amount,
                dense_rank() over (order by order_reduce_amount desc) rk
         from dws_trade_shop_order_1d
         where dt = '${datestr}'
     ) t1 where rk<=10;
"

ads_shop_reduce_order_count_top10_sql="
insert overwrite table ads_shop_reduce_order_count_top10
select * from ads_shop_reduce_order_count_top10 where dt!='${datestr}'
union all
select
    '${datestr}',
    shop_id,
    shop_name,
    shop_type,
    order_reduce_count,
    rk
from (
         select shop_id,
                shop_name,
                shop_type,
                order_reduce_count,
                dense_rank() over (order by order_reduce_count desc) rk
         from dws_trade_shop_order_1d
         where dt = '${datestr}'
     ) t1 where rk<=10;
"

ads_shop_order_amount_top10_sql="
insert overwrite table ads_shop_order_amount_top10
select * from ads_shop_order_amount_top10 where dt!='${datestr}'
union all
select
       '${datestr}',
       shop_id,
       shop_name,
       shop_type,
       order_amount,
       rk
from (
         select shop_id,
                shop_name,
                shop_type,
                order_amount,
                dense_rank() over ( order by order_amount desc) rk
         from dws_trade_shop_order_1d
         where dt = '${datestr}'
     ) t1 where rk<=10;
"

ads_direct_shop_order_amount_top10_sql="
insert overwrite table ads_direct_shop_order_amount_top10
select * from ads_direct_shop_order_amount_top10 where dt!='2023-06-10'
union all
select
       '${datestr}',
       shop_id,
       shop_name,
       shop_type,
       order_amount,
       rk
from (
         select shop_id,
                shop_name,
                shop_type,
                order_amount,
                dense_rank() over ( order by order_amount desc) rk
         from dws_trade_shop_order_1d
         where dt = '${datestr}' and shop_type=1
     ) t1 where rk<=10;
"

ads_join_shop_order_amount_top10_sql="
insert overwrite table ads_join_shop_order_amount_top10
select * from ads_join_shop_order_amount_top10 where dt!='2023-06-10'
union all
select
       '${datestr}',
       shop_id,
       shop_name,
       shop_type,
       order_amount,
       rk
from (
         select shop_id,
                shop_name,
                shop_type,
                order_amount,
                dense_rank() over ( order by order_amount desc) rk
         from dws_trade_shop_order_1d
         where dt = '${datestr}' and shop_type=2
     ) t1 where rk<=10;
"

ads_product_spu_comment_stats_sql="
insert overwrite table ads_product_spu_comment_stats
select * from ads_product_spu_comment_stats where dt!='${datestr}'
union all
select
    '${datestr}',
    t11.recent_days,
    t11.product_spu_id,
    product_spu_description,
    product_spu_name,
    comment_count,
    good_comment_count,
    total_rating / comment_count,
    good_comment_count / comment_count
from (
         select 1 recent_days,
                product_spu_id,
                product_spu_description,
                product_spu_name,
                comment_count,
                good_comment_count
         from dws_interaction_product_spu_comment_1d
         where dt = '${datestr}'
         union all
         select recent_days,
                product_spu_id,
                product_spu_description,
                product_spu_name,
                comment_count,
                good_comment_count
         from dws_interaction_product_spu_comment_nd
         where dt = '${datestr}'
     ) t11 left join(
         select
            recent_days, product_spu_id,
            if(recent_days=1,rating_1d,if(recent_days=7,rating_7d,rating_30d)) total_rating
         from (
                  select product_spu_id,
                         sum(if(dt = '${datestr}', rating, 0))               rating_1d,
                         sum(if(dt >= date_sub('${datestr}', 6), rating, 0)) rating_7d,
                         sum(rating)                                         rating_30d
                  from (
                           select product_spu_id,
                                  order_info_id,
                                  dt,
                                  max(rating) rating
                           from (
                                    select product_sku_id,
                                           rating,
                                           order_info_id,
                                           dt
                                    from dwd_interaction_comment_inc
                                    where dt <= '${datestr}'
                                      and dt >= date_sub('${datestr}', 29)
                                ) t1
                                    left join(
                               select id,
                                      product_spu_id
                               from dim_product_sku_full
                               where dt = '${datestr}'
                           ) t2 on t1.product_sku_id = t2.id
                           group by product_spu_id, order_info_id, dt
                       ) t3
                  group by product_spu_id
              ) t4 lateral view explode(array(1,7,30)) tmp as recent_days
) t22 on t11.product_spu_id = t22.product_spu_id and t11.recent_days = t22.recent_days;
"

ads_product_group_comment_stats_sql="
insert overwrite table ads_product_group_comment_stats
select * from ads_product_group_comment_stats where dt!='${datestr}'
union all
select
       '${datestr}',1,
       product_group_id,
       product_group_name,
       product_group_original_price,
       product_group_price,
       product_group_sku_ids,
       comment_count,
       good_comment_count,
       total_comment_rating / comment_count,
        good_comment_count / comment_count
from dws_interaction_product_group_comment_1d where dt='${datestr}'
union all
select
       '${datestr}',recent_days,
       product_group_id,
       product_group_name,
       product_group_original_price,
       product_group_price,
       product_group_sku_ids,
       comment_count,
       good_comment_count,
       total_comment_rating / comment_count,
        good_comment_count / comment_count
from dws_interaction_product_group_comment_nd where dt='${datestr}';
"

ads_shop_comment_stats_sql="
insert overwrite table ads_shop_comment_stats
select * from ads_shop_comment_stats where dt!='2023-06-10'
union all
select
    '${datestr}',
    t11.recent_days,
    t11.shop_id,
    shop_name,
    shop_type,
    comment_count,
    good_comment_count,
    total_rating / comment_count,
    good_comment_count / comment_count
from (
         select 1 recent_days,
                shop_id,
                shop_name,
                shop_type,
                comment_count,
                good_comment_count
         from dws_interaction_shop_comment_1d
         where dt = '${datestr}'
         union all
         select recent_days,
                shop_id,
                shop_name,
                shop_type,
                comment_count,
                good_comment_count
         from dws_interaction_shop_comment_nd
         where dt = '${datestr}'
     ) t11 left join(
    select recent_days,
           shop_id,
           if(recent_days = 1, rating_1d, if(recent_days = 7, t2.rating_7d, rating_30d)) total_rating
    from (
             select shop_id,
                    sum(if(dt = '${datestr}', rating, 0))               rating_1d,
                    sum(if(dt >= date_sub('${datestr}', 6), rating, 0)) rating_7d,
                    sum(rating)                                         rating_30d
             from (
                      select shop_id,
                             order_info_id,
                             dt,
                             max(rating) rating
                      from dwd_interaction_comment_inc
                      where dt <= '${datestr}'
                        and dt >= date_sub('${datestr}', 29)
                      group by shop_id, order_info_id, dt
                  ) t1
             group by shop_id
         ) t2 lateral view explode(array(1, 7, 30)) tmp as recent_days
) t22 on t11.shop_id = t22.shop_id and t11.recent_days = t22.recent_days;
"
#3、根据表名加载数据
case $1 in 
"all")
	/opt/module/hive/bin/hive -e "use fast_food;${ads_city_trade_stats_sql};${ads_direct_shop_order_amount_top10_sql};${ads_hour_stats_sql};${ads_join_shop_order_amount_top10_sql};${ads_order_reduce_stats_sql};${ads_product_category_trade_stats_sql};${ads_product_group_comment_stats_sql};${ads_product_group_hour_stats_sql};${ads_product_group_trade_stats_sql};${ads_product_sku_hour_stats_sql};${ads_product_sku_reduce_amount_top10_sql};${ads_product_sku_reduce_order_count_top10_sql};${ads_product_sku_trade_stats_sql};${ads_product_spu_comment_stats_sql};${ads_product_spu_trade_stats_sql};${ads_promotion_trade_stats_sql};${ads_province_trade_stats_sql};${ads_reduce_share_stats_sql};${ads_shop_comment_stats_sql};${ads_shop_order_amount_top10_sql};${ads_shop_order_reduce_stats_sql};${ads_shop_reduce_amount_top10_sql};${ads_shop_reduce_order_count_top10_sql};${ads_shop_trade_stats_sql};${ads_shop_type_trade_stats_sql}"
;;
"ads_city_trade_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_city_trade_stats_sql}"
;;
"ads_direct_shop_order_amount_top10")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_direct_shop_order_amount_top10_sql}"
;;
"ads_hour_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_hour_stats_sql}"
;;
"ads_join_shop_order_amount_top10")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_join_shop_order_amount_top10_sql}"
;;
"ads_order_reduce_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_order_reduce_stats_sql}"
;;
"ads_product_category_trade_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_product_category_trade_stats_sql}"
;;
"ads_product_group_comment_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_product_group_comment_stats_sql}"
;;
"ads_product_group_hour_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_product_group_hour_stats_sql}"
;;
"ads_product_group_trade_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_product_group_trade_stats_sql}"
;;
"ads_product_sku_hour_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_product_sku_hour_stats_sql}"
;;
"ads_product_sku_reduce_amount_top10")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_product_sku_reduce_amount_top10_sql}"
;;
"ads_product_sku_reduce_order_count_top10")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_product_sku_reduce_order_count_top10_sql}"
;;
"ads_product_sku_trade_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_product_sku_trade_stats_sql}"
;;
"ads_product_spu_comment_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_product_spu_comment_stats_sql}"
;;
"ads_product_spu_trade_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_product_spu_trade_stats_sql}"
;;
"ads_promotion_trade_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_promotion_trade_stats_sql}"
;;
"ads_province_trade_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_province_trade_stats_sql}"
;;
"ads_reduce_share_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_reduce_share_stats_sql}"
;;
"ads_shop_comment_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_shop_comment_stats_sql}"
;;
"ads_shop_order_amount_top10")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_shop_order_amount_top10_sql}"
;;
"ads_shop_order_reduce_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_shop_order_reduce_stats_sql}"
;;
"ads_shop_reduce_amount_top10")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_shop_reduce_amount_top10_sql}"
;;
"ads_shop_reduce_order_count_top10")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_shop_reduce_order_count_top10_sql}"
;;
"ads_shop_trade_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_shop_trade_stats_sql}"
;;
"ads_shop_type_trade_stats")
    /opt/module/hive/bin/hive -e "use fast_food;${ads_shop_type_trade_stats_sql}"
;;
*)
	echo "表名输入错误..."
;;
esac
