class_name WorldEvents
extends RefCounted
## Exogenous shocks and government dilemmas. Each dilemma offers choices with real costs.

## Monthly draw of shocks and dilemmas, scaled by the player's choice (GameWorld.event_freq).
## The debug menu fires each one regardless.
const EVENT_RATE := {"off": 0.0, "rare": 0.5, "normal": 1.0}
## Chance per month of a government dilemma at "normal" (about one a year).
const DILEMMA_CHANCE := 1.0 / 12.0


static func step_month(world: GameWorld) -> void:
	var rng := world.rng
	var k: float = float(EVENT_RATE.get(world.event_freq, 0.0))
	if k > 0.0:
		# Rare global shocks, with frequency close to the historical one.
		if rng.randf() < 1.0 / (12.0 * 4.0) * k:
			_drought(world)
		if rng.randf() < 1.0 / (12.0 * 35.0) * k and world.year_float() > world.start_year + 2.0:
			_pandemic(world)
		if rng.randf() < 1.0 / (12.0 * 9.0) * k:
			_supply_shock(world)
		if rng.randf() < 1.0 / (12.0 * 6.0) * k:
			_tech_wave(world)
		if rng.randf() < 1.0 / 14.0 * k:
			_regional_disaster(world)
		if rng.randf() < 1.0 / 18.0 * k:
			_mass_protests(world)
	# OPEC+ manages supply according to the real price.
	var rel := world.markets.relative_price(Markets.OIL, world)
	if rel < 0.82 and world.markets.opec_quota < 0.07:
		world.markets.opec_quota += 0.01
		if world.markets.opec_quota >= 0.03 and rng.randf() < 0.3:
			world.emit_news(TranslationServer.translate("OPEP+ corta produção para sustentar o preço do petróleo."), "economia", null)
	elif rel > 1.2 and world.markets.opec_quota > -0.03:
		world.markets.opec_quota -= 0.01
	# Hormuz bottleneck: high probability only with Iran in direct conflict.
	var iran: Country = world.by_iso.get("IRN")
	if iran and iran.alive:
		if world.markets.chokepoint == 0.0 and world.diplomacy.in_war(iran.idx) and rng.randf() < 0.1:
			world.markets.chokepoint = 0.12
			world.global_risk = clampf(world.global_risk + 0.2, 0.0, 1.0)
			world.emit_news(TranslationServer.translate("Irã fecha parcialmente o Estreito de Ormuz; petroleiros desviam rota."), "crise", iran)
		elif world.markets.chokepoint > 0.0 and not world.diplomacy.in_war(iran.idx):
			world.markets.chokepoint = 0.0
			world.emit_news(TranslationServer.translate("Estreito de Ormuz reaberto ao tráfego comercial."), "economia", iran)
	if k > 0.0 and world.governed() and rng.randf() < DILEMMA_CHANCE * k:
		_player_dilemma(world)


static func _drought(world: GameWorld) -> void:
	var m := world.markets
	m.shock[Markets.GRAIN] = clampf(m.shock[Markets.GRAIN] + world.rng.randf_range(0.05, 0.14), 0.0, 0.3)
	world.emit_news(TranslationServer.translate("El Niño e seca derrubam safras; preço de grãos dispara."), "economia", null)


static func _pandemic(world: GameWorld) -> void:
	world.global_risk = clampf(world.global_risk + 0.45, 0.0, 1.0)
	for c: Country in world.countries:
		if c.alive and c != world.governed():
			c.demand_shock -= world.rng.randf_range(0.04, 0.09)
			c.supply_shock -= 0.02
	world.emit_news(TranslationServer.translate("OMS declara pandemia: fronteiras fecham e atividade desaba no mundo inteiro."), "crise", null)
	var pl := world.governed()
	if pl:
		world.ask_player({
			"title": TranslationServer.translate("Pandemia global"),
			"text": TranslationServer.translate("Um novo vírus se espalha rapidamente. Hospitais lotam e o comércio mundial trava. O que seu governo faz?"),
			"options": [
				{"label": TranslationServer.translate("Lockdown rígido e transferências de renda"), "hint": TranslationServer.translate("PIB cai forte agora, dívida +4% do PIB, mais aprovação"), "fn": func():
					pl.demand_shock -= 0.10
					pl.supply_shock -= 0.015
					pl.debt_loc += pl.y_nominal() * 0.04
					pl.approval = minf(pl.approval + 0.08, 0.95)},
				{"label": TranslationServer.translate("Medidas moderadas"), "hint": TranslationServer.translate("Queda intermediária; aprovação estável"), "fn": func():
					pl.demand_shock -= 0.065
					pl.supply_shock -= 0.02
					pl.debt_loc += pl.y_nominal() * 0.015},
				{"label": TranslationServer.translate("Manter a economia aberta"), "hint": TranslationServer.translate("PIB cai menos, mas mortes derrubam aprovação e estabilidade"), "fn": func():
					pl.demand_shock -= 0.035
					pl.supply_shock -= 0.03
					pl.pop *= 0.997
					pl.approval = maxf(pl.approval - 0.16, 0.02)
					pl.stability = maxf(pl.stability - 0.08, 0.02)},
			],
		})


