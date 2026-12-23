extends Node
## Central single-player economy, progression and save service.
signal state_changed
signal notification_requested(message: String)

const SAVE_PATH := "user://business_empire_save.json"
const BACKUP_PATH := "user://business_empire_save.backup.json"
const OFFLINE_CAP_SECONDS := 8.0 * 60.0 * 60.0
const EUR_RATE := 0.92
const SAVE_INTERVAL := 10.0
const JOB_WORK_ENERGY_COST := 18

var cash_cents: int = 0
var eur_cents: int = 0
var selected_currency: String = "USD"
var language: String = "ar"
var graphics_quality: String = "balanced"
var control_sensitivity: float = 0.0032
var walk_speed_setting: float = 5.2
var sprint_speed_setting: float = 7.8
var touch_controls_enabled: bool = true
var player_level: int = 1
var lifetime_earnings_cents: int = 0
var total_businesses_bought: int = 0
var total_upgrades: int = 0
var prestige_points: int = 0
var last_timestamp: int = 0
var save_accumulator: float = 0.0
var ui_accumulator: float = 0.0
var income_fractional: float = 0.0
var offline_earnings_last_load: int = 0

var districts: Dictionary = {
	"commercial": {"name": "Commercial", "unlocked": true, "cost": 0, "business_ids": ["corner_store", "fashion_shop"]},
	"restaurants": {"name": "Restaurants", "unlocked": false, "cost": 2500000, "business_ids": ["coffee_house", "restaurant"]},
	"industrial": {"name": "Industrial", "unlocked": false, "cost": 12000000, "business_ids": ["factory"]},
	"logistics": {"name": "Logistics", "unlocked": false, "cost": 65000000, "business_ids": ["delivery_company"]},
	"real_estate": {"name": "Real Estate", "unlocked": false, "cost": 250000000, "business_ids": ["hotel"]},
	"technology": {"name": "Technology", "unlocked": false, "cost": 1200000000, "business_ids": ["software_company"]},
	"financial": {"name": "Financial", "unlocked": false, "cost": 6000000000, "business_ids": ["investment_firm"]},
	"rural": {"name": "Rural & Agriculture", "unlocked": false, "cost": 320000, "business_ids": []},
	"residential": {"name": "Residential Suburbs", "unlocked": false, "cost": 480000, "business_ids": []},
	"university": {"name": "University Quarter", "unlocked": false, "cost": 950000, "business_ids": []},
	"entertainment": {"name": "Entertainment Quarter", "unlocked": false, "cost": 1450000, "business_ids": []},
	"coastal": {"name": "Coastal District", "unlocked": false, "cost": 2100000, "business_ids": []}
}

var businesses: Dictionary = {
	"corner_store": {"name":"Corner Store","district":"commercial","cost":85000,"revenue":18000,"expense":4500,"level":1,"owned":false,"employees":0,"manager":false,"description":"A neighborhood convenience store."},
	"fashion_shop": {"name":"Fashion Boutique","district":"commercial","cost":180000,"revenue":42000,"expense":13000,"level":1,"owned":false,"employees":0,"manager":false,"description":"A premium clothing retailer."},
	"coffee_house": {"name":"Coffee House","district":"restaurants","cost":550000,"revenue":78000,"expense":28000,"level":1,"owned":false,"employees":0,"manager":false,"description":"A busy specialty coffee shop."},
	"restaurant": {"name":"City Restaurant","district":"restaurants","cost":1100000,"revenue":145000,"expense":62000,"level":1,"owned":false,"employees":0,"manager":false,"description":"A full-service restaurant."},
	"factory": {"name":"Manufacturing Plant","district":"industrial","cost":4200000,"revenue":520000,"expense":245000,"level":1,"owned":false,"employees":0,"manager":false,"description":"A scalable manufacturing operation."},
	"delivery_company": {"name":"Delivery Company","district":"logistics","cost":18000000,"revenue":1900000,"expense":900000,"level":1,"owned":false,"employees":0,"manager":false,"description":"Regional transport and delivery."},
	"hotel": {"name":"Grand Hotel","district":"real_estate","cost":75000000,"revenue":7200000,"expense":3600000,"level":1,"owned":false,"employees":0,"manager":false,"description":"A premium hospitality asset."},
	"software_company": {"name":"Software Studio","district":"technology","cost":360000000,"revenue":28000000,"expense":11500000,"level":1,"owned":false,"employees":0,"manager":false,"description":"A growing technology company."},
	"investment_firm": {"name":"Investment Firm","district":"financial","cost":1800000000,"revenue":125000000,"expense":52000000,"level":1,"owned":false,"employees":0,"manager":false,"description":"A diversified financial group."}
}

var employee_roles: Dictionary = {
	"worker": {"name":"Worker","hire_cost":25000,"salary":2200,"revenue_bonus":0.04},
	"sales": {"name":"Sales Specialist","hire_cost":55000,"salary":4200,"revenue_bonus":0.08},
	"accountant": {"name":"Accountant","hire_cost":80000,"salary":5000,"revenue_bonus":0.0,"expense_reduction":0.08},
	"manager": {"name":"Manager","hire_cost":180000,"salary":12000,"revenue_bonus":0.12}
}

var employees_by_business: Dictionary = {}
var investments: Dictionary = {
	"bluechip": {"name":"Bluechip Holdings","price":50000,"shares":0,"dividend_rate":0.0015},
	"greenenergy": {"name":"Green Energy Co.","price":125000,"shares":0,"dividend_rate":0.0022},
	"techindex": {"name":"Technology Index","price":300000,"shares":0,"dividend_rate":0.0028}
}
var missions: Dictionary = {
	"first_purchase": {"title":"First acquisition","description":"Own your first business.","reward":50000,"completed":false},
	"three_upgrades": {"title":"Continuous improvement","description":"Purchase three upgrades.","reward":125000,"completed":false},
	"five_employees": {"title":"Build a team","description":"Hire five employees.","reward":200000,"completed":false},
	"millionaire": {"title":"Millionaire","description":"Reach $1,000,000 cash.","reward":350000,"completed":false},
	"five_businesses": {"title":"Business empire","description":"Own five different businesses.","reward":750000,"completed":false},
	"district_pioneer": {"title":"District pioneer","description":"Unlock three city districts.","reward":500000,"completed":false},
	"major_investor": {"title":"Major investor","description":"Own five investment shares.","reward":400000,"completed":false}
}
var mission_claimed: Dictionary = {}
var mission_ready_notified: Dictionary = {}
var _offline_elapsed: int = 0

# Life-simulation progression: the player starts with no cash or owned assets.
const DAILY_RENT_CENTS := 700
const DAILY_FOOD_CENTS := 700
const DAILY_TRANSPORT_CENTS := 400
const DAILY_LIVING_COST_CENTS := DAILY_RENT_CENTS + DAILY_FOOD_CENTS + DAILY_TRANSPORT_CENTS
const STARTING_ENERGY := 100
var player_name: String = "New Entrepreneur"
var player_energy: int = STARTING_ENERGY
var day_number: int = 1
var debt_cents: int = 0
var accepted_job_id: String = ""
var daily_job_completed: bool = false
var job_work_active: bool = false
var job_work_actions_completed: int = 0
var job_work_actions_required: int = 0
var daily_jobs: Dictionary = {}
var owned_properties: Dictionary = {}
var property_market: Dictionary = {
	"small_plot": {"name":"Small Building Plot","kind":"land","price":65000,"district":"commercial","owned":false,"stage":0,"rent":0,"company_id":""},
	"corner_shop_unit": {"name":"Vacant Shop Unit","kind":"shop","price":95000,"district":"commercial","owned":false,"stage":0,"rent":0,"company_id":""},
	"starter_home": {"name":"Small Apartment","kind":"home","price":125000,"district":"real_estate","owned":false,"stage":0,"rent":0,"company_id":""},
	"orchard_farm": {"name":"Small Orchard Farm","kind":"farm","price":180000,"district":"rural","owned":false,"stage":0,"rent":0,"company_id":""},
	"residential_apartment": {"name":"Suburban Apartment","kind":"home","price":210000,"district":"residential","owned":false,"stage":0,"rent":0,"company_id":""},
	"university_shop": {"name":"Campus Retail Unit","kind":"shop","price":165000,"district":"university","owned":false,"stage":0,"rent":0,"company_id":""},
	"entertainment_venue": {"name":"Entertainment Venue","kind":"shop","price":390000,"district":"entertainment","owned":false,"stage":0,"rent":0,"company_id":""},
	"coastal_plot": {"name":"Coastal Development Plot","kind":"land","price":275000,"district":"coastal","owned":false,"stage":0,"rent":0,"company_id":""},
	"residential_villa": {"name":"Suburban Family Villa","kind":"home","price":540000,"district":"residential","owned":false,"stage":0,"rent":0,"company_id":""},
	"industrial_warehouse": {"name":"Industrial Warehouse","kind":"shop","price":385000,"district":"industrial","owned":false,"stage":0,"rent":0,"company_id":""},
	"campus_cafe": {"name":"University Cafe Unit","kind":"shop","price":245000,"district":"university","owned":false,"stage":0,"rent":0,"company_id":""},
	"coastal_guesthouse": {"name":"Coastal Guesthouse","kind":"home","price":760000,"district":"coastal","owned":false,"stage":0,"rent":0,"company_id":""},
	"livestock_farm": {"name":"Livestock Farm","kind":"farm","price":265000,"district":"rural","owned":false,"stage":0,"rent":0,"company_id":""}
}
var companies: Dictionary = {}
var company_staff: Dictionary = {}
var company_employee_profiles: Dictionary = {}
var company_operations: Dictionary = {}
var supplier_orders: Array[Dictionary] = []
var company_branches: Dictionary = {}
var company_warehouses: Dictionary = {}
var logistics_transfers: Array[Dictionary] = []
var employment_market: Array[Dictionary] = []
var company_roles: Dictionary = {
	"worker":{"name":"Worker","hire_cost":3500,"daily_salary":900,"revenue_bonus":0.0,"expense_reduction":0.0},
	"sales":{"name":"Sales Specialist","hire_cost":5500,"daily_salary":1400,"revenue_bonus":0.07,"expense_reduction":0.0},
	"accountant":{"name":"Accountant","hire_cost":7000,"daily_salary":1600,"revenue_bonus":0.0,"expense_reduction":0.10},
	"manager":{"name":"Manager","hire_cost":12000,"daily_salary":2600,"revenue_bonus":0.10,"expense_reduction":0.05}
}
var farm_assets: Dictionary = {}
var last_living_settlement_day: int = 0
var last_day_income_cents: int = 0
var last_day_expenses_cents: int = 0
var last_day_net_cents: int = 0
var last_day_breakdown: Dictionary = {}

