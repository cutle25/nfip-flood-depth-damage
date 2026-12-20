--Task 0a:Create a table with the bins for water depth
drop table if exists bin_defs;
create table bin_defs (bin_id integer primary key, bin_label text);
insert into bin_defs values
 	(0,  '(0-1)'), (1,  '[1-2)'), (2,  '[2-3)'), (3,  '[3-4)'), (4,  '[4-5)'), (5,  '[5-6)'),
    (6,  '[6-7)'), (7,  '[7-8)'), (8,  '[8-9)'), (9,  '[9-10)'), (10, '[10-11)'),
    (11, '[11-12)'), (12, '[12-13)'),  (13, '[13-14)'), (14, '[14-15)'), (15, '[15-16)'),
    (16, '[16-17)'), (17, '[17-18)'), (18, '[18-19)'),  (19, '[19-20)'), (-1, 'neg'), (20, '20+');

--Task 0b: create a view with the calculation ready values labeled based on water depth 
DROP VIEW IF EXISTS binned_values;
CREATE VIEW binned_values as 
    SELECT
        *,
        CASE
            WHEN waterdepth_int < 0 THEN -1
            WHEN waterdepth_int >= 240 THEN 20
            ELSE waterdepth_int / 12
        END AS bin_id
    FROM calculation_values;


--Task 0c: create view for stratification values
DROP VIEW IF EXISTS stratified_values;
CREATE VIEW stratified_values as 
    SELECT
        *,
        case when causeOfDamage = '1' then 'tidal'
     		 when causeOfDamage = '2' then 'riverine'
    		 when causeOfDamage = '4' then 'rainfall'
    	 	 else 'other' end as flood_type,
		case when cast(yearOfLoss as integer) >= 2021 then '2021+'
    		 else 'pre-2021' end as era,
    	case when state = 'NC' then 'North Carolina'
     		 when state = 'TX' then 'Texas'
    		 when state = 'LA' then 'Louisiana'
    		 when state = 'NJ' then 'New Jersey'
    	 	 else 'other' end as state_stratum
    FROM binned_values;

select state_stratum, count(*) from stratified_values group by state_stratum;

--Task 1a: calculate bin count and per bin (damage ratio percentiles, mean, and confidence intervals)
drop view if exists bin_stats;
create view bin_stats as 
with r AS (
    SELECT
        bin_id,
        waterDepth_int as depth,
        buildingDamageAmount_num * 1.0 / buildingPropertyValue_num as damage_ratio,
        ROW_NUMBER() OVER (PARTITION BY bin_id order by (buildingDamageAmount_num * 1.0 / buildingPropertyValue_num)) AS rn,
	    COUNT(*) OVER (PARTITION BY bin_id) AS n
    FROM binned_values
),
p AS (
    SELECT
        bin_id as id,
        MAX(n) AS n,
        round(AVG(damage_ratio), 4) AS mean,
        MAX(CASE WHEN rn = MAX(1, (10 * n + 99) / 100) THEN damage_ratio END) AS p10,
        MAX(CASE WHEN rn = MAX(1, (25 * n + 99) / 100) THEN damage_ratio END) AS p25,
        MAX(CASE WHEN rn = MAX(1, (50 * n + 99) / 100) THEN damage_ratio END) AS median,
        MAX(CASE WHEN rn = MAX(1, (75 * n + 99) / 100) THEN damage_ratio END) AS p75,
        MAX(CASE WHEN rn = MAX(1, (90 * n + 99) / 100) THEN damage_ratio END) AS p90,
        MIN(CASE WHEN (2 * rn - n) * (2 * rn - n) <= 4 * n THEN damage_ratio END) AS ci_low,
        MAX(CASE WHEN (2 * rn - n) * (2 * rn - n) <= 4 * n THEN damage_ratio END) AS ci_high
    FROM r
    GROUP BY bin_id
)
SELECT
	b.bin_id,
    b.bin_label AS bin,
    p.n,
    p.p10,
    p.p25,
    p.median,
    p.p75,
    p.p90,
    p.mean,
    p.ci_low,
    p.ci_high