static func _supply_shock(world: GameWorld) -> void:
	var m := world.markets
	var i := world.rng.randi_range(Markets.GAS, Markets.CHIP)
	m.shock[i] = clampf(m.shock[i] + world.rng.randf_range(0.04, 0.1), 0.0, 0.3)
	var texts := {
		Markets.GAS: TranslationServer.translate("Sabotagem em gasoduto aperta a oferta global de gás."),
		Markets.GRAIN: TranslationServer.translate("Praga agrícola reduz estoques mundiais de grãos."),
		Markets.METAL: TranslationServer.translate("Greves em grandes minas reduzem a oferta de metais."),
		Markets.CHIP: TranslationServer.translate("Incêndio em fábrica de wafers causa escassez de semicondutores."),
	}
	world.emit_news(texts[i], "economia", null)


static func _tech_wave(world: GameWorld) -> void:
	var leaders := []
	for c: Country in world.countries:
		if c.alive and c.gdp_pc() > 30000.0 and c.dem >= 6.0:
			leaders.append(c)
	if leaders.is_empty():
		return
	for c: Country in leaders:
		c.tfp *= 1.0 + world.rng.randf_range(0.001, 0.005)
	world.emit_news(TranslationServer.translate("Salto em inteligência artificial eleva produtividade em economias avançadas."), "economia", null)


## A living country other than the governed one, or null when 12 draws find none.
static func _pick_country(world: GameWorld) -> Country:
	for attempt in 12:
		var c: Country = world.countries[world.rng.randi_range(0, world.countries.size() - 1)]
		if c.alive and c != world.governed():
			return c
	return null


static func _regional_disaster(world: GameWorld) -> void:
	var c := _pick_country(world)
	if c == null:
		return
	var hit := world.rng.randf_range(0.005, 0.03)
	c.capital *= 1.0 - hit
	c.demand_shock -= hit * 0.6
	var kinds := [TranslationServer.translate("Terremoto"), TranslationServer.translate("Furacão"), TranslationServer.translate("Enchentes históricas"), TranslationServer.translate("Seca severa")]
	if c.y_usd() > world.world_gdp() * 0.002:
		world.emit_news(TranslationServer.translate("%s atinge %s; prejuízo de %.1f%% do capital do país.") % [kinds[world.rng.randi() % kinds.size()], c.name, hit * 100.0], "economia", c)


static func _mass_protests(world: GameWorld) -> void:
	var c := _pick_country(world)
	if c == null:
		return
	if c.stability > 0.5 and world.rng.randf() < 0.7:
		return
	c.unrest = minf(c.unrest + 0.35, 1.0)
	c.stability = maxf(c.stability - 0.05, 0.02)
	if c.y_usd() > world.world_gdp() * 0.002:
		world.emit_news(TranslationServer.translate("Protestos em massa tomam as ruas de %s.") % c.name, "politica", c)


static func _player_dilemma(world: GameWorld) -> void:
	var pl := world.governed()
	var pool := []
	pool.append(_dilemma_strike)
	pool.append(_dilemma_corruption)
	pool.append(_dilemma_disaster)
	if pl.credit_gap > 0.02 or pl.risk > pl.risk0 + 0.01:
		pool.append(_dilemma_bank)
	if world.markets.relative_price(Markets.OIL, world) > 1.25:
		pool.append(_dilemma_fuel)
	if world.markets.relative_price(Markets.GRAIN, world) > 1.25:
		pool.append(_dilemma_food)
	if pl.gdp_pc() > 12000.0:
		pool.append(_dilemma_migrants)
	if pl.gdp_pc() > 8000.0:
		pool.append(_dilemma_industry)
	var pick: Callable = pool[world.rng.randi_range(0, pool.size() - 1)]
	pick.call(world, pl)