func _ready() -> void:
	_refresh_daily_jobs()
	_refresh_employment_market()
	load_game()


func _refresh_employment_market() -> void:
	var first_names := ["Omar","Lina","Sami","Maya","Kareem","Nour","Rami","Dima","Tarek","Salma","Yazan","Hala","Fadi","Rana","Laith","Mira"]
	var last_names := ["Haddad","Khalil","Saleh","Nasser","Mansour","Darwish","Hussein","Abbas","Sabbagh","Khatib","Hamwi","Barakat"]
	var role_pool := ["worker","worker","sales","accountant","manager"]
	employment_market.clear()
	for index in range(role_pool.size()):
		var role_id: String = role_pool[index]
		var role: Dictionary = company_roles[role_id]
		var experience := randi_range(0,5)
		var productivity := clampf(0.88 + float(experience) * 0.035 + randf_range(0.0,0.07),0.88,1.25)
		employment_market.append({
			"applicant_id":"D%d_%d" % [day_number,index],
			"name":first_names[randi_range(0,first_names.size()-1)] + " " + last_names[randi_range(0,last_names.size()-1)],
			"role_id":role_id,
			"experience":experience,
			"productivity":productivity,
			"hire_cost":int(role.hire_cost) + experience * 350,
			"daily_salary":int(role.daily_salary) + experience * 120
		})


func _make_employee_profile(role_id: String, source: Dictionary = {}) -> Dictionary:
	var names := ["Omar Haddad","Lina Khalil","Sami Saleh","Maya Nasser","Kareem Mansour","Nour Darwish","Rami Hussein","Dima Abbas"]
	var experience := int(source.get("experience",randi_range(0,3)))
	return {
		"employee_id":str(source.get("applicant_id","EMP_%d_%d" % [day_number,randi()])),
		"name":str(source.get("name",names[randi_range(0,names.size()-1)])),
		"role_id":role_id,
		"experience":experience,
		"productivity":clampf(float(source.get("productivity",0.9 + float(experience)*0.035)),0.85,1.25),
		"daily_salary":int(source.get("daily_salary",int(company_roles.get(role_id,{}).get("daily_salary",0))))
	}


func _refresh_daily_jobs() -> void:
	daily_jobs = {
		"shop_assistant": {"title":"Shop assistant","employer":"Market Stores","district":"commercial","location":Vector3(-26,0,28),"wage":4300,"duration_minutes":3,"accepted":false,"completed":false},
		"construction": {"title":"Construction labourer","employer":"Urban Works","district":"commercial","location":Vector3(-10,0,28),"wage":6100,"duration_minutes":5,"accepted":false,"completed":false},
		"courier": {"title":"Food and parcel courier","employer":"City Delivery","district":"logistics","location":Vector3(-70,0,-14),"wage":5200,"duration_minutes":4,"accepted":false,"completed":false},
		"farmhand": {"title":"Farm hand","employer":"Green Valley Farm","district":"rural","location":Vector3(105,0,108),"wage":4800,"duration_minutes":4,"accepted":false,"completed":false},
		"waiter": {"title":"Cafe and restaurant waiter","employer":"Central Hospitality","district":"restaurants","location":Vector3(24,0,28),"wage":5600,"duration_minutes":4,"accepted":false,"completed":false},
		"warehouse": {"title":"Warehouse loader","employer":"North Logistics","district":"logistics","location":Vector3(-80,0,-24),"wage":6500,"duration_minutes":5,"accepted":false,"completed":false},
		"campus_assistant": {"title":"Campus assistant","employer":"City University","district":"university","location":Vector3(-60,0,-52),"wage":5900,"duration_minutes":4,"accepted":false,"completed":false},
		"event_staff": {"title":"Event crew member","employer":"Grand Events","district":"entertainment","location":Vector3(60,0,-53),"wage":7200,"duration_minutes":5,"accepted":false,"completed":false},
		"coastal_vendor": {"title":"Coastal market assistant","employer":"Harbour Market","district":"coastal","location":Vector3(30,0,98),"wage":6200,"duration_minutes":4,"accepted":false,"completed":false}
	}

func accept_daily_job(job_id: String) -> bool:
	if daily_job_completed or not accepted_job_id.is_empty() or not daily_jobs.has(job_id):
		return false
	var job: Dictionary = daily_jobs[job_id]
	if bool(job.get("completed", false)) or not is_district_unlocked(str(job.get("district","commercial"))):
		return false
	job.accepted = true
	daily_jobs[job_id] = job
	accepted_job_id = job_id
	_commit_change("Daily job accepted")
	return true

func start_daily_job_work(job_id: String) -> bool:
	if accepted_job_id != job_id or not daily_jobs.has(job_id) or daily_job_completed or job_work_active:
		return false
	if player_energy < JOB_WORK_ENERGY_COST:
		return false
	var job: Dictionary = daily_jobs[job_id]
	job_work_actions_required = clampi(int(ceil(float(job.get("duration_minutes", 3)) / 2.0)), 2, 3)
	job_work_actions_completed = 0
	job_work_active = true
	player_energy -= JOB_WORK_ENERGY_COST
	_commit_change("Work shift started")
	return true

func get_job_work_progress() -> float:
	if job_work_actions_required <= 0:
		return 0.0
	return clampf(float(job_work_actions_completed) / float(job_work_actions_required), 0.0, 1.0)

func perform_daily_job_action(job_id: String) -> bool:
	if not job_work_active or accepted_job_id != job_id or job_work_actions_required <= 0:
		return false
	if job_work_actions_completed >= job_work_actions_required:
		return false
	job_work_actions_completed += 1
	if job_work_actions_completed >= job_work_actions_required:
		return complete_daily_job(job_id)
	_commit_change("Work task completed")
	return true

func complete_daily_job(job_id: String) -> bool:
	if accepted_job_id != job_id or not daily_jobs.has(job_id) or daily_job_completed:
		return false
	var job: Dictionary = daily_jobs[job_id]
	if not bool(job.get("accepted", false)):
		return false
	cash_cents += int(job.wage)
	lifetime_earnings_cents += int(job.wage)
	job.completed = true
	daily_jobs[job_id] = job
	daily_job_completed = true
	accepted_job_id = ""
	job_work_active = false
	job_work_actions_completed = 0
	job_work_actions_required = 0
	_commit_change("Daily work completed")
	return true

func get_daily_housing_cost_cents() -> int:
	for property_id in property_market:
		var home: Dictionary = property_market[property_id]
		if str(home.get("kind","")) == "home" and bool(home.get("owned",false)):
			return 0
	return DAILY_RENT_CENTS

func get_property_daily_maintenance_cents(property_id: String) -> int:
	if not property_market.has(property_id):
		return 0
	var item: Dictionary = property_market[property_id]
	if not bool(item.get("owned",false)):
		return 0
	var base_cost := 50
	match str(item.get("kind","")):
		"shop": base_cost = 180
		"home": base_cost = 120
		"farm": base_cost = 220
		"land": base_cost = 65
	return int(round(float(base_cost) * (1.0 + float(int(item.get("stage",0))) * 0.15)))

func get_property_daily_rental_income_cents(property_id: String) -> int:
	if not property_market.has(property_id):
		return 0
	var item: Dictionary = property_market[property_id]
	if not bool(item.get("owned",false)) or not str(item.get("company_id","")).is_empty():
		return 0
	return int(round(float(item.get("rent",0)) * (1.0 + float(int(item.get("stage",0))) * 0.12)))

func get_total_property_maintenance_cents() -> int:
	var total := 0
	for property_id in property_market:
		total += get_property_daily_maintenance_cents(str(property_id))
	return total

