--Task 1: count rows passing / failing the basic validity checks
Select
	(SELECT count(*) from nfip_claims_raw)  as raw_count,
	count(*) as rows_passing,
	(SELECT count(*) from nfip_claims_raw) - count(*) as rows_failing 
from nfip_claims_raw 
where 	
	id is not null and cast(strftime('%Y', dateOfLoss) as integer) is not null and cast(yearOfLoss as integer) is not null
	and trim(id) <> '' 
	and cast(strftime('%Y', dateOfLoss) as integer) = cast(yearOfLoss as integer)
	and state GLOB '[A-Z][A-Z]'; -- 1 Fail --2731064 raw_count --2731063 rows_passing

--task 2: check for mismatched dateOfLoss/yearOfLoss 
SELECT 
	id,
	cast(strftime('%Y', dateOfLoss) as integer) as dateOfLoss_year,
	cast(yearOfLoss as integer) as yearOfLoss
from nfip_claims_raw 
where 	
	cast(strftime('%Y', dateOfLoss) as integer) is null 
	or cast(yearOfLoss as integer) is null
	or cast(strftime('%Y', dateOfLoss) as integer) <> cast(yearOfLoss as integer); --0

--task 3: check for duplicate ids
select 
	id, 
	count(*) as n
from nfip_claims_raw 
group by id
having count(*) > 1; --0

-- task 4: find bad state entries
SELECT 	
	id,
	case when state is NULL then 'NULL'
            when UPPER(TRIM(state)) = '' then 'BLANK'
            else state end as bad_state
from nfip_claims_raw 
where 
	state is null or not state GLOB '[A-Z][A-Z]'; --1

SELECT 
	count(*),
	state
from nfip_claims_raw 
group by state; --1 blank state entry all upper case
select * from nfip_claims_raw  where state = '';

--Task 5 pull the fields with integer or numeric values

--Task 5a check for bad dollar values
Select
	SUM(CASE WHEN buildingPropertyValue IS NULL OR trim(buildingPropertyValue) = '' THEN 1 ELSE 0 END) AS prop_val_missing_count, --598704
  	SUM(CASE WHEN buildingDamageAmount IS NULL OR trim(buildingDamageAmount) = '' THEN 1 ELSE 0 END) AS dmg_amt_missing_count, --596677
  	SUM(CASE WHEN totalBuildingInsuranceCoverage IS NULL OR trim(totalBuildingInsuranceCoverage) = '' THEN 1 ELSE 0 END) AS total_building_missing_count, --2
	SUM(CASE WHEN trim(buildingPropertyValue) IN ('.', '-', '+') THEN 1 ELSE 0 END) AS prop_val_lone_symbol_count, --0
  	SUM(CASE WHEN trim(buildingDamageAmount) IN ('.', '-', '+') THEN 1 ELSE 0 END) AS dmg_amt_lone_symbol_count, --0
  	SUM(CASE WHEN trim(totalBuildingInsuranceCoverage) IN ('.', '-', '+') THEN 1 ELSE 0 END) AS  total_building_symbol_count, --0
  	SUM(CASE WHEN trim(COALESCE(buildingPropertyValue, '')) <> '' AND trim(buildingPropertyValue) GLOB '*[^0-9.-]*' THEN 1 ELSE 0 END) AS prop_val_bad_chars_count, --0
  	SUM(CASE WHEN trim(COALESCE(buildingDamageAmount, '')) <> '' AND trim(buildingDamageAmount) GLOB '*[^0-9.-]*' THEN 1 ELSE 0 END) AS dmg_amt_bad_chars_count, --0
  	SUM(CASE WHEN trim(COALESCE(totalBuildingInsuranceCoverage, '')) <> '' AND trim(totalBuildingInsuranceCoverage) GLOB '*[^0-9.-]*' THEN 1 ELSE 0 END) AS total_building_bad_chars_count --0
FROM nfip_claims_raw;