static func _dilemma_strike(world: GameWorld, pl: Country) -> void:
	world.ask_player({
		"title": TranslationServer.translate("Greve geral"),
		"text": TranslationServer.translate("Sindicatos paralisam portos e transportes e exigem reajuste acima da inflação."),
		"options": [
			{"label": TranslationServer.translate("Negociar e conceder reajuste"), "hint": TranslationServer.translate("Inflação sobe; aprovação sobe"), "fn": func():
				pl.pi_core += 0.008
				pl.sp_social += 0.002
				pl.approval = minf(pl.approval + 0.04, 0.95)},
			{"label": TranslationServer.translate("Endurecer e esperar o desgaste"), "hint": TranslationServer.translate("PIB -0,5%, aprovação e estabilidade caem"), "fn": func():
				pl.demand_shock -= 0.005
				pl.approval = maxf(pl.approval - 0.05, 0.02)
				pl.stability = maxf(pl.stability - 0.03, 0.02)},
		],
	})


static func _dilemma_corruption(_world: GameWorld, pl: Country) -> void:
	_world.ask_player({
		"title": TranslationServer.translate("Escândalo de corrupção"),
		"text": TranslationServer.translate("A imprensa revela propinas em contratos de infraestrutura envolvendo ministros do seu governo."),
		"options": [
			{"label": TranslationServer.translate("Demitir e abrir investigação independente"), "hint": TranslationServer.translate("Aprovação cai pouco agora; instituições ganham"), "fn": func():
				pl.approval = maxf(pl.approval - 0.03, 0.02)
				pl.stability = minf(pl.stability + 0.03, 0.98)
				pl.dem = minf(pl.dem + 0.1, 10.0)},
			{"label": TranslationServer.translate("Blindar os aliados"), "hint": TranslationServer.translate("Sem custo imediato, mas confiança e estabilidade corroem"), "fn": func():
				pl.conf = maxf(pl.conf - 0.08, 0.05)
				pl.stability = maxf(pl.stability - 0.06, 0.02)
				pl.dem = maxf(pl.dem - 0.2, 0.0)},
		],
	})


static func _dilemma_disaster(world: GameWorld, pl: Country) -> void:
	var hit := world.rng.randf_range(0.006, 0.02)
	pl.capital *= 1.0 - hit
	world.ask_player({
		"title": TranslationServer.translate("Desastre natural"),
		"text": TranslationServer.translate("Um desastre destruiu %.1f%% do capital produtivo do país. Milhares estão desabrigados.") % (hit * 100.0),
		"options": [
			{"label": TranslationServer.translate("Reconstrução financiada com dívida"), "hint": TranslationServer.translate("Dívida +%.1f%% do PIB; recuperação rápida") % (hit * 150.0), "fn": func():
				pl.debt_loc += pl.y_nominal() * hit * 1.5
				pl.capital *= 1.0 + hit * 0.7
				pl.approval = minf(pl.approval + 0.03, 0.95)},
			{"label": TranslationServer.translate("Ajuda mínima, contas em dia"), "hint": TranslationServer.translate("Sem nova dívida; aprovação cai"), "fn": func():
				pl.approval = maxf(pl.approval - 0.07, 0.02)},
		],
	})


static func _dilemma_bank(world: GameWorld, pl: Country) -> void:
	world.ask_player({
		"title": TranslationServer.translate("Banco sistêmico em risco"),
		"text": TranslationServer.translate("Um dos maiores bancos do país sofre corrida de depositantes. O regulador pede uma decisão hoje."),
		"options": [
			{"label": TranslationServer.translate("Socorro público integral"), "hint": TranslationServer.translate("Dívida +5% do PIB; evita pânico"), "fn": func():
				pl.debt_loc += pl.y_nominal() * 0.05
				pl.credit_gap *= 0.6
				pl.approval = maxf(pl.approval - 0.03, 0.02)},
			{"label": TranslationServer.translate("Deixar quebrar e proteger só depósitos"), "hint": TranslationServer.translate("Dívida +1%; recessão por contágio, disciplina no crédito"), "fn": func():
				pl.debt_loc += pl.y_nominal() * 0.01
				pl.demand_shock -= 0.035
				pl.credit_gap = -0.05
				world.global_risk = clampf(world.global_risk + 0.5 * sqrt(pl.y_usd() / world.world_gdp()), 0.0, 1.0)},
		],
	})