FROM bin_defs AS b
LEFT JOIN p ON p.id = b.bin_id
ORDER BY b.bin_id asc;
select * from bin_stats;



--Task 1b: investigate damage ratios by inch due to bin '0-1' grouping
DROP VIEW IF EXISTS inch_bins;
CREATE VIEW inch_bins AS
WITH v AS (
    SELECT
        waterdepth_int as depth,
        buildingDamageAmount_num * 1.0 / buildingPropertyValue_num as damage_ratio,
        ROW_NUMBER() OVER (PARTITION BY  waterdepth_int order by (buildingDamageAmount_num * 1.0 / buildingPropertyValue_num)) AS rn,
	    COUNT(*) OVER (PARTITION BY  waterdepth_int) AS n
    FROM calculation_values
    where waterdepth_int > 0 and waterdepth_int < 24
)
	SELECT
        depth,
        MAX(n) AS n,
        MAX(CASE WHEN rn = MAX(1, (10 * n + 99) / 100) THEN damage_ratio END) AS p10,
        MAX(CASE WHEN rn = MAX(1, (25 * n + 99) / 100) THEN damage_ratio END) AS p25,
        MAX(CASE WHEN rn = MAX(1, (50 * n + 99) / 100) THEN damage_ratio END) AS median,
        MAX(CASE WHEN rn = MAX(1, (75 * n + 99) / 100) THEN damage_ratio END) AS p75,
        MAX(CASE WHEN rn = MAX(1, (90 * n + 99) / 100) THEN damage_ratio END) AS p90,
        round(AVG(damage_ratio), 4) AS mean
    FROM v
    GROUP BY depth
    order by depth asc;
select * from inch_bins;



-- task 2a: binned summary by elevatedBuildingIndicator
DROP VIEW IF EXISTS depth_bins_by_elev;
CREATE VIEW depth_bins_by_elev AS
WITH r AS (
    SELECT
    	bin_id,
    	elevatedBuildingIndicator as elevated,        
        waterDepth_int as depth,
        buildingDamageAmount_num * 1.0 / buildingPropertyValue_num as damage_ratio,
        ROW_NUMBER() OVER (PARTITION BY elevatedBuildingIndicator, bin_id ORDER BY (buildingDamageAmount_num * 1.0 / buildingPropertyValue_num)) AS rn,
        COUNT(*) OVER (PARTITION BY elevatedBuildingIndicator, bin_id) AS n
    FROM binned_values
),
p AS (
    SELECT
        bin_id,
        elevated,
        MAX(n) AS n,
        round(AVG(damage_ratio), 4) AS mean,
        MAX(CASE WHEN rn = MAX(1, (10 * n + 99) / 100) THEN damage_ratio END) AS p10,
        MAX(CASE WHEN rn = MAX(1, (25 * n + 99) / 100) THEN damage_ratio END) AS p25,
        MAX(CASE WHEN rn = MAX(1, (50 * n + 99) / 100) THEN damage_ratio END) AS median,
        MAX(CASE WHEN rn = MAX(1, (75 * n + 99) / 100) THEN damage_ratio END) AS p75,
        MAX(CASE WHEN rn = MAX(1, (90 * n + 99) / 100) THEN damage_ratio END) AS p90,
        MIN(CASE WHEN (2 * rn - n) * (2 * rn - n) <= 4 * n THEN damage_ratio END) AS ci_low,
        MAX(CASE WHEN (2 * rn - n) * (2 * rn - n) <= 4 * n THEN damage_ratio END) AS ci_high
    FROM r
    GROUP BY  elevated, bin_id
),
groups as (
	select 
		distinct elevatedBuildingIndicator as elevated 
	from calculation_values
)
select 
	b.bin_id,
	g.elevated, 
	b.bin_label, 
	p.n, 
	p.p10,
	p.p25,
	p.median, 
	p.p75,
	p.p90,
	p.ci_low, 
	p.ci_high