-- Task 5b check for depth values
Select count(*) from nfip_claims_raw where waterDepth like'%.%'; -- 0
Select
	SUM(CASE WHEN waterDepth IS NULL OR trim(waterDepth) = '' THEN 1 ELSE 0 END) AS water_Depth_missing_count, --238548
  	SUM(CASE WHEN interiorWaterDepth IS NULL OR trim(interiorWaterDepth) = '' THEN 1 ELSE 0 END) AS interiorWaterDepth_missing_count, --2340726
  	SUM(CASE WHEN exteriorWaterDepth IS NULL OR trim(exteriorWaterDepth) = '' THEN 1 ELSE 0 END) AS exteriorWaterDepth_missing_count, --2280189
  	SUM(CASE WHEN exteriorWaterDepth IS NULL OR trim(exteriorWaterDepth) = '' or interiorWaterDepth IS NULL OR trim(interiorWaterDepth) = '' THEN 1 ELSE 0 END) AS exterior_or_interiorWaterDepth_missing_count, --2342681
	SUM(CASE WHEN trim(waterDepth) IN ('.', '-', '+') THEN 1 ELSE 0 END) AS waterDepth_lone_symbol_count, --0
  	SUM(CASE WHEN trim(interiorWaterDepth) IN ('.', '-', '+') THEN 1 ELSE 0 END) AS interiorWaterDepth_lone_symbol_count, --0
  	SUM(CASE WHEN trim(exteriorWaterDepth) IN ('.', '-', '+') THEN 1 ELSE 0 END) AS exteriorWaterDepth_lone_symbol_count, --0
  	SUM(CASE WHEN trim(COALESCE(waterDepth, '')) <> '' AND trim(waterDepth) GLOB '*[^0-9.-]*' THEN 1 ELSE 0 END) AS water_Depth_bad_chars_count, --0
  	SUM(CASE WHEN trim(COALESCE(interiorWaterDepth, '')) <> '' AND trim(interiorWaterDepth) GLOB '*[^0-9.-]*' THEN 1 ELSE 0 END) AS interiorWaterDepth_bad_chars_count, --0
  	SUM(CASE WHEN trim(COALESCE(exteriorWaterDepth, '')) <> '' AND trim(exteriorWaterDepth) GLOB '*[^0-9.-]*' THEN 1 ELSE 0 END) AS exteriorWaterDepth_bad_chars_count --0
FROM nfip_claims_raw;

--Task 5c (cast text fields to numeric types) -> moved to 02_pipeline Step 1 (cast_values)
--Task 6 (validity checks + scope filters) -> moved to 02_pipeline Step 2 (filtered_values)
--Run 02_pipeline Steps 1–2 before Tasks 7–9; they query cast_values / filtered_values.


--Task 7 count values filtering
-- 7a Count waterDepth values 
SELECT 
	count(buildingDamageAmount_num) as n, --1718238
	sum(case when waterDepth_int is null then 1 else 0 end) as null_depth_int, --135866
	sum(case when waterDepth_int < 0 then 1 else 0 end) as neg_depth_int, --81987
	sum(case when waterDepth_int = 0 then 1 else 0 end) as zero_depth_int, --467492
	sum(case when waterDepth_int > 0 then 1 else 0 end) as pos_depth_int --1032893
from filtered_values; -- null + neg + zero + pos = 1718238

-- 7b Count depth sign by causeOfDamage 
with c as(
SELECT 
	causeOfDamage,
	sum(case when waterDepth_int is not null then 1 else 0 end) as n,
	sum(case when waterDepth_int < 0 then 1 else 0 end) as neg_depth_count,
	sum(case when waterDepth_int = 0 then 1 else 0 end) as zero_depth_count,
	sum(case when waterDepth_int > 0 then 1 else 0 end) as pos_depth_count
from filtered_values
group by causeOfDamage
),
stats as(
Select
	causeOfDamage,
	n as depth_entries,
	neg_depth_count,
	zero_depth_count,
	pos_depth_count,
	round(neg_depth_count * 1.0 / n, 5) as neg_share,
	round(zero_depth_count * 1.0 /n, 5) as zero_depth_share,
	round(pos_depth_count * 1.0 /n, 5) as pos_depth_share
from c
)
SELECT 
	causeOfDamage,
	depth_entries,
	neg_depth_count,
	zero_depth_count,
	pos_depth_count,
	neg_share,
	zero_depth_share,
	pos_depth_share
from stats; -- sum(depth_entries) = 1582372 (1718238 - 135866 null); sum(neg) 81987, sum(zero) 467492, sum(pos) 1032893