func repay_debt(requested_amount: int) -> bool:
	if requested_amount <= 0 or debt_cents <= 0 or cash_cents <= 0:
		return false
	var payment := mini(requested_amount, mini(cash_cents,debt_cents))
	if payment <= 0:
		return false
	cash_cents -= payment
	debt_cents -= payment
	_commit_change("Debt repayment")
	return true

func get_daily_living_cost_cents() -> int:
	return get_daily_housing_cost_cents() + DAILY_FOOD_CENTS + DAILY_TRANSPORT_CENTS

func advance_day() -> bool:
	if not accepted_job_id.is_empty():
		return false
	_deliver_due_supplier_orders()
	_deliver_due_logistics_transfers()
	var rental_income := 0
	var property_maintenance := get_total_property_maintenance_cents()
	for property_id in property_market:
		rental_income += get_property_daily_rental_income_cents(str(property_id))
	var company_revenue := 0
	var company_expenses := 0
	for company_id in companies:
		var daily_result: Dictionary = _simulate_company_day(str(company_id))
		company_revenue += int(daily_result.get("revenue",0))
		company_expenses += get_company_fixed_expenses_per_day(str(company_id)) + int(daily_result.get("cogs",0))
	var farm_revenue := 0
	var farm_expenses := 0
	for farm_id in farm_assets:
		if not property_market.has(farm_id) or not bool(property_market[farm_id].get("owned",false)):
			continue
		var farm: Dictionary = farm_assets[farm_id]
		var trees := int(farm.get("olive_tree",0)) + int(farm.get("fruit_tree",0))
		var chickens := int(farm.get("chicken",0))
		var goats := int(farm.get("goat",0))
		var cows := int(farm.get("cow",0))
		var sheep := int(farm.get("sheep",0))
		farm_revenue += int(farm.get("olive_tree",0)) * 150 + int(farm.get("fruit_tree",0)) * 190 + chickens * 90 + goats * 260 + cows * 520 + sheep * 310
		farm_expenses += trees * 18 + (chickens + goats + cows + sheep) * 35
	var daily_income := rental_income + company_revenue + farm_revenue
	var daily_operating_expenses := property_maintenance + company_expenses + farm_expenses
	var living_cost := get_daily_living_cost_cents()
	var interest := int(ceil(float(debt_cents) * 0.002)) if debt_cents > 0 else 0
	last_day_income_cents = daily_income
	last_day_expenses_cents = daily_operating_expenses + living_cost + interest
	last_day_net_cents = last_day_income_cents - last_day_expenses_cents
	last_day_breakdown = {"rental_income":rental_income,"company_revenue":company_revenue,"farm_revenue":farm_revenue,"property_maintenance":property_maintenance,"company_expenses":company_expenses,"farm_expenses":farm_expenses,"living_cost":living_cost,"debt_interest":interest,"daily_income":daily_income,"daily_expenses":last_day_expenses_cents,"net":last_day_net_cents}
	var operating_net := daily_income - daily_operating_expenses
	if operating_net >= 0:
		cash_cents += operating_net
		lifetime_earnings_cents += operating_net
	else:
		var loss_paid := mini(cash_cents,-operating_net)
		cash_cents -= loss_paid
		debt_cents += -operating_net - loss_paid
	if interest > 0:
		debt_cents += interest
	var paid_living := mini(cash_cents,living_cost)
	cash_cents -= paid_living
	debt_cents += living_cost - paid_living
	last_living_settlement_day = day_number
	day_number += 1
	daily_job_completed = false
	player_energy = STARTING_ENERGY
	_refresh_daily_jobs()
	_refresh_employment_market()
	for company_id in company_employee_profiles:
		var profiles: Array = company_employee_profiles[company_id]
		for profile_index in range(profiles.size()):
			var profile: Dictionary = profiles[profile_index]
			profile.experience = mini(10,int(profile.get("experience",0)) + 1)
			profile.productivity = minf(1.25,float(profile.get("productivity",1.0)) + 0.015)
			profiles[profile_index] = profile
		company_employee_profiles[company_id] = profiles
	_commit_change("Daily operating accounts and living costs settled")
	return true

func purchase_property(property_id: String) -> bool:
	if not property_market.has(property_id):
		return false
	var item: Dictionary = property_market[property_id]
	if bool(item.get("owned", false)) or not is_district_unlocked(str(item.get("district", "commercial"))) or cash_cents < int(item.price):
		return false
	cash_cents -= int(item.price)
	item.owned = true
	property_market[property_id] = item
	owned_properties[property_id] = true
	_commit_change("Property acquired")
	return true

func sell_property(property_id: String) -> bool:
	if not property_market.has(property_id):
		return false
	var item: Dictionary = property_market[property_id]
	if not bool(item.get("owned", false)) or not str(item.get("company_id", "")).is_empty():
		return false
	if farm_assets.has(property_id) and not farm_assets[property_id].is_empty():
		return false
	var resale := int(float(item.price) * (0.82 + float(item.stage) * 0.04))
	cash_cents += resale
	item.owned = false
	item.stage = 0
	item.rent = 0
	property_market[property_id] = item
	owned_properties.erase(property_id)
	_commit_change("Property sold")
	return true

func set_property_rent(property_id: String, daily_rent_cents: int) -> bool:
	if not property_market.has(property_id) or daily_rent_cents < 0:
		return false
	var item: Dictionary = property_market[property_id]
	if not bool(item.get("owned", false)) or str(item.kind) == "land" or not str(item.get("company_id","")).is_empty():
		return false
	item.rent = daily_rent_cents
	property_market[property_id] = item
	_commit_change("Rental price updated")
	return true

func develop_land(property_id: String) -> bool:
	if not property_market.has(property_id):
		return false
	var item: Dictionary = property_market[property_id]
	if not bool(item.get("owned", false)) or str(item.kind) != "land" or int(item.stage) >= 3:
		return false
	var stage_costs := [0, 35000, 80000, 145000]
	var next_stage := int(item.stage) + 1
	var cost: int = stage_costs[next_stage]
	if cash_cents < cost:
		return false
	cash_cents -= cost
	item.stage = next_stage
	property_market[property_id] = item
	_commit_change("Construction stage completed")
	return true

func renovate_property(property_id: String) -> bool:
	if not property_market.has(property_id):
		return false
	var item: Dictionary = property_market[property_id]
	if not bool(item.get("owned",false)) or str(item.get("kind","")) in ["land","farm"] or int(item.get("stage",0)) >= 3:
		return false
	var next_stage := int(item.get("stage",0)) + 1
	var cost := int(round(float(item.price) * (0.10 + float(next_stage - 1) * 0.07)))
	if cash_cents < cost:
		return false
	cash_cents -= cost
	item.stage = next_stage
	property_market[property_id] = item
	_commit_change("Property renovation completed")
	return true

func _default_company_operations(activity: String) -> Dictionary:
	var profiles := {
		"retail":{"unit_price":900,"unit_cost":480,"base_demand":8,"inventory":24},
		"cafe":{"unit_price":650,"unit_cost":300,"base_demand":13,"inventory":32},
		"restaurant":{"unit_price":1400,"unit_cost":650,"base_demand":9,"inventory":24},
		"services":{"unit_price":1100,"unit_cost":200,"base_demand":7,"inventory":20},
		"logistics":{"unit_price":1800,"unit_cost":900,"base_demand":6,"inventory":18},
		"workshop":{"unit_price":1600,"unit_cost":800,"base_demand":7,"inventory":20}
	}
	var profile: Dictionary = profiles.get(activity,profiles.retail).duplicate(true)
	profile.merge({
		"last_units_sold":0,
		"last_revenue":0,
		"last_cogs":0,
		"stockouts":0,
		"reputation":50,
		"last_demand":0
	},true)
	return profile


func get_company_operations(company_id: String) -> Dictionary:
	return company_operations.get(company_id,{}).duplicate(true)


func get_company_daily_demand(company_id: String) -> int:
	if not companies.has(company_id):
		return 0
	var company: Dictionary = companies[company_id]
	var ops: Dictionary = company_operations.get(company_id,_default_company_operations(str(company.get("activity","retail"))))
	var company_branch_data: Dictionary = company_branches.get(company_id,{})
	var branch_count := maxi(1,company_branch_data.size())
	var base_demand := int(round(float(int(ops.get("base_demand",8)) * int(company.get("level",1))) * (1.0 + float(branch_count - 1) * 0.45)))
	var roster: Array = company_staff.get(company_id,[])
	var demand_bonus := 0.0
	for role_id in roster:
		if str(role_id) == "sales":
			demand_bonus += 0.22
		elif str(role_id) == "manager":
			demand_bonus += 0.08
	var profiles: Array = company_employee_profiles.get(company_id,[])
	var productivity := 1.0
	if not profiles.is_empty():
		var total := 0.0
		for profile in profiles:
			total += float(profile.get("productivity",1.0))
		productivity = total / float(profiles.size())
	var demand_cycle := 0.92 + float((day_number * 7 + company_id.length() * 3) % 17) / 100.0
	var reputation_factor := 0.75 + float(int(ops.get("reputation",50))) / 200.0
	var raw_demand := float(base_demand) * (1.0 + demand_bonus) * clampf(productivity,0.85,1.25) * demand_cycle * reputation_factor
	var service_capacity := 8 + roster.size() * 4 + int(company.get("level",1)) * 3
	return mini(service_capacity,maxi(1,int(round(raw_demand))))