-- for (0,1) cross join with the bin table to get 44 rows with 3 columns (elevated, bin_id, bin_label)
from groups as g
cross join bin_defs as b
--using bin_id and elevated as the keys, left join to add stats from p
left join p on p.elevated = g.elevated and p.bin_id = b.bin_id
order by g.elevated, b.bin_id;

select * from depth_bins_by_elev;


--task 2b compare stats for each elevation value
SELECT bin_label AS bin,
       MAX(CASE WHEN elevated = '1' THEN n END)       AS n_1,
       MAX(CASE WHEN elevated = '1' THEN median END)  AS median_1,
       MAX(CASE WHEN elevated = '1' THEN ci_low END)  AS ci_low_1,
       MAX(CASE WHEN elevated = '1' THEN ci_high END) AS ci_high_1,
       MAX(CASE WHEN elevated = '0' THEN n END)       AS n_0,
       MAX(CASE WHEN elevated = '0' THEN median END)  AS median_0,
       MAX(CASE WHEN elevated = '0' THEN ci_low END)  AS ci_low_0,
       MAX(CASE WHEN elevated = '0' THEN ci_high END) AS ci_high_0
FROM depth_bins_by_elev
GROUP BY bin_id, bin_label
ORDER BY bin_id;

--Task 3a  elevation mix by causeOfDamage
select 
	elevatedBuildingIndicator as grp,
    causeOfDamage as var,
    count(*) as n,
    round(count(*) * 1.0 / sum(count(*)) over (partition by elevatedBuildingIndicator), 4) as share_in_group
from calculation_values
group by elevatedBuildingIndicator, causeOfDamage
order by var, grp;

--L5 prep: cause mix by state)
select 
	state as grp,
    causeOfDamage as var,
    count(*) as n,
    round(count(*) * 1.0 / sum(count(*)) over (partition by state), 4) as share_in_group
from calculation_values
group by state, causeOfDamage
order by var, grp;


--task 4: group profile (n, share of rows with depth from 1 to 11 in, share with year of loss 2021 or later, median property value)
with r AS (
    SELECT
     	elevatedBuildingIndicator as elevated,
    	bin_id as id,
    	buildingPropertyValue_num as property_value,
    	yearOfLoss as year,
        COUNT(*) OVER (PARTITION BY elevatedBuildingIndicator) AS n,
        ROW_NUMBER() OVER (PARTITION BY elevatedBuildingIndicator ORDER BY (buildingPropertyValue_num)) AS rn
    FROM binned_values
)
SELECT 
	elevated,
    MAX(n) AS n,
    -- bin 0 = 1–11 in because zero depth is excluded and depth is an integer.
    ROUND(SUM(CASE WHEN id = 0 THEN 1 ELSE 0 END) * 1.0 / MAX(n), 4) AS bin_zero_share,
    ROUND(SUM(CASE WHEN CAST(year AS INTEGER) < 2021 THEN 1 ELSE 0 END) * 1.0 / MAX(n), 4) AS before_2021_share,
    ROUND(SUM(CASE WHEN CAST(year AS INTEGER) >= 2021 THEN 1 ELSE 0 END) * 1.0 / MAX(n), 4) AS twenty_twenty_one_and_later_share,
	MAX(CASE WHEN rn = MAX(1, (50 * n + 99) / 100) THEN property_value END) AS median_property_value
from r
group by elevated;

--5a view of group × flood_type × bin with n, median and CI	
drop view if exists strat_by_flood_type;
create view  strat_by_flood_type as
with r as (
  select 
  		elevatedBuildingIndicator as grp, 
  		flood_type as stratum, 
  		bin_id, 
  		buildingDamageAmount_num * 1.0 / buildingPropertyValue_num as y,
        row_number() over (partition by elevatedBuildingIndicator, flood_type, bin_id order by (buildingDamageAmount_num * 1.0 / buildingPropertyValue_num)) as rn,
        count(*) over (partition by elevatedBuildingIndicator, flood_type, bin_id) as n
  from stratified_values
),
p as (
  select 
  		grp, stratum, bin_id, 
        max(n) as n,
        max(case when rn = max(1, (50 * n + 99) / 100) then y end) as median,
        min(case when (2 * rn - n) * (2 * rn - n) <= 4 * n then y end) as ci_low,
        max(case when (2 * rn - n) * (2 * rn - n) <= 4 * n then y end) as ci_high
  from r
  group by grp, stratum, bin_id
),
groups as (select distinct elevatedBuildingIndicator as grp from stratified_values),
strata as (select distinct flood_type as stratum from stratified_values)
select 
	s.stratum, 
	b.bin_id, 
	g.grp, 
	b.bin_label, 
	p.n, 
	p.median, 
	p.ci_low, 
	p.ci_high
	from groups as g
