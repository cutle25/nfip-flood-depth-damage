--Step 1 (was Task 5c): cast text fields to numeric types
drop view if exists cast_values;
create view cast_values as 
	Select 
		id,
		dateOfLoss, 
		elevatedBuildingIndicator,
		foundationType,
		numberOfFloorsInTheInsuredBuilding,
		occupancyType,
		basementEnclosureCrawlspaceType,
		yearOfLoss,
		causeOfDamage,
		state, 
		case when waterDepth is NOT null and trim(waterDepth) != '' then cast((trim(waterDepth)) as integer) end as waterDepth_int,
		case when buildingPropertyValue is not null and trim(buildingPropertyValue) != '' then cast((trim(buildingPropertyValue)) as numeric) end as buildingPropertyValue_num,
    	case when buildingDamageAmount is not null and trim(buildingDamageAmount) != '' then cast((trim(buildingDamageAmount)) as numeric) end as buildingDamageAmount_num,
    	case when totalBuildingInsuranceCoverage is not null and trim(totalBuildingInsuranceCoverage) != '' then cast((trim(totalBuildingInsuranceCoverage)) as numeric) end as totalBuildingInsuranceCoverage_num
from nfip_claims_raw;

--Step 2 (was Task 6): validity checks + scope filters
drop view if exists filtered_values;
create view filtered_values as 
	SELECT 
		id,
		elevatedBuildingIndicator,
		foundationType,
		numberOfFloorsInTheInsuredBuilding,
		occupancyType,
		basementEnclosureCrawlspaceType,
		yearOfLoss,
		causeOfDamage,
		state,
		waterDepth_int,
		buildingPropertyValue_num,
		buildingDamageAmount_num,
		totalBuildingInsuranceCoverage_num
from cast_values
where 
	id is not null and trim(id) <> ''
	and cast(strftime('%Y', dateOfLoss) as integer) = cast(yearOfLoss as integer)
	and id not in (select id from nfip_claims_raw where id is not null group by id having count(*) > 1)
	and coalesce(numberOfFloorsInTheInsuredBuilding, '') not in ('5','6')  			--scope 2
	and buildingPropertyValue_num is not null and  buildingPropertyValue_num > 0	--scope 3
	and buildingDamageAmount_num is not null						--scope 4
	and occupancyType in ('1','11')                                 --scope 1	   
	and causeOfDamage in ('0','1','2','3','4','A','B','C','D');     --scope 5 

--Step 3 (was Task 10): exclusions identified by the profiling in 01 Tasks 7–9
drop view if exists calculation_ready_values;
create view calculation_ready_values as 
	SELECT 
		id,
		elevatedBuildingIndicator,
		numberOfFloorsInTheInsuredBuilding,
		occupancyType,
		yearOfLoss,
		causeOfDamage,
		state,
		waterDepth_int,
		buildingPropertyValue_num,
		buildingDamageAmount_num,
		totalBuildingInsuranceCoverage_num
from filtered_values
where waterDepth_int is not null --issue 5
	  and waterDepth_int != 0    --issue 5        
	  and waterDepth_int <= 360  --issue 6
	  and  waterDepth_int != 99 --issue 7  
	  and buildingPropertyValue_num < 5000000 --issue 8      
	  and buildingDamageAmount_num <= buildingPropertyValue_num --issue 9 
	  and NOT (state = 'TX' AND yearOfLoss = '2017' AND waterDepth_int >= 340); --issue 10

--Step 4: 'rows after' table for pipeline steps
select 
	'raw' as stage, 
	count(*) as n 
from nfip_claims_raw --2731064
union all 
select 
	'cast_values', 
	count(*) 
from cast_values --2731064
union all 
select 
	'filtered_values', 
	count(*) 
from filtered_values --1718238
union all 
select 
	'calculation_ready_values', 
	count(*) 
from calculation_ready_values; --1104763

--Step 5: removed by step for issues exclusions (rules overlap)
select
	count(*) as filtered_n, --1718238
	sum(case when waterDepth_int is null then 1 else 0 end) as null_depth, --135866
	sum(case when waterDepth_int = 0 then 1 else 0 end) as zero_depth, --467492
	sum(case when waterDepth_int > 360 then 1 else 0 end) as depth_over_360, --232
	sum(case when waterDepth_int = 99 then 1 else 0 end) as depth_equals_99, --7562
	sum(case when buildingPropertyValue_num >= 5000000 then 1 else 0 end) as value_5m_plus, --4727
	sum(case when buildingDamageAmount_num > buildingPropertyValue_num then 1 else 0 end) as dmg_over_value, --1594
	sum(case when state = 'TX' and yearOfLoss = '2017' and waterDepth_int >= 340 then 1 else 0 end) as tx_2017_340_plus --73
from filtered_values;

--step 6: create table to work from in modeling phase
drop table if exists calculation_values;
create table calculation_values as Select * from calculation_ready_values;
select count(*) from calculation_values; --1104763