func get_company_units_available_for_sale(company_id: String) -> int:
	if not companies.has(company_id):
		return 0
	var ops: Dictionary = company_operations.get(company_id,{})
	var retail_inventory := 0
	for branch in company_branches.get(company_id,{}).values():
		retail_inventory += int(branch.get("inventory",0))
	return mini(retail_inventory,get_company_daily_demand(company_id))


func get_company_revenue_per_day(company_id: String) -> int:
	if not companies.has(company_id):
		return 0
	var ops: Dictionary = company_operations.get(company_id,{})
	return get_company_units_available_for_sale(company_id) * int(ops.get("unit_price",0))


func get_company_cost_of_goods_per_day(company_id: String) -> int:
	if not companies.has(company_id):
		return 0
	var ops: Dictionary = company_operations.get(company_id,{})
	return get_company_units_available_for_sale(company_id) * int(ops.get("unit_cost",0))


func restock_company(company_id: String, units: int = 20) -> bool:
	if not companies.has(company_id) or units <= 0 or units > 100:
		return false
	var ops: Dictionary = company_operations.get(company_id,{})
	if ops.is_empty():
		return false
	var main_branch_id := _get_company_main_branch_id(company_id)
	var main_branch: Dictionary = company_branches.get(company_id,{}).get(main_branch_id,{})
	var current_stock := int(main_branch.get("inventory",0))
	var capacity := int(main_branch.get("capacity",0))
	var committed_stock := current_stock + get_company_pending_supply_units(company_id)
	if committed_stock + units > capacity:
		return false
	var supply_cost := units * int(ops.get("unit_cost",0))
	if cash_cents < supply_cost:
		return false
	cash_cents -= supply_cost
	var branches: Dictionary = company_branches.get(company_id,{})
	main_branch["inventory"] = int(main_branch.get("inventory",0)) + units
	branches[main_branch_id] = main_branch
	company_branches[company_id] = branches
	ops.inventory = _get_company_total_inventory(company_id)
	company_operations[company_id] = ops
	_commit_change("Company inventory replenished")
	return true



func get_supplier_offers(company_id: String) -> Array[Dictionary]:
	if not companies.has(company_id):
		return []
	var ops: Dictionary = company_operations.get(company_id,{})
	if ops.is_empty():
		return []
	var base_cost := int(ops.get("unit_cost",0))
	var offers: Array[Dictionary] = []
	var definitions := [
		{"id":"local_supplier","name":"Local Distributor","multiplier":1.12,"lead_days":1,"minimum":10,"reliability":98},
		{"id":"regional_supplier","name":"Regional Wholesale","multiplier":1.0,"lead_days":2,"minimum":20,"reliability":95},
		{"id":"bulk_supplier","name":"Bulk Trade Group","multiplier":0.88,"lead_days":3,"minimum":40,"reliability":92}
	]
	for definition in definitions:
		var offer: Dictionary = definition.duplicate(true)
		offer["unit_price"] = maxi(1,int(round(float(base_cost) * float(offer.multiplier))))
		offer["total_minimum_cost"] = int(offer.unit_price) * int(offer.minimum)
		offers.append(offer)
	return offers


func get_company_pending_supply_units(company_id: String) -> int:
	var total := 0
	for order in supplier_orders:
		if str(order.get("company_id","")) == company_id and str(order.get("status","pending")) == "pending":
			total += int(order.get("units",0))
	return total


func place_supplier_order(company_id: String, supplier_id: String, units: int) -> bool:
	if not companies.has(company_id) or units <= 0 or units > 200:
		return false
	var selected: Dictionary = {}
	for offer in get_supplier_offers(company_id):
		if str(offer.get("id","")) == supplier_id:
			selected = offer
			break
	if selected.is_empty() or units < int(selected.minimum):
		return false
	var ops: Dictionary = company_operations.get(company_id,{})
	if ops.is_empty():
		return false
	var main_branch_id := _get_company_main_branch_id(company_id)
	var main_branch: Dictionary = company_branches.get(company_id,{}).get(main_branch_id,{})
	var capacity := int(main_branch.get("capacity",100 + int(companies[company_id].get("level",1))*50))
	var committed_stock := int(main_branch.get("inventory",0)) + get_company_pending_supply_units(company_id)
	if committed_stock + units > capacity:
		return false
	var total_cost := units * int(selected.unit_price)
	if cash_cents < total_cost:
		return false
	cash_cents -= total_cost
	supplier_orders.append({
		"order_id":"PO_%s_%d_%d" % [company_id,day_number,supplier_orders.size()+1],
		"company_id":company_id,
		"supplier_id":supplier_id,
		"units":units,
		"unit_price":int(selected.unit_price),
		"total_cost":total_cost,
		"ordered_day":day_number,
		"delivery_day":day_number + int(selected.lead_days),
		"status":"pending"
	})
	_commit_change("Supplier purchase order placed")
	return true


func _deliver_due_supplier_orders() -> void:
	var delivered_any := false
	for index in range(supplier_orders.size()):
		var order: Dictionary = supplier_orders[index]
		if str(order.get("status","pending")) != "pending" or int(order.get("delivery_day",day_number+1)) > day_number:
			continue
		var company_id := str(order.get("company_id",""))
		if not companies.has(company_id) or not company_operations.has(company_id):
			order["status"] = "cancelled"
			supplier_orders[index] = order
			continue
		var ops: Dictionary = company_operations[company_id]
		var branches: Dictionary = company_branches.get(company_id,{})
		var main_branch_id := _get_company_main_branch_id(company_id)
		var main_branch: Dictionary = branches.get(main_branch_id,{})
		var capacity := int(main_branch.get("capacity",100 + int(companies[company_id].get("level",1))*50))
		var deliverable := mini(int(order.get("units",0)),maxi(0,capacity-int(main_branch.get("inventory",0))))
		main_branch["inventory"] = int(main_branch.get("inventory",0)) + deliverable
		branches[main_branch_id] = main_branch
		company_branches[company_id] = branches
		ops["inventory"] = _get_company_total_inventory(company_id)
		company_operations[company_id] = ops
		order["delivered_units"] = deliverable
		order["status"] = "delivered" if deliverable == int(order.get("units",0)) else "partially_delivered"
		supplier_orders[index] = order
		delivered_any = true
	if delivered_any:
		state_changed.emit()


func _simulate_company_day(company_id: String) -> Dictionary:
	var ops: Dictionary = company_operations.get(company_id,{})
	if ops.is_empty():
		return {"revenue":0,"cogs":0}
	var demand := get_company_daily_demand(company_id)
	var branches: Dictionary = company_branches.get(company_id,{})
	var branch_ids: Array = branches.keys()
	var total_sold := 0
	var revenue := 0
	var cogs := 0
	for branch_index in range(branch_ids.size()):
		var branch_id := str(branch_ids[branch_index])
		var branch: Dictionary = branches[branch_id]
		var branch_demand := int(ceil(float(demand) / float(maxi(1,branch_ids.size()))))
		var branch_sold := mini(int(branch.get("inventory",0)),branch_demand)
		branch["inventory"] = maxi(0,int(branch.get("inventory",0)) - branch_sold)
		branch["last_units_sold"] = branch_sold
		branch["last_revenue"] = branch_sold * int(ops.get("unit_price",0))
		branch["last_demand"] = branch_demand
		if branch_sold < branch_demand:
			branch["stockouts"] = int(branch.get("stockouts",0)) + 1
			branch["reputation"] = maxi(10,int(branch.get("reputation",50)) - 2)
		else:
			branch["reputation"] = mini(100,int(branch.get("reputation",50)) + 1)
		total_sold += branch_sold
		revenue += branch_sold * int(ops.get("unit_price",0))
		cogs += branch_sold * int(ops.get("unit_cost",0))
		branches[branch_id] = branch
	company_branches[company_id] = branches
	var sold := total_sold
	ops.inventory = _get_company_total_inventory(company_id)
	ops.last_units_sold = sold
	ops.last_revenue = revenue
	ops.last_cogs = cogs
	ops.last_demand = demand
	if sold < demand:
		ops.stockouts = int(ops.get("stockouts",0)) + 1
		ops.reputation = maxi(10,int(ops.get("reputation",50)) - 2)
	else:
		ops.reputation = mini(100,int(ops.get("reputation",50)) + 1)
	company_operations[company_id] = ops
	return {"revenue":revenue,"cogs":cogs}