--task 7c (pre-filter) count negative/zero/positive property value before the Step 2 value > 0 filter
Select
	sum(case when buildingPropertyValue_num < 0 then 1 else 0 end) as neg_PropertyValue_count, 
	sum(case when buildingPropertyValue_num = 0 then 1 else 0 end) as zero_PropertyValue_count, 
	sum(case when buildingPropertyValue_num > 0 then 1 else 0 end) as pos_PropertyValue_count, 
	sum(case when buildingDamageAmount_num = 0 and buildingPropertyValue_num = 0 then 1 else 0 end) as dmg_and_value_both_zero_count 
from cast_values;

--task 7c count negative/zero/positive for amount terms. 
Select
	sum(case when buildingDamageAmount_num < 0 then 1 else 0 end) as neg_DamageAmount_count,
	sum(case when buildingDamageAmount_num = 0 then 1 else 0 end) as zero_DamageAmount_count, 
	sum(case when buildingDamageAmount_num > 0 then 1 else 0 end) as pos_DamageAmount_count,
	sum(case when totalBuildingInsuranceCoverage_num < 0 then 1 else 0 end) as neg_total_coverage_count, 
	sum(case when totalBuildingInsuranceCoverage_num = 0 then 1 else 0 end) as zero_total_coverage_count,
	sum(case when totalBuildingInsuranceCoverage_num > 0 then 1 else 0 end) as pos_total_coverage_count,
	sum(case when buildingDamageAmount_num = buildingPropertyValue_num and buildingDamageAmount_num > 0 and buildingPropertyValue_num > 0 then 1 else 0 end) as dmg_and_val_both_equal_and_positive, 
	sum(case when buildingDamageAmount_num > buildingPropertyValue_num and buildingDamageAmount_num > 0 and buildingPropertyValue_num > 0 then 1 else 0 end) as Dmg_greater_than_val, --1594 (= 02_pipeline Step 5 dmg_over_value)
	sum(case when buildingDamageAmount_num > totalBuildingInsuranceCoverage_num and buildingDamageAmount_num > 0 and totalBuildingInsuranceCoverage_num > 0 then 1 else 0 end) as Dmg_greater_than_total_coverage
from filtered_values; -- neg + zero + pos DamageAmount = 1718238

--task 7d Compare the damage ratio of zero-depth claims with positive-depth claims	
select
	case 
		when waterDepth_int > 0 then 'pos' 
		when waterDepth_int = 0 then 'zero' 
		when waterDepth_int < 0 then 'neg' else 'null' end as depth_sign,
	count(*) as n,
	min(buildingDamageAmount_num) as min_damage,
	max(buildingDamageAmount_num) as max_damage,
	round(avg(buildingDamageAmount_num), 2) as mean_damage,
	sum(buildingDamageAmount_num) as total_damage,
	round(avg(buildingDamageAmount_num * 1.0 / buildingPropertyValue_num), 4) as mean_damage_ratio
from filtered_values
group by depth_sign
order by depth_sign; -- n: neg 81987, null 135866, pos 1032893, zero 467492

--task 7e calculate percentiles for building damage for each depth type
with categorized as(
select
	case 
		when waterDepth_int > 0 then 'pos' 
		when waterDepth_int = 0 then 'zero' 
		when waterDepth_int < 0 then 'neg' else 'null' end as depth_sign,
		buildingDamageAmount_num * 1.0 / buildingPropertyValue_num as x
from filtered_values
), 
row_count as (
	select
		depth_sign,
		x,
		row_number() over (partition by depth_sign order by x) as row_num,
		count(*) over (partition by depth_sign) as n
	from categorized
),
p(pct) as (
	values (10), (25), (50), (75), (90)
)
SELECT 
	r.depth_sign,
	p.pct,
	r.x as damage_ratio
from p 
join row_count as r on r.row_num = max(1, (p.pct * r.n + 99) / 100)
order by r.depth_sign, p.pct;

