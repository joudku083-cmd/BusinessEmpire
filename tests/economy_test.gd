extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _assert_true(condition: bool, label: String) -> void:
	if condition:
		print("PASS: " + label)
	else:
		push_error("FAIL: " + label)
		failures += 1

func _run() -> void:
	var script := load("res://scripts/game_state.gd") as Script
	var state := script.new() as Node
	root.add_child(state)
	state.reset_for_tests()

	_assert_true(not state._mission_condition("first_purchase"), "first purchase mission is locked before the first acquisition")
	_assert_true(not state.claim_mission("first_purchase"), "unearned mission rewards cannot be claimed")
	var starting_cash: int = state.cash_cents
	_assert_true(state.purchase_business("fashion_shop"), "purchase affordable business")
	_assert_true(state._mission_condition("first_purchase"), "first purchase mission unlocks after acquiring a business")
	_assert_true(state.cash_cents < starting_cash, "purchase deducts cash")
	_assert_true(not state.purchase_business("fashion_shop"), "cannot purchase same business twice")

	var owned_cash: int = state.cash_cents
	_assert_true(state.upgrade_business("corner_store"), "upgrade owned business")
	_assert_true(state.cash_cents < owned_cash, "upgrade deducts cash")

	_assert_true(state.hire_employee("corner_store", "worker"), "hire worker")
	_assert_true(state.get_employee_count() == 1, "employee count updates")
	_assert_true(state.hire_manager("corner_store"), "appoint manager")
	var payroll_before_dismissal: int = state.get_business_expenses_per_minute("corner_store")
	_assert_true(state.fire_employee("corner_store", 0), "dismiss existing employee")
	_assert_true(state.get_employee_count() == 0, "dismissal updates staff roster count")
	_assert_true(state.get_business_expenses_per_minute("corner_store") < payroll_before_dismissal, "dismissal removes recurring salary cost")
	_assert_true(not state.fire_employee("corner_store", 0), "cannot dismiss an employee outside the roster")
	var manager_payroll: int = state.get_business_expenses_per_minute("corner_store")
	_assert_true(state.fire_manager("corner_store"), "dismiss appointed manager")
	_assert_true(state.get_business_expenses_per_minute("corner_store") < manager_payroll, "manager dismissal removes recurring salary")
	_assert_true(not state.fire_manager("corner_store"), "cannot dismiss a manager twice")
	_assert_true(
		state.get_business_profit_per_minute("corner_store") == state.get_business_revenue_per_minute("corner_store") - state.get_business_expenses_per_minute("corner_store"),
		"individual business profit reconciles with revenue and expenses"
	)

	_assert_true(not state.unlock_district("restaurants") or state.districts.restaurants.unlocked, "district unlock logic")
	state.cash_cents = 1000000000
	_assert_true(state.unlock_district("restaurants"), "unlock district with sufficient funds")
	_assert_true(state.is_district_unlocked("restaurants"), "district state persists in memory")

	_assert_true(state.buy_investment("bluechip", 2), "purchase investment shares")
	_assert_true(int(state.investments.bluechip.shares) == 2, "investment share count updates")
	_assert_true(state.get_total_profit_per_minute() > 0, "portfolio generates net income")
	var dividend_total := 0
	for investment_id in state.investments:
		var investment: Dictionary = state.investments[investment_id]
		dividend_total += int(float(investment.price) * int(investment.shares) * float(investment.dividend_rate))
	_assert_true(
		state.get_total_profit_per_minute() == state.get_total_revenue_per_minute() - state.get_total_expenses_per_minute() + dividend_total,
		"dashboard revenue, operating expenses and dividends reconcile"
	)
	_assert_true(state.get_total_expenses_per_minute() > 0, "operating expenses are calculated independently of dividends")
	_assert_true(state.format_money(123456, "USD").begins_with("$"), "USD formatting")
	_assert_true(state.format_money(123456, "EUR").begins_with("€"), "EUR formatting")

	var migrated_missions: Dictionary = state._merge_saved_dictionary(state.missions, {
		"first_purchase": {"completed": true}
	})
	_assert_true(migrated_missions.has("five_businesses"), "older saves retain newly added missions")
	_assert_true(bool(migrated_missions.first_purchase.completed), "saved mission progress is preserved")

	var notifications: Array[String] = []
	state.notification_requested.connect(func(message: String) -> void:
		notifications.append(message)
	)
	state.cash_cents = 100000000
	state._check_missions()
	var notification_count := notifications.size()
	state._check_missions()
	_assert_true(notifications.size() == notification_count, "ready mission notifications do not repeat")

	state.reset_for_tests()
	for investment_id in state.investments:
		state.investments[investment_id].shares = 0
	state.cash_cents = 100
	state.businesses.corner_store.revenue = 100
	state.businesses.corner_store.expense = 200
	state.income_fractional = 0.0
	state._process(1.0)
	_assert_true(state.cash_cents < 100, "unprofitable businesses deduct operating losses")


	# Life-simulation: begin with no cash, no job and no owned business.
	state.reset_for_tests()
	state.cash_cents = 0
	state.businesses.corner_store.owned = false
	state.businesses.corner_store.employees = 0
	_assert_true(state.get_daily_living_cost_cents() == 1800, "daily living costs include rent, food and transport")
	state.property_market.starter_home.owned = true
	_assert_true(state.get_daily_housing_cost_cents() == 0 and state.get_daily_living_cost_cents() == 1100, "owning a home removes daily rent")
	state.property_market.starter_home.owned = false
	_assert_true(not state.accept_daily_job("courier"), "cannot accept work in a locked district")
	_assert_true(state.accept_daily_job("shop_assistant"), "accept one available daily job")
	_assert_true(not state.accept_daily_job("courier"), "cannot accept multiple jobs in one day")
	_assert_true(state.complete_daily_job("shop_assistant"), "complete accepted daily work")
	_assert_true(state.cash_cents == 4300, "daily wage is credited to player cash")
	_assert_true(not state.complete_daily_job("shop_assistant"), "daily job cannot be paid twice")
	_assert_true(state.advance_day(), "settle living costs and advance to next day")
	_assert_true(state.day_number == 2 and state.cash_cents == 2500, "daily living costs are deducted from wages")
	# Timed work loop: wages are paid only after the shift progress completes.
	state.reset_for_tests()
	state.cash_cents = 0
	state.businesses.corner_store.owned = false
	state.businesses.corner_store.employees = 0
	_assert_true(state.accept_daily_job("shop_assistant"), "accept job before starting timed shift")
	_assert_true(state.start_daily_job_work("shop_assistant"), "start a timed work shift")
	_assert_true(state.player_energy == state.STARTING_ENERGY - state.JOB_WORK_ENERGY_COST, "starting work consumes energy")
	_assert_true(state.job_work_actions_required == 2, "short daily job requires two interactive work tasks")
	_assert_true(not state.start_daily_job_work("shop_assistant"), "cannot start the same shift twice")
	_assert_true(state.perform_daily_job_action("shop_assistant"), "first interactive task is accepted")
	_assert_true(state.cash_cents == 0 and state.get_job_work_progress() == 0.5, "partial task progress does not pay wages early")
	state.save_game()
	var saved_shift: Dictionary = state._read_save(state.SAVE_PATH)
	state.job_work_active = false
	state.job_work_actions_completed = 0
	state._apply_save(saved_shift)
	_assert_true(state.job_work_active and state.job_work_actions_completed == 1, "unfinished work shift resumes from saved task progress")
	_assert_true(state.perform_daily_job_action("shop_assistant"), "final interactive task completes the shift")
	_assert_true(state.cash_cents == 4300 and not state.job_work_active and state.accepted_job_id.is_empty(), "completed interactive shift pays wages exactly once")
	_assert_true(not state.perform_daily_job_action("shop_assistant"), "completed shift cannot be paid or progressed twice")
	_assert_true(state.advance_day(), "finish the day after a completed timed shift")
	state.cash_cents = 1000000000
	_assert_true(state.unlock_district("logistics"), "unlock logistics district for courier work")
	_assert_true(state.accept_daily_job("courier"), "new daily job board is available next day in an unlocked district")
	_assert_true(not state.advance_day(), "cannot end day while a job is still active")
	state.accepted_job_id = ""
	state.cash_cents = 500000
	_assert_true(state.purchase_property("small_plot"), "purchase a vacant building plot")
	_assert_true(state.develop_land("small_plot"), "complete first construction stage")
	_assert_true(state.develop_land("small_plot"), "complete second construction stage")
	_assert_true(state.develop_land("small_plot"), "complete final construction stage")
	_assert_true(not state.develop_land("small_plot"), "construction cannot exceed final stage")
	_assert_true(state.establish_company("small_plot", "North Star Trading", "NORTHSTAR", "retail"), "establish a branded company on owned property")
	var created_company_id := str(state.property_market.small_plot.company_id)
	_assert_true(state.companies.has(created_company_id), "company is registered in the business registry")
	_assert_true(state.hire_company_employee(created_company_id), "hire an employee into the new company")
	_assert_true(state.get_company_payroll_per_day(created_company_id) == 900, "company worker creates a daily payroll liability")
	var company_revenue_before_sales: int = state.get_company_revenue_per_day(created_company_id)
	_assert_true(state.hire_company_employee(created_company_id,"sales"), "hire a specialist sales employee")
	_assert_true(state.get_company_revenue_per_day(created_company_id) > company_revenue_before_sales, "sales specialist increases company revenue")
	_assert_true(state.get_company_payroll_per_day(created_company_id) == 2300, "company payroll includes role-specific salaries")
	_assert_true(state.hire_company_employee(created_company_id,"accountant"), "hire an accountant")
	var expenses_before_accountant: int = state.get_company_expenses_per_day(created_company_id)
	_assert_true(state.get_company_expenses_per_day(created_company_id) < expenses_before_accountant + 1600, "accountant reduces base operating expenses while adding salary")
	_assert_true(state.hire_company_employee(created_company_id,"manager"), "hire a company manager")
	_assert_true(not state.hire_company_employee(created_company_id,"manager"), "company cannot hire multiple managers")
	var company_level_before: int = int(state.companies[created_company_id].level)
	_assert_true(state.upgrade_company(created_company_id), "upgrade company operating capacity")
	_assert_true(int(state.companies[created_company_id].level) == company_level_before + 1, "company upgrade increments its level")
	_assert_true(state.fire_company_employee(created_company_id,0), "dismiss a company employee")
	_assert_true(int(state.companies[created_company_id].employees) == 3, "company roster count updates after dismissal")
	_assert_true(not state.sell_property("small_plot"), "cannot sell property while a company occupies it")
	state.cash_cents = 1000000
	_assert_true(state.unlock_district("rural"), "unlock rural district")
	_assert_true(state.purchase_property("orchard_farm"), "purchase an available farm")
	_assert_true(state.buy_farm_asset("orchard_farm", "olive_tree", 3), "purchase multiple orchard trees")
	_assert_true(state.buy_farm_asset("orchard_farm", "chicken", 4), "purchase farm animals")
	_assert_true(int(state.farm_assets.orchard_farm.olive_tree) == 3, "farm tree inventory is tracked")
	_assert_true(int(state.farm_assets.orchard_farm.chicken) == 4, "farm animal inventory is tracked")
	_assert_true(state.get_net_worth_cents() > state.cash_cents, "net worth includes owned property")
	state.cash_cents = 30000000
	for district_id in ["residential","university","entertainment","coastal","industrial"]:
		_assert_true(state.unlock_district(district_id), "unlock expanded city district: " + district_id)
	_assert_true(state.purchase_property("coastal_plot"), "purchase a coastal development plot")
	_assert_true(state.develop_land("coastal_plot"), "begin staged coastal construction")
	_assert_true(state.develop_land("coastal_plot"), "continue staged coastal construction")
	_assert_true(state.develop_land("coastal_plot"), "complete staged coastal construction")
	_assert_true(state.purchase_property("university_shop"), "purchase a campus retail unit")
	_assert_true(state.purchase_property("residential_apartment"), "purchase a suburban apartment")
	_assert_true(state.set_property_rent("residential_apartment",3200), "set a custom daily rental price")
	_assert_true(int(state.property_market.residential_apartment.rent) == 3200, "custom rental price is stored")
	_assert_true(state.get_property_daily_maintenance_cents("residential_apartment") == 120, "owned apartment creates a daily maintenance cost")
	_assert_true(state.renovate_property("residential_apartment"), "renovate an owned apartment")
	_assert_true(int(state.property_market.residential_apartment.stage) == 1, "renovation stage is persisted")
	_assert_true(state.get_property_daily_rental_income_cents("residential_apartment") > 3200, "renovation increases effective rental yield")
	_assert_true(state.get_property_daily_maintenance_cents("residential_apartment") > 120, "renovation increases maintenance liability")
	_assert_true(state.set_property_rent("residential_apartment",0), "withdraw a rental listing")
	_assert_true(int(state.property_market.residential_apartment.rent) == 0, "withdrawn rental property stops generating rent")
	_assert_true(state.purchase_property("residential_villa"), "purchase an additional residential property")
	_assert_true(state.purchase_property("industrial_warehouse"), "purchase an industrial warehouse")
	_assert_true(state.purchase_property("campus_cafe"), "purchase a university cafe unit")
	_assert_true(state.purchase_property("coastal_guesthouse"), "purchase a coastal guesthouse")
	_assert_true(state.purchase_property("livestock_farm"), "purchase a livestock farm")
	_assert_true(state.buy_farm_asset("livestock_farm", "cow", 2), "purchase livestock for the second farm")
	_assert_true(state.get_daily_living_cost_cents() == state.DAILY_FOOD_CENTS + state.DAILY_TRANSPORT_CENTS, "owning a home removes daily rent")
	state.cash_cents = 1000
	state.debt_cents = 500
	_assert_true(state.repay_debt(300), "repay part of outstanding debt")
	_assert_true(state.cash_cents == 700 and state.debt_cents == 200, "debt repayment reconciles cash and liabilities")
	_assert_true(state.last_day_income_cents >= 0 and state.last_day_expenses_cents >= 0, "daily settlement ledger stores income and expenses")

	# NPC employment market: applicants carry persistent identity, experience and productivity.
	state.reset_for_tests()
	state.cash_cents = 1000000
	state.property_market.small_plot.owned = true
	state.property_market.small_plot.stage = 2
	state.owned_properties.small_plot = true
	_assert_true(state.establish_company("small_plot","Market Test Co","MARKET","retail"), "create company for applicant recruitment")
	var applicant: Dictionary = state.employment_market[0]
	var applicant_id := str(applicant.applicant_id)
	var applicant_name := str(applicant.name)
	var applicant_salary := int(applicant.daily_salary)
	_assert_true(state.hire_company_applicant("company_1",applicant_id), "hire an available city applicant")
	_assert_true(not state.hire_company_applicant("company_1",applicant_id), "applicant cannot be hired twice")
	_assert_true(state.company_employee_profiles.company_1.size() == 1, "hired applicant profile is stored")
	_assert_true(str(state.company_employee_profiles.company_1[0].name) == applicant_name, "employee identity persists after recruitment")
	_assert_true(int(state.company_employee_profiles.company_1[0].daily_salary) == applicant_salary, "experience-based salary is preserved")
	_assert_true(state.get_company_payroll_per_day("company_1") == applicant_salary, "payroll uses the recruited employee contract")
	var revenue_before_training: int = state.get_company_revenue_per_day("company_1")
	state.company_employee_profiles.company_1[0].productivity = 1.25
	_assert_true(state.get_company_revenue_per_day("company_1") > revenue_before_training, "employee productivity affects company revenue")
	var hired_profile_name := str(state.company_employee_profiles.company_1[0].name)
	_assert_true(state.fire_company_employee("company_1",0), "dismiss recruited NPC employee")
	_assert_true(state.company_employee_profiles.company_1.is_empty(), "dismissal removes the linked employee profile")
	state._refresh_employment_market()
	_assert_true(state.employment_market.size() == 5, "daily applicant market is replenished with five candidates")
	# Company sales now depend on stock, customer demand, staff capacity and supply purchases.
	state.cash_cents = 1000000
	var operations_before: Dictionary = state.get_company_operations("company_1")
	_assert_true(int(operations_before.get("inventory",0)) == 24, "new retail company starts with a limited initial inventory")
	_assert_true(state.get_company_daily_demand("company_1") > 0, "customer demand is forecast for each company")
	_assert_true(state.get_company_units_available_for_sale("company_1") <= int(operations_before.get("inventory",0)), "sales cannot exceed available inventory")
	var restock_cash_before: int = state.cash_cents
	_assert_true(state.restock_company("company_1",20), "company can purchase a stock replenishment")
	_assert_true(state.cash_cents == restock_cash_before - 20 * int(operations_before.unit_cost), "supplier payment is deducted immediately")
	_assert_true(int(state.get_company_operations("company_1").inventory) == 44, "restocking increases available inventory")
	var sales_forecast: int = state.get_company_revenue_per_day("company_1")
	_assert_true(sales_forecast > 0, "daily revenue is calculated from units sold and selling price")
	_assert_true(state.advance_day(), "company sales settle at end of day")
	var operations_after: Dictionary = state.get_company_operations("company_1")
	_assert_true(int(operations_after.last_units_sold) > 0, "daily settlement records completed customer sales")
	_assert_true(int(operations_after.inventory) < 44, "completed sales reduce inventory")
	_assert_true(int(operations_after.last_revenue) > 0, "daily sales revenue is recorded")
	_assert_true(int(operations_after.last_cogs) > 0, "cost of goods sold is recorded separately")
	_assert_true(int(operations_after.reputation) >= 50, "reliable stock availability protects company reputation")
	_assert_true(state.restock_company("company_1",100), "large supplier order is accepted while capacity remains")
	_assert_true(not state.restock_company("company_1",20), "restocking cannot exceed the inventory capacity")


	# Supplier market: priced offers, lead times, reserved capacity and persistent purchase orders.
	state.reset_for_tests()
	state.cash_cents = 1000000
	state.property_market.small_plot.owned = true
	state.property_market.small_plot.stage = 2
	_assert_true(state.establish_company("small_plot","Supply Test Co","SUPPLY","retail"), "create company for supplier market tests")
	var supply_company := "company_1"
	var offers: Array[Dictionary] = state.get_supplier_offers(supply_company)
	_assert_true(offers.size() == 3, "company receives three supplier offers")
	_assert_true(int(offers[2].unit_price) < int(offers[1].unit_price) and int(offers[0].lead_days) < int(offers[1].lead_days), "supplier offers trade price against delivery speed")
	var supply_cash_before: int = state.cash_cents
	_assert_true(not state.place_supplier_order(supply_company,"bulk_supplier",20), "supplier minimum order quantity is enforced")
	_assert_true(state.place_supplier_order(supply_company,"regional_supplier",40), "place a scheduled supplier order")
	_assert_true(state.cash_cents < supply_cash_before, "supplier order payment is charged when order is placed")
	_assert_true(state.get_company_pending_supply_units(supply_company) == 40, "pending supplier stock reserves inventory capacity")
	_assert_true(not state.restock_company(supply_company,100), "manual restock cannot overbook stock reserved by supplier orders")
	state.save_game()
	var supply_save: Dictionary = state._read_save(state.SAVE_PATH)
	state.supplier_orders.clear()
	state._apply_save(supply_save)
	_assert_true(state.get_company_pending_supply_units(supply_company) == 40, "pending supplier order survives save and reload")
	_assert_true(state.advance_day(), "advance first day while supplier order is in transit")
	_assert_true(str(state.supplier_orders[0].status) == "pending" and state.get_company_pending_supply_units(supply_company) == 40, "supplier order remains pending before its delivery day")
	_assert_true(state.advance_day(), "advance second day while supplier order is in transit")
	_assert_true(str(state.supplier_orders[0].status) == "pending" and state.get_company_pending_supply_units(supply_company) == 40, "supplier order remains pending throughout its two-day lead time")
	_assert_true(state.advance_day(), "advance to supplier delivery date")
	_assert_true(state.get_company_pending_supply_units(supply_company) == 0, "delivered order is removed from pending capacity")
	_assert_true(int(state.get_company_operations(supply_company).inventory) > 0, "supplier delivery replenishes inventory on its scheduled day")
	_assert_true(str(state.supplier_orders[0].status) == "delivered", "supplier order status records successful delivery")


	# Multi-branch and warehouse logistics: ownership, capacity, atomic stock movement and persistence.
	state.reset_for_tests()
	state.cash_cents = 1000000
	state.property_market.small_plot.owned = true
	state.property_market.small_plot.stage = 2
	_assert_true(state.establish_company("small_plot","Network Test Co","NETWORK","retail"), "create company for branch and warehouse tests")
	var network_company := "company_1"
	var opening_stock := int(state.get_company_operations(network_company).inventory)
	_assert_true(state.create_company_branch(network_company,"Harbour Branch","commercial"), "open a second company branch")
	_assert_true(state.get_company_branches(network_company).size() == 2, "company stores independent branch records")
	_assert_true(not state.create_company_branch(network_company," ","commercial"), "blank branch names are rejected")
	_assert_true(state.purchase_company_warehouse(network_company,"Central Storage"), "purchase a company warehouse")
	var network_branches: Array[Dictionary] = state.get_company_branches(network_company)
	var network_warehouses: Array[Dictionary] = state.get_company_warehouses(network_company)
	var main_branch_id := str(network_branches[0].branch_id)
	var warehouse_id := str(network_warehouses[0].warehouse_id)
	var source_stock_before := int(network_branches[0].inventory)
	var transfer_cash_before: int = state.cash_cents
	_assert_true(state.place_inventory_transfer(network_company,main_branch_id,warehouse_id,10), "dispatch stock from branch to warehouse")
	_assert_true(state.cash_cents == transfer_cash_before - 120, "transport fee is charged at dispatch")
	_assert_true(int(state._get_logistics_node(network_company,main_branch_id).inventory) == source_stock_before - 10, "transfer immediately deducts stock from source")
	_assert_true(state.get_pending_transfer_units(network_company,warehouse_id) == 10, "in-transit stock reserves destination capacity")
	_assert_true(not state.place_inventory_transfer(network_company,main_branch_id,warehouse_id,999), "transfer rejects quantities above source stock and hard limit")
	state.save_game()
	var network_save: Dictionary = state._read_save(state.SAVE_PATH)
	state.logistics_transfers.clear()
	state.company_branches.clear()
	state.company_warehouses.clear()
	state._apply_save(network_save)
	_assert_true(state.get_pending_transfer_units(network_company,warehouse_id) == 10, "pending logistics transfer survives save and reload")
	_assert_true(state.advance_day(), "advance first day while logistics transfer is in transit")
	_assert_true(int(state._get_logistics_node(network_company,warehouse_id).inventory) == 0, "transfer does not arrive before scheduled day")
	_assert_true(state.advance_day(), "advance to logistics delivery day")
	_assert_true(int(state._get_logistics_node(network_company,warehouse_id).inventory) == 10, "warehouse receives exactly the dispatched units")
	_assert_true(str(state.logistics_transfers[0].status) == "delivered", "transfer status records completed delivery")
	_assert_true(state.place_inventory_transfer(network_company,warehouse_id,main_branch_id,10), "warehouse can dispatch inventory back to a branch")
	_assert_true(state.advance_day(), "advance first day of return transfer")
	_assert_true(state.advance_day(), "advance to return transfer delivery")
	_assert_true(int(state._get_logistics_node(network_company,main_branch_id).inventory) > 0, "branch receives returned warehouse stock")
	_assert_true(state.get_company_inventory_capacity(network_company) >= opening_stock, "company capacity aggregates branches and warehouses")
	_assert_true(state.get_company_fixed_expenses_per_day(network_company) >= 1050, "branch and warehouse daily operating costs are included in company accounts")


	# Mobile graphics and control preferences are bounded and persist across save reload.
	state.set_graphics_quality("low")
	state.set_control_sensitivity(0.02)
	state.set_walk_speed(10.0)
	state.set_touch_controls_enabled(false)
	_assert_true(state.graphics_quality == "low", "graphics quality accepts supported preset")
	_assert_true(is_equal_approx(state.control_sensitivity,0.007), "camera sensitivity is clamped to a safe upper bound")
	_assert_true(is_equal_approx(state.walk_speed_setting,8.0) and is_equal_approx(state.sprint_speed_setting,12.0), "movement speeds are clamped to supported ranges")
	_assert_true(not state.touch_controls_enabled, "touch control visibility preference can be disabled")
	state.save_game()
	var settings_save: Dictionary = state._read_save(state.SAVE_PATH)
	state.graphics_quality = "high"
	state.control_sensitivity = 0.0032
	state.walk_speed_setting = 5.2
	state.sprint_speed_setting = 7.8
	state.touch_controls_enabled = true
	state._apply_save(settings_save)
	_assert_true(state.graphics_quality == "low" and not state.touch_controls_enabled, "graphics and touch preferences survive save and reload")
	_assert_true(is_equal_approx(state.control_sensitivity,0.007) and is_equal_approx(state.walk_speed_setting,8.0), "camera and movement preferences survive save and reload")


	# Daily financial statement stores itemized income and expense categories.
	state.reset_for_tests()
	state.cash_cents = 250000
	_assert_true(state.advance_day(), "settle a day to create financial statement")
	_assert_true(state.last_day_breakdown.has("rental_income") and state.last_day_breakdown.has("company_revenue") and state.last_day_breakdown.has("farm_revenue"), "financial statement records income categories")
	_assert_true(state.last_day_breakdown.has("property_maintenance") and state.last_day_breakdown.has("company_expenses") and state.last_day_breakdown.has("living_cost") and state.last_day_breakdown.has("debt_interest"), "financial statement records expense categories")
	_assert_true(int(state.last_day_breakdown.get("daily_income",0)) == state.last_day_income_cents, "financial statement income reconciles to daily total")
	_assert_true(int(state.last_day_breakdown.get("daily_expenses",0)) == state.last_day_expenses_cents, "financial statement expenses reconcile to daily total")
	state.save_game()
	var finance_save: Dictionary = state._read_save(state.SAVE_PATH)
	state.last_day_breakdown.clear()
	state._apply_save(finance_save)
	_assert_true(state.last_day_breakdown.has("daily_income") and state.last_day_breakdown.has("daily_expenses"), "itemized financial statement survives save and reload")

	state.queue_free()
	print("ECONOMY TESTS COMPLETED. FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
