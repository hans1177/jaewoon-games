"""줄 세우기 놀이 자료 → data/lineup.json. 널리 알려진 값(대략). 논란이 있거나 폭이 넓은 것은 뺐다.
year = 처음 세워지거나 알려진 해(기원전은 음수) · size = 다 자란 몸길이(cm) · lat = 대략의 위도(북위 +, 남위 -)"""
import json, os
D = {
 "year": {"site_carnac": -4500, "site_newgrange": -3200, "site_stonehenge": -2500, "site_persepolis": -518, "site_pont_du_gard": 50, "site_pompeii": 79, "site_hadrian_wall": 122, "relic_viking_ship": 820,
   "nav_portolan": 1290, "site_ayutthaya": 1350, "site_machu_picchu": 1450, "site_elmina_castle": 1482, "am_aztec_calendar": 1510, "phi_utopia": 1516, "site_belem_tower": 1519, "nav_mercator": 1569, "site_manila_intramuros": 1571,
   "nav_log_line": 1574, "site_copenhagen_castle": 1585, "nav_backstaff": 1594, "ast_jupiter_moons": 1610, "site_dejima": 1636, "site_cape_castle": 1653, "phi_vacuum": 1654, "ast_saturn_rings": 1655, "phy_boyle_law": 1662,
   "med_cell_observation": 1665, "zoo_redi_experiment": 1668, "phy_papin_digester": 1679, "ast_halley_comet": 1705, "phy_newcomen_engine": 1712, "nav_octant": 1731, "nav_chronometer": 1735, "relic_sextant": 1757, "phi_social_contract": 1762, "chem_oxygen": 1774},
 "size": {"am_hummingbird": 10, "zoo_seahorse": 15, "zoo_nautilus": 20, "am_piranha": 30, "pac_kiwi": 45, "pac_platypus": 50, "am_toucan": 60, "zoo_penguin": 65, "pac_koala": 75, "am_beaver": 100, "pac_sea_otter": 130, "am_flamingo_carib": 140,
   "am_iguana": 180, "zoo_peacock": 220, "zoo_komodo": 280, "am_manatee_carib": 350, "zoo_swordfish": 430, "zoo_narwhal": 480, "am_anaconda": 600, "zoo_elephant": 700, "zoo_whale_shark": 1200, "pac_humpback": 1500, "zoo_blue_whale": 2700},
 "lat": {"geo_cape_horn": -56, "geo_straits_magellan": -54, "geo_cape_good_hope": -34, "site_machu_picchu": -13, "geo_straits_sunda": -6, "geo_spice_islands": -3, "geo_amazon_mouth": 0, "geo_malacca_strait": 3, "site_elmina_castle": 5, "site_cochin_nets": 10,
   "site_shwedagon": 17, "geo_halong_bay": 21, "geo_bahama_banks": 24, "geo_persian_gulf": 27, "geo_yangtze": 31, "geo_fuji": 35, "geo_bosphorus": 41, "geo_newfoundland_banks": 45, "site_rouen_cathedral": 49, "geo_aleutians": 52, "geo_dogger_bank": 55, "geo_gulf_finland": 60}}
C = json.load(open("data/explore.json"))["cards"]
for t in D.values():
    for k in t: assert k in C and os.path.exists(f"assets/cards/{k}.webp"), k
    assert len(set(t.values())) == len(t)
json.dump({"note": __doc__, "themes": D}, open("data/lineup.json", "w"), ensure_ascii=False, indent=1); print({k: len(v) for k, v in D.items()})