--task 7f calculate percentile buckets for building damage for each depth type
with categorized as(
select
	id,
	case 
		when waterDepth_int > 0 then 'pos' 
		when waterDepth_int = 0 then 'zero' 
		when waterDepth_int < 0 then 'neg' else 'null' end as depth_sign,
		buildingDamageAmount_num as Damage_Amount
from filtered_values
), 
t as (
	SELECT 
		depth_sign as depth_type,
		Damage_Amount,		
		ntile(10) over (partition by depth_sign order by Damage_Amount) as decile
	from categorized 
)
SELECT 	
	depth_type,
	decile, 
	count(*) as n,
	min(Damage_Amount) as lo,
	max(Damage_Amount) as hi
from t
group by depth_type, decile
order by depth_type, decile;


--task 8 count the fields with small value ranges 
Select	
	 elevatedBuildingIndicator,
	 count(*) as n
from filtered_values
group by elevatedBuildingIndicator; 

Select	
	 foundationType,
	 count(*) as n,
	 yearOfLoss
from filtered_values
group by yearOfLoss, foundationType; 

Select	
	 numberOfFloorsInTheInsuredBuilding,
	 count(*) as n
from filtered_values
group by numberOfFloorsInTheInsuredBuilding; 

Select	
	 occupancyType,
	 count(*) as n
from filtered_values
group by occupancyType order by occupancyType; -- only '1' and '11' (scope filter in filtered_values)

Select	
	 basementEnclosureCrawlspaceType,
	 count(*) as n
from filtered_values
group by basementEnclosureCrawlspaceType;


-- task 9a Check amount outliers
select id, buildingPropertyValue_num, buildingDamageAmount_num, totalBuildingInsuranceCoverage_num, waterDepth_int, yearOfLoss
from filtered_values order by buildingPropertyValue_num desc limit 20;
select id, buildingPropertyValue_num, buildingDamageAmount_num, totalBuildingInsuranceCoverage_num, waterDepth_int, yearOfLoss
from filtered_values order by buildingDamageAmount_num desc limit 20;
select id, buildingPropertyValue_num, buildingDamageAmount_num, totalBuildingInsuranceCoverage_num, waterDepth_int, yearOfLoss
from filtered_values order by totalBuildingInsuranceCoverage_num desc limit 20;
select id, buildingPropertyValue_num, buildingDamageAmount_num, totalBuildingInsuranceCoverage_num, waterDepth_int, yearOfLoss
from filtered_values order by waterDepth_int desc limit 20;

-- 9b partition buildingPropertyValue to find reasonably outluier cutoff point
with r as (
  select 
	  buildingPropertyValue_num as x,
	  row_number() over (order by buildingPropertyValue_num) as rn,
	  count(*) over () as n
  from filtered_values
),
p(bp) as (values (9960), (9961), (9962), (9963), (9964), (9965), (9966), (9967), (9968), (9969), (9970), (9971), (9972), (9973), (9974), (9975), (9976), (9977), (9978), (9979), (9980), (9999))
select 
	p.bp / 100.0 as pct, 
	r.x
from p
join r on r.rn = max(1, (p.bp * r.n + 9999) / 10000)
order by p.bp; -- 5,000,000 crossover between 99.72 and 99.73 (4727 rows >= 5M of 1718238) 

-- 9c partition waterDepth to find reasonably outlier cutoff point
with r as (
  select 
	 waterDepth_int as x,
	  row_number() over (order by waterDepth_int) as rn,
	  count(*) over () as n
  from filtered_values
  where waterDepth_int > 0
),
p(bp) as (values (9960), (9961), (9962), (9963), (9964), (9965), (9966), (9967), (9968), (9969), (9970), (9971), (9972), (9973), (9974), (9975), (9976), (9977), (9978), (9979), (9980), (9981), (9982), (9983), (9984), (9985), (9986), (9987), (9988), (9989), (9990), (9991), (9992), (9993), (9994), (9995), (9996), (9997), (9998), (9999))
select 
	p.bp / 100.0 as pct, 
	r.x
from p
join r on r.rn = max(1, (p.bp * r.n + 9999) / 10000)
order by p.bp; -- 360 crossover between 99.97 and 99.98 (232 rows > 360 of 1032893 positive) -> 02_pipeline Step 3 cutoff