cross join strata as s
cross join bin_defs as b
left join p
  on p.grp = g.grp and p.stratum = s.stratum and p.bin_id = b.bin_id;

	
	
-- task 5b: one row per flood_type × bin
select stratum, bin_id, bin_label,
       max(case when grp = '0' then n end)       as n_0,
       max(case when grp = '0' then median end)  as median_0,
       max(case when grp = '0' then ci_low end)  as ci_low_0,
       max(case when grp = '0' then ci_high end) as ci_high_0,
       max(case when grp = '1' then n end)       as n_1,
       max(case when grp = '1' then median end)  as median_1,
       max(case when grp = '1' then ci_low end)  as ci_low_1,
       max(case when grp = '1' then ci_high end) as ci_high_1
from strat_by_flood_type
group by stratum, bin_id, bin_label
order by stratum, bin_id;

--task 5c: elevation by state mix 
with m as (
select elevatedBuildingIndicator as grp,
       state as var,
       count(*) as n,
       round(count(*) * 1.0
             / sum(count(*)) over (partition by elevatedBuildingIndicator), 4)
         as share_in_group
from calculation_values
group by grp, state
)
select var,
       max(case when grp = '0' then share_in_group end) as share_0,
       max(case when grp = '1' then share_in_group end) as share_1,
       coalesce(max(case when grp = '1' then share_in_group end), 0) - coalesce(max(case when grp = '0' then share_in_group end), 0) as diff
from m
group by var
order by abs(diff) desc
limit 10;

-- Task 5d: view of group × era × bin with n, median and CI	
drop view if exists strat_by_era;
create view strat_by_era as
with r as (
  select elevatedBuildingIndicator as grp, era as stratum, bin_id, buildingDamageAmount_num * 1.0 / buildingPropertyValue_num as y,
         row_number() over (partition by elevatedBuildingIndicator, era, bin_id order by buildingDamageAmount_num * 1.0 / buildingPropertyValue_num) as rn,
         count(*) over (partition by elevatedBuildingIndicator, era, bin_id) as n
  from stratified_values
),
p as (
  select grp, stratum, bin_id,
         max(n) as n,
         max(case when rn = max(1, (50 * n + 99) / 100) then y end) as median,
         min(case when (2 * rn - n) * (2 * rn - n) <= 4 * n then y end) as ci_low,
         max(case when (2 * rn - n) * (2 * rn - n) <= 4 * n then y end) as ci_high
  from r
  group by grp, stratum, bin_id
),
groups as (select distinct elevatedBuildingIndicator as grp from stratified_values),
strata as (select distinct era as stratum from stratified_values)
select s.stratum, b.bin_id, g.grp, b.bin_label, p.n, p.median, p.ci_low, p.ci_high
from groups as g
cross join strata as s
cross join bin_defs as b
left join p
  on p.grp = g.grp and p.stratum = s.stratum and p.bin_id = b.bin_id
order by s.stratum, b.bin_id, g.grp;

-- wide 5d
select stratum, bin_id, bin_label,
       max(case when grp = '0' then n end)       as n_0,
       max(case when grp = '0' then median end)  as median_0,
       max(case when grp = '0' then ci_low end)  as ci_low_0,
       max(case when grp = '0' then ci_high end) as ci_high_0,
       max(case when grp = '1' then n end)       as n_1,
       max(case when grp = '1' then median end)  as median_1,
       max(case when grp = '1' then ci_low end)  as ci_low_1,
       max(case when grp = '1' then ci_high end) as ci_high_1