func establish_company(property_id: String, company_name: String, brand_name: String, activity: String) -> bool:
	if not property_market.has(property_id) or company_name.strip_edges().is_empty() or brand_name.strip_edges().is_empty():
		return false
	var item: Dictionary = property_market[property_id]
	if not bool(item.get("owned", false)) or not str(item.get("company_id", "")).is_empty():
		return false
	if str(item.kind) not in ["shop", "land"] or cash_cents < 12000:
		return false
	if str(item.kind) == "land" and int(item.stage) < 2:
		return false
	var activity_rates := {"retail":[7200,2800],"cafe":[8500,3900],"restaurant":[11500,6200],"services":[6800,2100],"logistics":[9800,4700],"workshop":[9000,5200]}
	if not activity_rates.has(activity):
		return false
	cash_cents -= 12000
	var company_id := "company_%d" % (companies.size() + 1)
	companies[company_id] = {"name":company_name.strip_edges(),"brand":brand_name.strip_edges(),"activity":activity,"property_id":property_id,"employees":0,"level":1,"revenue_per_day":int(activity_rates[activity][0]),"expenses_per_day":int(activity_rates[activity][1])}
	company_staff[company_id] = []
	company_operations[company_id] = _default_company_operations(activity)
	var initial_ops: Dictionary = company_operations[company_id]
	company_branches[company_id] = {"branch_1":{"branch_id":"branch_1","name":"Main Branch","district":str(item.get("district","commercial")),"inventory":int(initial_ops.get("inventory",0)),"capacity":100 + 50,"reputation":50,"daily_expense":0,"main":true,"last_units_sold":0,"last_revenue":0,"last_demand":0,"stockouts":0}}
	company_warehouses[company_id] = {}
	item.company_id = company_id
	property_market[property_id] = item
	_commit_change("Company established")
	return true



func _get_company_main_branch_id(company_id: String) -> String:
	var branches: Dictionary = company_branches.get(company_id,{})
	for branch_id in branches:
		if bool(branches[branch_id].get("main",false)):
			return str(branch_id)
	return str(branches.keys()[0]) if not branches.is_empty() else ""


func _get_company_total_inventory(company_id: String) -> int:
	var total := 0
	for branch in company_branches.get(company_id,{}).values():
		total += int(branch.get("inventory",0))
	for warehouse in company_warehouses.get(company_id,{}).values():
		total += int(warehouse.get("inventory",0))
	return total


func get_company_inventory_capacity(company_id: String) -> int:
	if not companies.has(company_id):
		return 0
	var total := 0
	for branch in company_branches.get(company_id,{}).values():
		total += int(branch.get("capacity",0))
	for warehouse in company_warehouses.get(company_id,{}).values():
		total += int(warehouse.get("capacity",0))
	return total