-- 9d do the outliers for waterDepth only really exist in years with giant storms?
SELECT
  yearOfLoss,
  COUNT(*) AS total_records,
  sum(case WHEn waterDepth_int >= 120 then 1 else 0 end) AS records_120_plus,
  sum(case WHEn waterDepth_int >= 144 then 1 else 0 end) AS records_144_plus,
  sum(case WHEn waterDepth_int >= 240 then 1 else 0 end) AS records_240_plus,
  sum(case WHEn waterDepth_int >= 300 then 1 else 0 end) AS records_300_plus,
  MAX(waterDepth_int) AS max_water_depth_in
FROM filtered_values
GROUP BY yearOfLoss
HAVING sum(case WHEn waterDepth_int >= 120 then 1 else 0 end) > 0
ORDER BY yearOfLoss DESC;

--9e Compute the median damage ratio by depth band
WITH banded AS (
    SELECT
        CASE
            WHEN waterDepth_int BETWEEN 120 AND 143 THEN '120–143'
            WHEN waterDepth_int BETWEEN 144 AND 239 THEN '144–239'
            WHEN waterDepth_int BETWEEN 240 AND 299 THEN '240–299'
            WHEN waterDepth_int BETWEEN 300 AND 360 THEN '300–360' 
        END AS depth_band,
        (buildingDamageAmount_num * 1.0)/ buildingPropertyValue_num AS damage_ratio
    FROM filtered_values
    WHERE waterDepth_int >= 120 
    and waterDepth_int <= 360 
    AND buildingDamageAmount_num IS NOT NULL 
    AND buildingPropertyValue_num > 0 
    and buildingPropertyValue_num < 5000000 
    and buildingDamageAmount_num <= buildingPropertyValue_num 	  
),
ranked AS (
    SELECT
        depth_band,
        CASE depth_band
            WHEN '120–143' THEN 1
            WHEN '144–239' THEN 2
            WHEN '240–299' THEN 3
            WHEN '300–360' THEN 4  
        END AS band_order,
        damage_ratio,
        ROW_NUMBER() OVER (PARTITION BY depth_band ORDER BY damage_ratio) AS rn,
        COUNT(*) OVER (PARTITION BY depth_band) AS n_records
    FROM banded
    WHERE depth_band IS NOT NULL
),
median_values AS (
    SELECT
        depth_band,
        band_order,
        n_records,
        damage_ratio
    FROM ranked
    WHERE rn IN ((n_records + 1) / 2, (n_records + 2) / 2)
)
SELECT
    depth_band,
    MAX(n_records) AS n_records,
    AVG(damage_ratio) AS median_damage_ratio
FROM median_values
GROUP BY depth_band, band_order
ORDER BY band_order; -- 300–360 band still includes the TX 2017 >= 340 rows; 9f flags them

--9f check the 2017 TX outliers
Select 
	yearOfLoss as year,
	waterDepth_int as depth,
	buildingPropertyValue_num as property_value,
	buildingDamageAmount_num as building_damage,
	totalBuildingInsuranceCoverage_num as total_coverage,		
	id,
	causeOfDamage as cause_of_damage,
	state 	
from filtered_values
where waterDepth_int >= 120 and yearOfLoss = '2017' and state = 'TX'
order by waterDepth_int; -- 73 rows at depth >= 340 (= 02_pipeline Step 5 tx_2017_340_plus) -> excluded in Step 3

--9g check the negative depth against elevation values
SELECT 
	elevatedBuildingIndicator as elevated,
	sum(case when waterDepth_int < 0 then 1 else 0 end) as neg_count,
	sum(case when waterDepth_int = 0 then 1 else 0 end) as zero_count,
	sum(case when waterDepth_int > 0 then 1 else 0 end) as pos_count
from filtered_values
where waterDepth_int is not null and waterDepth_int <= 360
	  and buildingPropertyValue_num < 5000000
	  and buildingDamageAmount_num <= buildingPropertyValue_num
	  and NOT (state = 'TX' AND yearOfLoss = '2017' AND waterDepth_int >= 340)
group by elevatedBuildingIndicator; -- sum(neg_count + pos_count) = 1112241 (= calculation_ready_values; negatives kept, zeros dropped)

--Task 10 (exclusions identified by Tasks 7–9) -> moved to 02_pipeline Step 3 (calculation_ready_values)