from strat_by_era
group by stratum, bin_id, bin_label
order by stratum, bin_id;

-- Task 5e: view of group × state × bin with n, median and CI	
drop view if exists strat_by_state;
create view strat_by_state as
with r as (
  select elevatedBuildingIndicator as grp, state_stratum as stratum, bin_id, buildingDamageAmount_num * 1.0 / buildingPropertyValue_num as y,
         row_number() over (partition by elevatedBuildingIndicator, state_stratum, bin_id order by buildingDamageAmount_num * 1.0 / buildingPropertyValue_num) as rn,
         count(*) over (partition by elevatedBuildingIndicator, state_stratum, bin_id) as n
  from stratified_values
),
p as (
  select grp, stratum, bin_id,
         max(n) as n,
         max(case when rn = max(1, (50 * n + 99) / 100) then y end) as median,
         min(case when (2 * rn - n) * (2 * rn - n) <= 4 * n then y end) as ci_low,
         max(case when (2 * rn - n) * (2 * rn - n) <= 4 * n then y end) as ci_high
  from r
  group by grp, stratum, bin_id
),
groups as (select distinct elevatedBuildingIndicator as grp from stratified_values),
strata as (select distinct state_stratum as stratum from stratified_values)
select s.stratum, b.bin_id, g.grp, b.bin_label, p.n, p.median, p.ci_low, p.ci_high
from groups as g
cross join strata as s
cross join bin_defs as b
left join p
  on p.grp = g.grp and p.stratum = s.stratum and p.bin_id = b.bin_id
order by s.stratum, b.bin_id, g.grp;

select * from strat_by_state;

-- wide 5e
select stratum, bin_id, bin_label,
       max(case when grp = '0' then n end)       as n_0,
       max(case when grp = '0' then median end)  as median_0,
       max(case when grp = '0' then ci_low end)  as ci_low_0,
       max(case when grp = '0' then ci_high end) as ci_high_0,
       max(case when grp = '1' then n end)       as n_1,
       max(case when grp = '1' then median end)  as median_1,
       max(case when grp = '1' then ci_low end)  as ci_low_1,
       max(case when grp = '1' then ci_high end) as ci_high_1
from strat_by_state
group by stratum, bin_id, bin_label
order by stratum, bin_id;

-- Task 5g New jersey flood type mix by elevation
with m as ( 
select elevatedBuildingIndicator as grp,
       causeOfDamage as var,
       count(*) as n,
       round(count(*) * 1.0
             / sum(count(*)) over (partition by elevatedBuildingIndicator), 4)
         as share_in_group
from calculation_values
where state = 'NJ'
group by elevatedBuildingIndicator, causeOfDamage
)
select var,
       max(case when grp = '0' then share_in_group end) as share_0,
       max(case when grp = '1' then share_in_group end) as share_1,
       coalesce(max(case when grp = '0' then share_in_group end), 0)
     - coalesce(max(case when grp = '1' then share_in_group end), 0) as diff
from m
group by var
order by abs(diff) desc;


--Task 6a
--add average water depth for each bin
with x_per_bin as (
  select  bin_id,
         avg(waterDepth_int) / 12.0 as x_ft,
         count(*) as n_x
  from binned_values
  group by bin_id
)
select  s.bin_id, x.x_ft, s.n, s.median, s.ci_low, s.ci_high, x.n_x
from bin_stats as s
join x_per_bin as x
  on x.bin_id = s.bin_id
where s.bin_id >= 2
order by s.bin_id;	
--add average water depth for each bin but separate elevated from non-elevated
with x_per_bin as (
  select elevatedBuildingIndicator as grp, bin_id,
         avg(waterDepth_int) / 12.0 as x_ft,
         count(*) as n_x
  from binned_values
  group by elevatedBuildingIndicator, bin_id
)
select s.elevated, s.bin_id, x.x_ft, s.n, s.median, s.ci_low, s.ci_high, x.n_x
from depth_bins_by_elev as s
join x_per_bin as x
  on x.grp = s.elevated and x.bin_id = s.bin_id
where s.bin_id >= 2
order by s.elevated, s.bin_id;