static func _dilemma_fuel(_world: GameWorld, pl: Country) -> void:
	_world.ask_player({
		"title": TranslationServer.translate("Combustível em alta"),
		"text": TranslationServer.translate("O preço internacional do petróleo disparou e caminhoneiros ameaçam bloquear rodovias."),
		"options": [
			{"label": TranslationServer.translate("Subsidiar o combustível por um ano"), "hint": TranslationServer.translate("Custo de 1% do PIB; segura a inflação e a aprovação"), "fn": func():
				pl.debt_loc += pl.y_nominal() * 0.01
				pl.pi_core -= 0.004
				pl.approval = minf(pl.approval + 0.03, 0.95)},
			{"label": TranslationServer.translate("Repassar o preço"), "hint": TranslationServer.translate("Contas preservadas; inflação e aprovação pioram"), "fn": func():
				pl.pi_core += 0.005
				pl.approval = maxf(pl.approval - 0.05, 0.02)},
		],
	})


static func _dilemma_food(_world: GameWorld, pl: Country) -> void:
	_world.ask_player({
		"title": TranslationServer.translate("Alimentos caros"),
		"text": TranslationServer.translate("A alta global de grãos pesa na cesta básica. Há filas e protestos nos bairros mais pobres."),
		"options": [
			{"label": TranslationServer.translate("Vale-alimentação emergencial"), "hint": TranslationServer.translate("Gasto social +0,3% do PIB"), "fn": func():
				pl.sp_social += 0.003
				pl.approval = minf(pl.approval + 0.03, 0.95)},
			{"label": TranslationServer.translate("Restringir exportações agrícolas"), "hint": TranslationServer.translate("Inflação menor; parceiros reclamam e renda agrícola cai"), "fn": func():
				pl.pi_core -= 0.003
				pl.demand_shock -= 0.004
				for j in _world.diplomacy.n:
					if _world.diplomacy.shares[pl.idx * _world.diplomacy.n + j] > 0.05:
						_world.diplomacy.add_relation(pl.idx, j, -4.0)},
			{"label": TranslationServer.translate("Não intervir"), "hint": TranslationServer.translate("Risco de agitação social"), "fn": func():
				pl.unrest = minf(pl.unrest + 0.25, 1.0)
				pl.approval = maxf(pl.approval - 0.04, 0.02)},
		],
	})


static func _dilemma_migrants(_world: GameWorld, pl: Country) -> void:
	_world.ask_player({
		"title": TranslationServer.translate("Onda migratória"),
		"text": TranslationServer.translate("Centenas de milhares chegam às fronteiras fugindo de crises vizinhas. O debate divide o país."),
		"options": [
			{"label": TranslationServer.translate("Acolher e integrar"), "hint": TranslationServer.translate("Mais força de trabalho a longo prazo; custo social e tensão"), "fn": func():
				pl.pop *= 1.004
				pl.sp_social += 0.001
				pl.approval = maxf(pl.approval - 0.03, 0.02)},
			{"label": TranslationServer.translate("Fechar as fronteiras"), "hint": TranslationServer.translate("Popular em curto prazo; relações internacionais pioram"), "fn": func():
				pl.approval = minf(pl.approval + 0.02, 0.95)
				pl.dem = maxf(pl.dem - 0.05, 0.0)},
		],
	})


static func _dilemma_industry(_world: GameWorld, pl: Country) -> void:
	_world.ask_player({
		"title": TranslationServer.translate("Política industrial"),
		"text": TranslationServer.translate("Ministros propõem um programa de subsídios para atrair fábricas de alta tecnologia e reduzir dependência externa."),
		"options": [
			{"label": TranslationServer.translate("Aprovar o programa"), "hint": TranslationServer.translate("Dívida +1,5% do PIB; produtividade sobe com o tempo"), "fn": func():
				pl.debt_loc += pl.y_nominal() * 0.015
				pl.g_tfp0 += 0.0012
				pl.prod[Markets.CHIP] += 0.2},
			{"label": TranslationServer.translate("Rejeitar e manter o ajuste"), "hint": TranslationServer.translate("Nada muda; mercado aprova"), "fn": func():
				pl.conf = minf(pl.conf + 0.02, 1.0)},
		],
	})