func get_company_branches(company_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for branch in company_branches.get(company_id,{}).values():
		result.append(branch.duplicate(true))
	return result


func get_company_warehouses(company_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for warehouse in company_warehouses.get(company_id,{}).values():
		result.append(warehouse.duplicate(true))
	return result


func create_company_branch(company_id: String, branch_name: String, district: String = "commercial") -> bool:
	if not companies.has(company_id) or branch_name.strip_edges().is_empty() or not is_district_unlocked(district):
		return false
	var branches: Dictionary = company_branches.get(company_id,{})
	if branches.size() >= 8 or cash_cents < 45000:
		return false
	cash_cents -= 45000
	var next_index := branches.size() + 1
	var branch_id := "branch_%d" % next_index
	branches[branch_id] = {"branch_id":branch_id,"name":branch_name.strip_edges(),"district":district,"inventory":0,"capacity":100,"reputation":50,"daily_expense":650,"main":false,"last_units_sold":0,"last_revenue":0,"last_demand":0,"stockouts":0}
	company_branches[company_id] = branches
	_commit_change("Company branch opened")
	return true


func purchase_company_warehouse(company_id: String, warehouse_name: String = "Central Warehouse") -> bool:
	if not companies.has(company_id) or warehouse_name.strip_edges().is_empty():
		return false
	var warehouses: Dictionary = company_warehouses.get(company_id,{})
	if warehouses.size() >= 5 or cash_cents < 80000:
		return false
	cash_cents -= 80000
	var warehouse_id := "warehouse_%d" % (warehouses.size() + 1)
	warehouses[warehouse_id] = {"warehouse_id":warehouse_id,"name":warehouse_name.strip_edges(),"inventory":0,"capacity":300,"daily_maintenance":400}
	company_warehouses[company_id] = warehouses
	_commit_change("Company warehouse acquired")
	return true


func _get_logistics_node(company_id: String, node_id: String) -> Dictionary:
	var branches: Dictionary = company_branches.get(company_id,{})
	if branches.has(node_id):
		var branch_result: Dictionary = branches[node_id].duplicate(true)
		branch_result["node_type"] = "branch"
		return branch_result
	var warehouses: Dictionary = company_warehouses.get(company_id,{})
	if warehouses.has(node_id):
		var warehouse_result: Dictionary = warehouses[node_id].duplicate(true)
		warehouse_result["node_type"] = "warehouse"
		return warehouse_result
	return {}


func _set_logistics_node_inventory(company_id: String, node_id: String, new_inventory: int) -> bool:
	var branches: Dictionary = company_branches.get(company_id,{})
	if branches.has(node_id):
		var branch_item: Dictionary = branches[node_id]
		branch_item["inventory"] = new_inventory
		branches[node_id] = branch_item
		company_branches[company_id] = branches
		return true
	var warehouses: Dictionary = company_warehouses.get(company_id,{})
	if warehouses.has(node_id):
		var warehouse_item: Dictionary = warehouses[node_id]
		warehouse_item["inventory"] = new_inventory
		warehouses[node_id] = warehouse_item
		company_warehouses[company_id] = warehouses
		return true
	return false


func get_pending_transfer_units(company_id: String, node_id: String) -> int:
	var total := 0
	for transfer in logistics_transfers:
		if str(transfer.get("company_id","")) == company_id and str(transfer.get("to_node_id","")) == node_id and str(transfer.get("status","pending")) == "pending":
			total += int(transfer.get("units",0))
	return total


func place_inventory_transfer(company_id: String, from_node_id: String, to_node_id: String, units: int) -> bool:
	if not companies.has(company_id) or units <= 0 or units > 500 or from_node_id == to_node_id:
		return false
	var source := _get_logistics_node(company_id,from_node_id)
	var destination := _get_logistics_node(company_id,to_node_id)
	if source.is_empty() or destination.is_empty() or int(source.get("inventory",0)) < units:
		return false
	var destination_capacity := int(destination.get("capacity",0))
	var committed := int(destination.get("inventory",0)) + get_pending_transfer_units(company_id,to_node_id)
	if committed + units > destination_capacity:
		return false
	var transport_fee := units * 12
	if cash_cents < transport_fee:
		return false
	# Source deduction, destination reservation and payment are committed together.
	_set_logistics_node_inventory(company_id,from_node_id,int(source.get("inventory",0))-units)
	cash_cents -= transport_fee
	logistics_transfers.append({"transfer_id":"TR_%s_%d_%d" % [company_id,day_number,logistics_transfers.size()+1],"company_id":company_id,"from_node_id":from_node_id,"to_node_id":to_node_id,"units":units,"transport_fee":transport_fee,"ordered_day":day_number,"delivery_day":day_number+1,"status":"pending"})
	var ops: Dictionary = company_operations.get(company_id,{})
	if not ops.is_empty():
		ops["inventory"] = _get_company_total_inventory(company_id)
		company_operations[company_id] = ops
	_commit_change("Inventory transfer dispatched")
	return true


func _deliver_due_logistics_transfers() -> void:
	var changed := false
	for index in range(logistics_transfers.size()):
		var transfer: Dictionary = logistics_transfers[index]
		if str(transfer.get("status","pending")) != "pending" or int(transfer.get("delivery_day",day_number+1)) > day_number:
			continue
		var company_id := str(transfer.get("company_id",""))
		var destination_id := str(transfer.get("to_node_id",""))
		var destination := _get_logistics_node(company_id,destination_id)
		if destination.is_empty():
			transfer["status"] = "cancelled"
		else:
			var deliverable := mini(int(transfer.get("units",0)),maxi(0,int(destination.get("capacity",0))-int(destination.get("inventory",0))))
			_set_logistics_node_inventory(company_id,destination_id,int(destination.get("inventory",0))+deliverable)
			transfer["delivered_units"] = deliverable
			transfer["status"] = "delivered" if deliverable == int(transfer.get("units",0)) else "partially_delivered"
		logistics_transfers[index] = transfer
		changed = true
	if changed:
		for company_id in companies:
			var ops: Dictionary = company_operations.get(company_id,{})
			if not ops.is_empty():
				ops["inventory"] = _get_company_total_inventory(str(company_id))
				company_operations[company_id] = ops
		state_changed.emit()


func get_company_payroll_per_day(company_id: String) -> int:
	var total := 0
	var profiles: Array = company_employee_profiles.get(company_id,[])
	for index in range(profiles.size()):
		var profile: Dictionary = profiles[index]
		var role_id := str(profile.get("role_id",company_staff.get(company_id,[])[index] if index < company_staff.get(company_id,[]).size() else "worker"))
		total += int(profile.get("daily_salary",company_roles.get(role_id,{}).get("daily_salary",0)))
	return total

func get_company_fixed_expenses_per_day(company_id: String) -> int:
	if not companies.has(company_id):
		return 0
	var company: Dictionary = companies[company_id]
	var reduction := 0.0
	for role_id in company_staff.get(company_id,[]):
		reduction += float(company_roles.get(str(role_id),{}).get("expense_reduction",0.0))
	var base := int(round(float(company.get("expenses_per_day",0)) * float(company.get("level",1)) * (1.0 - minf(reduction,0.4))))
	var branch_expenses := 0
	for branch in company_branches.get(company_id,{}).values():
		branch_expenses += int(branch.get("daily_expense",0))
	var warehouse_expenses := 0
	for warehouse in company_warehouses.get(company_id,{}).values():
		warehouse_expenses += int(warehouse.get("daily_maintenance",0))
	return base + get_company_payroll_per_day(company_id) + branch_expenses + warehouse_expenses


func get_company_expenses_per_day(company_id: String) -> int:
	return get_company_fixed_expenses_per_day(company_id) + get_company_cost_of_goods_per_day(company_id)

func get_company_profit_per_day(company_id: String) -> int:
	return get_company_revenue_per_day(company_id) - get_company_expenses_per_day(company_id)

func hire_company_employee(company_id: String, role_id: String = "worker") -> bool:
	if not companies.has(company_id) or not company_roles.has(role_id):
		return false
	var role: Dictionary = company_roles[role_id]
	if cash_cents < int(role.hire_cost):
		return false
	var roster: Array = company_staff.get(company_id,[])
	if role_id == "manager" and roster.has("manager"):
		return false
	cash_cents -= int(role.hire_cost)
	roster.append(role_id)
	company_staff[company_id] = roster
	var profiles: Array = company_employee_profiles.get(company_id,[])
	profiles.append(_make_employee_profile(role_id,{"daily_salary":int(role.daily_salary)}))
	company_employee_profiles[company_id] = profiles
	var company: Dictionary = companies[company_id]
	company.employees = roster.size()
	companies[company_id] = company
	_commit_change("Company employee hired: " + role_id)
	return true


func hire_company_applicant(company_id: String, applicant_id: String) -> bool:
	if not companies.has(company_id) or applicant_id.is_empty():
		return false
	var applicant_index := -1
	for index in range(employment_market.size()):
		if str(employment_market[index].get("applicant_id","")) == applicant_id:
			applicant_index = index
			break
	if applicant_index < 0:
		return false
	var applicant: Dictionary = employment_market[applicant_index]
	var role_id := str(applicant.get("role_id","worker"))
	if not company_roles.has(role_id) or cash_cents < int(applicant.get("hire_cost",0)):
		return false
	var roster: Array = company_staff.get(company_id,[])
	if role_id == "manager" and roster.has("manager"):
		return false
	cash_cents -= int(applicant.hire_cost)
	roster.append(role_id)
	company_staff[company_id] = roster
	var profiles: Array = company_employee_profiles.get(company_id,[])
	profiles.append(_make_employee_profile(role_id,applicant))
	company_employee_profiles[company_id] = profiles
	employment_market.remove_at(applicant_index)
	var company: Dictionary = companies[company_id]
	company.employees = roster.size()
	companies[company_id] = company
	_commit_change("Applicant hired: " + applicant_id)
	return true

func fire_company_employee(company_id: String, employee_index: int) -> bool:
	if not companies.has(company_id):
		return false
	var roster: Array = company_staff.get(company_id,[])
	if employee_index < 0 or employee_index >= roster.size():
		return false
	roster.remove_at(employee_index)
	company_staff[company_id] = roster
	var profiles: Array = company_employee_profiles.get(company_id,[])
	if employee_index < profiles.size():
		profiles.remove_at(employee_index)
	company_employee_profiles[company_id] = profiles
	var company: Dictionary = companies[company_id]
	company.employees = roster.size()
	companies[company_id] = company
	_commit_change("Company employee dismissed")
	return true

func upgrade_company(company_id: String) -> bool:
	if not companies.has(company_id):
		return false
	var company: Dictionary = companies[company_id]
	var level := int(company.get("level",1))
	var cost := int(round(15000.0 * pow(float(level),1.55)))
	if cash_cents < cost:
		return false
	cash_cents -= cost
	company.level = level + 1
	companies[company_id] = company
	_commit_change("Company upgraded")
	return true

func buy_farm_asset(property_id: String, asset_type: String, quantity: int = 1) -> bool:
	if not property_market.has(property_id) or quantity <= 0 or asset_type not in ["olive_tree","fruit_tree","chicken","goat","cow","sheep"]:
		return false
	var property: Dictionary = property_market[property_id]
	if not bool(property.get("owned", false)) or str(property.kind) != "farm":
		return false
	var unit_prices := {"olive_tree":1800,"fruit_tree":2200,"chicken":900,"goat":6500,"cow":18000,"sheep":7200}
	var total_cost := int(unit_prices[asset_type]) * quantity
	if cash_cents < total_cost:
		return false
	cash_cents -= total_cost
	if not farm_assets.has(property_id):
		farm_assets[property_id] = {}
	var assets: Dictionary = farm_assets[property_id]
	assets[asset_type] = int(assets.get(asset_type, 0)) + quantity
	farm_assets[property_id] = assets
	_commit_change("Farm asset purchased")
	return true

func get_net_worth_cents() -> int:
	var total := cash_cents - debt_cents
	for property_id in property_market:
		var property: Dictionary = property_market[property_id]
		if bool(property.get("owned", false)):
			var stage_values := [0,35000,115000,260000]
			var stage := clampi(int(property.get("stage",0)),0,3)
			total += int(property.price) + int(float(stage_values[stage]) * 0.7)
	for company_id in companies:
		var company: Dictionary = companies[company_id]
		var daily_profit := get_company_profit_per_day(str(company_id))
		total += maxi(0,daily_profit) * 90
	for farm_id in farm_assets:
		var assets: Dictionary = farm_assets[farm_id]
		var farm_values := {"olive_tree":1800,"fruit_tree":2200,"chicken":900,"goat":6500,"cow":18000,"sheep":7200}
		for asset_type in assets:
			total += int(assets[asset_type]) * int(farm_values.get(asset_type,0))
	for business_id in businesses:
		var business: Dictionary = businesses[business_id]
		if bool(business.get("owned", false)):
			total += int(business.cost)
	return total

func _process(delta: float) -> void:
	var profit_per_second := float(get_total_profit_per_minute()) / 60.0
	if not is_zero_approx(profit_per_second):
		income_fractional += profit_per_second * delta
		var earned := int(floor(income_fractional)) if income_fractional >= 0.0 else int(ceil(income_fractional))
		if earned != 0:
			income_fractional -= float(earned)
			cash_cents = maxi(0, cash_cents + earned)
			if earned > 0:
				lifetime_earnings_cents += earned
	ui_accumulator += delta
	if ui_accumulator >= 1.0:
		ui_accumulator = 0.0
		_check_missions()
		state_changed.emit()
	save_accumulator += delta
	if save_accumulator >= SAVE_INTERVAL:
		save_accumulator = 0.0
		save_game()

func get_total_profit_per_minute() -> int:
	var total := get_total_revenue_per_minute() - get_total_expenses_per_minute()
	for investment_id in investments:
		var investment: Dictionary = investments[investment_id]
		total += int(float(investment.price) * int(investment.shares) * float(investment.dividend_rate))
	return total

func get_business_profit_per_minute(business_id: String) -> int:
	return get_business_revenue_per_minute(business_id) - get_business_expenses_per_minute(business_id)

func get_business_revenue_per_minute(business_id: String) -> int:
	if not businesses.has(business_id):
		return 0
	var business: Dictionary = businesses[business_id]
	if not business.owned:
		return 0
	var bonus := 0.12 if business.manager else 0.0
	for role_id in employees_by_business.get(business_id, []):
		var role: Dictionary = employee_roles.get(role_id, {})
		bonus += float(role.get("revenue_bonus", 0.0))
	return int(float(business.revenue) * int(business.level) * (1.0 + bonus))

func get_business_expenses_per_minute(business_id: String) -> int:
	if not businesses.has(business_id):
		return 0
	var business: Dictionary = businesses[business_id]
	if not business.owned:
		return 0
	var reduction := 0.0
	var salaries := int(employee_roles.get("manager", {}).get("salary", 0)) if bool(business.manager) else 0
	for role_id in employees_by_business.get(business_id, []):
		var role: Dictionary = employee_roles.get(role_id, {})
		reduction += float(role.get("expense_reduction", 0.0))
		salaries += int(role.get("salary", 0))
	return int(float(int(business.expense) * int(business.level)) * (1.0 - minf(reduction, 0.4))) + salaries

func get_total_revenue_per_minute() -> int:
	var total := 0
	for business_id in businesses:
		total += get_business_revenue_per_minute(str(business_id))
	return total

func get_total_expenses_per_minute() -> int:
	var total := 0
	for business_id in businesses:
		total += get_business_expenses_per_minute(str(business_id))
	return total

func get_owned_business_count() -> int:
	var total := 0
	for business_id in businesses:
		if businesses[business_id].owned:
			total += 1
	return total

func get_employee_count() -> int:
	var total := 0
	for business_id in employees_by_business:
		total += employees_by_business[business_id].size()
	return total

func purchase_business(business_id: String) -> bool:
	if not businesses.has(business_id):
		return false
	var b: Dictionary = businesses[business_id]
	if b.owned or not is_district_unlocked(str(b.district)) or cash_cents < int(b.cost):
		return false
	cash_cents -= int(b.cost)
	b.owned = true
	businesses[business_id] = b
	total_businesses_bought += 1
	_check_missions()
	_commit_change("Acquired " + str(b.name))
	return true

func upgrade_business(business_id: String) -> bool:
	if not businesses.has(business_id):
		return false
	var b: Dictionary = businesses[business_id]
	if not b.owned:
		return false
	var price := get_upgrade_cost(business_id)
	if cash_cents < price:
		return false
	cash_cents -= price
	b.level = int(b.level) + 1
	businesses[business_id] = b
	total_upgrades += 1
	player_level = maxi(player_level, 1 + int(total_upgrades / 3))
	_check_missions()
	_commit_change("Upgraded " + str(b.name))
	return true

func get_upgrade_cost(business_id: String) -> int:
	if not businesses.has(business_id):
		return 0
	var b: Dictionary = businesses[business_id]
	return int(float(b.cost if int(b.cost) > 0 else 50000) * (0.65 + float(b.level) * 0.48))

func hire_employee(business_id: String, role_id: String) -> bool:
	if not businesses.has(business_id) or not employee_roles.has(role_id):
		return false
	var b: Dictionary = businesses[business_id]
	var role: Dictionary = employee_roles[role_id]
	if not b.owned or cash_cents < int(role.hire_cost):
		return false
	cash_cents -= int(role.hire_cost)
	var list: Array = employees_by_business.get(business_id, [])
	list.append(role_id)
	employees_by_business[business_id] = list
	b.employees = list.size()
	businesses[business_id] = b
	_check_missions()
	_commit_change("Hired " + str(role.name))
	return true

func hire_manager(business_id: String) -> bool:
	if not businesses.has(business_id):
		return false
	var b: Dictionary = businesses[business_id]
	if not b.owned or b.manager or cash_cents < 180000:
		return false
	cash_cents -= 180000
	b.manager = true
	businesses[business_id] = b
	_commit_change("Manager appointed")
	return true

func fire_employee(business_id: String, employee_index: int) -> bool:
	if not businesses.has(business_id) or not bool(businesses[business_id].owned):
		return false
	var list: Array = employees_by_business.get(business_id, [])
	if employee_index < 0 or employee_index >= list.size():
		return false
	list.remove_at(employee_index)
	employees_by_business[business_id] = list
	var business: Dictionary = businesses[business_id]
	business.employees = list.size()
	businesses[business_id] = business
	_commit_change("Employee dismissed")
	return true

func fire_manager(business_id: String) -> bool:
	if not businesses.has(business_id):
		return false
	var business: Dictionary = businesses[business_id]
	if not bool(business.owned) or not bool(business.manager):
		return false
	business.manager = false
	businesses[business_id] = business
	_commit_change("Manager dismissed")
	return true

func unlock_district(district_id: String) -> bool:
	if not districts.has(district_id):
		return false
	var d: Dictionary = districts[district_id]
	if d.unlocked or cash_cents < int(d.cost):
		return false
	d.unlocked = true
	districts[district_id] = d
	_commit_change("Unlocked " + str(d.name))
	return true

func is_district_unlocked(district_id: String) -> bool:
	return districts.has(district_id) and bool(districts[district_id].unlocked)

func buy_investment(investment_id: String, shares: int = 1) -> bool:
	if not investments.has(investment_id) or shares <= 0:
		return false
	var item: Dictionary = investments[investment_id]
	var cost := int(item.price) * shares
	if cash_cents < cost:
		return false
	cash_cents -= cost
	item.shares = int(item.shares) + shares
	investments[investment_id] = item
	_commit_change("Investment purchased")
	return true

func claim_mission(mission_id: String) -> bool:
	if not missions.has(mission_id):
		return false
	var mission: Dictionary = missions[mission_id]
	if mission.completed or not _mission_condition(mission_id):
		return false
	mission.completed = true
	missions[mission_id] = mission
	cash_cents += int(mission.reward)
	mission_claimed[mission_id] = true
	mission_ready_notified.erase(mission_id)
	_commit_change("Mission reward claimed")
	return true

func _mission_condition(mission_id: String) -> bool:
	match mission_id:
		"first_purchase": return total_businesses_bought >= 1
		"three_upgrades": return total_upgrades >= 3
		"five_employees": return get_employee_count() >= 5
		"millionaire": return cash_cents >= 100000000
		"five_businesses": return get_owned_business_count() >= 5
		"district_pioneer":
			var unlocked_count := 0
			for district_id in districts:
				if districts[district_id].unlocked:
					unlocked_count += 1
			return unlocked_count >= 3
		"major_investor":
			var total_shares := 0
			for investment_id in investments:
				total_shares += int(investments[investment_id].shares)
			return total_shares >= 5
	return false

func _check_missions() -> void:
	for mission_id in missions:
		var mission: Dictionary = missions[mission_id]
		if not bool(mission.get("completed", false)) and _mission_condition(str(mission_id)) and not bool(mission_ready_notified.get(mission_id, false)):
			mission_ready_notified[mission_id] = true
			notification_requested.emit("Mission ready: " + str(mission.title))

func format_money(cents: int, currency: String = "") -> String:
	var code := selected_currency if currency.is_empty() else currency
	var amount := float(cents) / 100.0
	if code == "EUR":
		amount *= EUR_RATE
	return ("€" if code == "EUR" else "$") + _compact_number(amount)

func _compact_number(value: float) -> String:
	if absf(value) >= 1000000000.0:
		return "%.2fB" % (value / 1000000000.0)
	if absf(value) >= 1000000.0:
		return "%.2fM" % (value / 1000000.0)
	if absf(value) >= 1000.0:
		return "%.1fK" % (value / 1000.0)
	return "%.2f" % value

func set_graphics_quality(quality: String) -> void:
	if quality in ["low","balanced","high"]:
		graphics_quality = quality
		save_game()
		state_changed.emit()

func set_control_sensitivity(value: float) -> void:
	control_sensitivity = clampf(value,0.0015,0.007)
	save_game()
	state_changed.emit()

func set_walk_speed(value: float) -> void:
	walk_speed_setting = clampf(value,3.0,8.0)
	sprint_speed_setting = clampf(walk_speed_setting * 1.5,4.5,12.0)
	save_game()
	state_changed.emit()

func set_touch_controls_enabled(enabled: bool) -> void:
	touch_controls_enabled = enabled
	save_game()
	state_changed.emit()

func set_currency(code: String) -> void:
	if code in ["USD", "EUR"]:
		selected_currency = code
		state_changed.emit()

func set_language(code: String) -> void:
	if code in ["ar", "en"] and language != code:
		language = code
		save_game()
		state_changed.emit()

func save_game() -> void:
	last_timestamp = int(Time.get_unix_time_from_system())
	var data := {
		"save_version": 2,
		"player_name": player_name,
		"player_energy": player_energy,
		"day_number": day_number,
		"debt_cents": debt_cents,
		"daily_job_completed": daily_job_completed,
		"job_work_actions_completed": job_work_actions_completed,
		"job_work_actions_required": job_work_actions_required,
		"job_work_active": job_work_active,
		"property_market": property_market,
		"companies": companies,
		"company_staff": company_staff,
		"company_employee_profiles": company_employee_profiles,
		"company_operations": company_operations,
		"supplier_orders": supplier_orders,
		"company_branches": company_branches,
		"company_warehouses": company_warehouses,
		"logistics_transfers": logistics_transfers,
		"employment_market": employment_market,
		"farm_assets": farm_assets,
		"last_day_income_cents": last_day_income_cents,
		"last_day_expenses_cents": last_day_expenses_cents,
		"last_day_net_cents": last_day_net_cents,
		"last_day_breakdown": last_day_breakdown,
		"last_living_settlement_day": last_living_settlement_day,
		"accepted_job_id": accepted_job_id,
		"cash_cents": cash_cents,
		"eur_cents": eur_cents,
		"selected_currency": selected_currency,
		"language": language,
		"graphics_quality": graphics_quality,
		"control_sensitivity": control_sensitivity,
		"walk_speed_setting": walk_speed_setting,
		"sprint_speed_setting": sprint_speed_setting,
		"touch_controls_enabled": touch_controls_enabled,
		"player_level": player_level,
		"lifetime_earnings_cents": lifetime_earnings_cents,
		"total_businesses_bought": total_businesses_bought,
		"total_upgrades": total_upgrades,
		"prestige_points": prestige_points,
		"last_timestamp": last_timestamp,
		"businesses": businesses,
		"districts": districts,
		"employees_by_business": employees_by_business,
		"investments": investments,
		"missions": missions
	}
	var json_text := JSON.stringify(data)
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Unable to write save file: " + str(FileAccess.get_open_error()))
		return
	file.store_string(json_text)
	file.close()
	var backup := FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
	if backup != null:
		backup.store_string(json_text)
		backup.close()

func load_game() -> void:
	var data: Dictionary = {}
	if FileAccess.file_exists(SAVE_PATH):
		data = _read_save(SAVE_PATH)
	if data.is_empty() and FileAccess.file_exists(BACKUP_PATH):
		data = _read_save(BACKUP_PATH)
	if not data.is_empty():
		_apply_save(data)
		var previous_time := int(data.get("last_timestamp", Time.get_unix_time_from_system()))
		var elapsed := clampi(int(Time.get_unix_time_from_system()) - previous_time, 0, int(OFFLINE_CAP_SECONDS))
		_offline_elapsed = elapsed
		offline_earnings_last_load = maxi(0, int(float(get_total_profit_per_minute()) * float(elapsed) / 60.0))
		cash_cents += offline_earnings_last_load
		lifetime_earnings_cents += offline_earnings_last_load
		if offline_earnings_last_load > 0:
			notification_requested.emit("Offline earnings: " + format_money(offline_earnings_last_load))
	else:
		last_timestamp = int(Time.get_unix_time_from_system())
	state_changed.emit()

func _read_save(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if parsed is Dictionary else {}

func _apply_save(data: Dictionary) -> void:
	cash_cents = int(data.get("cash_cents", cash_cents))
	player_name = str(data.get("player_name", player_name))
	player_energy = int(data.get("player_energy", STARTING_ENERGY))
	day_number = int(data.get("day_number", 1))
	debt_cents = int(data.get("debt_cents", 0))
	daily_job_completed = bool(data.get("daily_job_completed", false))
	job_work_actions_completed = maxi(0, int(data.get("job_work_actions_completed", 0)))
	job_work_actions_required = clampi(int(data.get("job_work_actions_required", 0)), 0, 3)
	job_work_active = false
	last_living_settlement_day = int(data.get("last_living_settlement_day", 0))
	accepted_job_id = str(data.get("accepted_job_id", ""))
	job_work_active = bool(data.get("job_work_active", false)) and not accepted_job_id.is_empty() and job_work_actions_required > job_work_actions_completed
	if data.get("property_market") is Dictionary:
		property_market = _merge_saved_dictionary(property_market, data.property_market)
	if data.get("companies") is Dictionary:
		companies = data.companies.duplicate(true)
	if data.get("company_staff") is Dictionary:
		company_staff = data.company_staff.duplicate(true)
	else:
		company_staff.clear()
		for company_id in companies:
			var legacy_roster: Array = []
			for employee_index in range(maxi(0,int(companies[company_id].get("employees",0)))):
				legacy_roster.append("worker")
			company_staff[company_id] = legacy_roster
	if data.get("company_employee_profiles") is Dictionary:
		company_employee_profiles = data.company_employee_profiles.duplicate(true)
	else:
		company_employee_profiles.clear()
	if data.get("company_operations") is Dictionary:
		company_operations = data.company_operations.duplicate(true)
	else:
		company_operations.clear()
	company_branches = data.get("company_branches",{}).duplicate(true) if data.get("company_branches") is Dictionary else {}
	company_warehouses = data.get("company_warehouses",{}).duplicate(true) if data.get("company_warehouses") is Dictionary else {}
	logistics_transfers.clear()
	if data.get("logistics_transfers") is Array:
		for saved_transfer in data.logistics_transfers:
			if saved_transfer is Dictionary:
				logistics_transfers.append(saved_transfer.duplicate(true))
	supplier_orders.clear()
	if data.get("supplier_orders") is Array:
		for saved_order in data.supplier_orders:
			if saved_order is Dictionary:
				supplier_orders.append(saved_order.duplicate(true))
	for company_id in companies:
		if not company_staff.has(company_id):
			company_staff[company_id] = []
		if not company_employee_profiles.has(company_id):
			company_employee_profiles[company_id] = []
		var profiles: Array = company_employee_profiles[company_id]
		var roster: Array = company_staff[company_id]
		while profiles.size() < roster.size():
			var role_id := str(roster[profiles.size()])
			profiles.append(_make_employee_profile(role_id))
		while profiles.size() > roster.size():
			profiles.pop_back()
		company_employee_profiles[company_id] = profiles
		companies[company_id].employees = roster.size()
		companies[company_id]["level"] = int(companies[company_id].get("level",1))
		if not company_operations.has(company_id):
			company_operations[company_id] = _default_company_operations(str(companies[company_id].get("activity","retail")))
		if not company_branches.has(company_id) or company_branches[company_id].is_empty():
			var legacy_ops: Dictionary = company_operations[company_id]
			company_branches[company_id] = {"branch_1":{"branch_id":"branch_1","name":"Main Branch","district":str(property_market.get(str(companies[company_id].get("property_id","")),{ }).get("district","commercial")),"inventory":int(legacy_ops.get("inventory",0)),"capacity":100 + int(companies[company_id].get("level",1))*50,"reputation":int(legacy_ops.get("reputation",50)),"daily_expense":0,"main":true,"last_units_sold":int(legacy_ops.get("last_units_sold",0)),"last_revenue":int(legacy_ops.get("last_revenue",0)),"last_demand":int(legacy_ops.get("last_demand",0)),"stockouts":int(legacy_ops.get("stockouts",0))}}
		if not company_warehouses.has(company_id):
			company_warehouses[company_id] = {}
	if data.get("employment_market") is Array:
		employment_market.clear()
		for applicant in data.employment_market:
			if applicant is Dictionary:
				employment_market.append(applicant.duplicate(true))
	else:
		_refresh_employment_market()
	if employment_market.is_empty():
		_refresh_employment_market()
	last_day_income_cents = int(data.get("last_day_income_cents",0))
	last_day_expenses_cents = int(data.get("last_day_expenses_cents",0))
	last_day_net_cents = int(data.get("last_day_net_cents",0))
	last_day_breakdown = data.get("last_day_breakdown",{}).duplicate(true) if data.get("last_day_breakdown") is Dictionary else {}
	if data.get("farm_assets") is Dictionary:
		farm_assets = data.farm_assets.duplicate(true)
	_refresh_daily_jobs()
	if not accepted_job_id.is_empty() and daily_jobs.has(accepted_job_id):
		var saved_job: Dictionary = daily_jobs[accepted_job_id]
		saved_job.accepted = true
		daily_jobs[accepted_job_id] = saved_job
	eur_cents = int(data.get("eur_cents", 0))
	selected_currency = str(data.get("selected_currency", "USD"))
	language = str(data.get("language", "ar"))
	if language not in ["ar", "en"]:
		language = "ar"
	graphics_quality = str(data.get("graphics_quality","balanced"))
	if graphics_quality not in ["low","balanced","high"]:
		graphics_quality = "balanced"
	control_sensitivity = clampf(float(data.get("control_sensitivity",0.0032)),0.0015,0.007)
	walk_speed_setting = clampf(float(data.get("walk_speed_setting",5.2)),3.0,8.0)
	sprint_speed_setting = clampf(float(data.get("sprint_speed_setting",walk_speed_setting*1.5)),4.5,12.0)
	touch_controls_enabled = bool(data.get("touch_controls_enabled",true))
	player_level = int(data.get("player_level", 1))
	lifetime_earnings_cents = int(data.get("lifetime_earnings_cents", 0))
	total_businesses_bought = int(data.get("total_businesses_bought", 0))
	total_upgrades = int(data.get("total_upgrades", 0))
	prestige_points = int(data.get("prestige_points", 0))
	if data.get("businesses") is Dictionary:
		businesses = _merge_saved_dictionary(businesses, data.businesses)
	if data.get("districts") is Dictionary:
		districts = _merge_saved_dictionary(districts, data.districts)
	if data.get("employees_by_business") is Dictionary:
		employees_by_business = data.employees_by_business.duplicate(true)
	if data.get("investments") is Dictionary:
		investments = _merge_saved_dictionary(investments, data.investments)
	if data.get("missions") is Dictionary:
		missions = _merge_saved_dictionary(missions, data.missions)
	mission_ready_notified.clear()

func _merge_saved_dictionary(defaults: Dictionary, saved: Dictionary) -> Dictionary:
	var merged := defaults.duplicate(true)
	for key in saved:
		if merged.has(key) and merged[key] is Dictionary and saved[key] is Dictionary:
			var item: Dictionary = merged[key].duplicate(true)
			for field in saved[key]:
				item[field] = saved[key][field]
			merged[key] = item
		else:
			merged[key] = saved[key]
	return merged

func reset_for_tests() -> void:
	mission_ready_notified.clear()
	mission_claimed.clear()
	cash_cents = 1000000
	debt_cents = 0
	day_number = 1
	player_energy = STARTING_ENERGY
	accepted_job_id = ""
	daily_job_completed = false
	job_work_active = false
	job_work_actions_completed = 0
	job_work_actions_required = 0
	_refresh_daily_jobs()
	companies.clear()
	company_staff.clear()
	company_employee_profiles.clear()
	company_operations.clear()
	supplier_orders.clear()
	company_branches.clear()
	company_warehouses.clear()
	logistics_transfers.clear()
	_refresh_employment_market()
	farm_assets.clear()
	last_day_income_cents = 0
	last_day_expenses_cents = 0
	last_day_net_cents = 0
	last_day_breakdown.clear()
	owned_properties.clear()
	for property_id in property_market:
		property_market[property_id].owned = false
		property_market[property_id].stage = 0
		property_market[property_id].rent = 0
		property_market[property_id].company_id = ""
	eur_cents = 0
	selected_currency = "USD"
	player_level = 1
	lifetime_earnings_cents = 0
	total_upgrades = 0
	total_businesses_bought = 0
	prestige_points = 0
	income_fractional = 0.0
	employees_by_business.clear()
	for id in businesses:
		businesses[id].owned = (id == "corner_store")
		businesses[id].level = 1
		businesses[id].employees = 1 if id == "corner_store" else 0
		businesses[id].manager = false
	for id in districts:
		districts[id].unlocked = (id == "commercial")
	for id in investments:
		investments[id].shares = 0
	for id in missions:
		missions[id].completed = false

func _commit_change(message: String) -> void:
	notification_requested.emit(message)
	save_game()
	state_changed.emit()
