"""Build GreenPress plant seed data v0.1 from extension sources + Houseplant Care 365 sheet.

Usage: python3 -I build_seed.py <path-to-xlsx> <out-dir>
"""
import csv, json, re, sys
import openpyxl

XLSX, OUT = sys.argv[1], sys.argv[2]

# ---------------------------------------------------------------- sources
SOURCES = {
    "uga_b1318": {
        "title": "Growing Indoor Plants with Success (Bulletin 1318), Table 3",
        "author": "Bodie V. Pennisi", "publisher": "University of Georgia Cooperative Extension",
        "year": "reviewed 2022", "url": "https://fieldreport.caes.uga.edu/wp-content/uploads/2025/08/B-1318_6.pdf",
        "grade": "A", "used_for": "per-species light, temperature, humidity and watering codes; light-tier foot-candle ranges"},
    "uf_rh917": {
        "title": "Light and Fertilizer Recommendations for the Interior Maintenance of Acclimatized Foliage Plants (RH-91-7)",
        "author": "C.A. Conover, R.T. Poole, R.W. Henley", "publisher": "University of Florida IFAS, CFREC-Apopka",
        "year": "c. 1991", "url": "https://mrec.ifas.ufl.edu/Foliage/Resrpts/rh_91_7.htm",
        "grade": "A", "used_for": "per-species minimum interior light (ft-c); 12-18 h/day lighting note"},
    "ncsu_toolbox": {
        "title": "Extension Gardener Plant Toolbox", "author": "NC State Extension",
        "publisher": "North Carolina State University", "year": "accessed 2026-11-16",
        "url": "https://plants.ces.ncsu.edu/", "grade": "A",
        "used_for": "per-species light exposure category for species missing from UGA table"},
    "msu_dli_2019": {
        "title": "DLI \"Requirements\" (Technically Speaking)", "author": "Erik Runkle",
        "publisher": "Michigan State University / GPN", "year": "2019",
        "url": "https://www.canr.msu.edu/floriculture/uploads/files/dli requirements.pdf", "grade": "A",
        "used_for": "target DLI by crop type: foliage plants 6-10, leafy greens and herbs 12+"},
    "msu_sensor_2012": {
        "title": "Which Light Sensor Should I Use?", "author": "Erik Runkle",
        "publisher": "Michigan State University / GPN", "year": "2012",
        "url": "https://www.canr.msu.edu/uploads/resources/pdfs/light-units-and-sensors.pdf", "grade": "A",
        "used_for": "sunlight conversion: 1 umol/m2/s = 5.0 ft-c = 54 lux"},
    "hc365": {
        "title": "125 Houseplant Care Sheet (Houseplant Care 365, Airtable export)", "author": "Houseplant Care 365",
        "publisher": "user-provided spreadsheet", "year": "n/a", "url": "", "grade": "B",
        "used_for": "minimum temperature, fertilizing frequency, growth form (secondary source; licence to be confirmed)"},
    "jp_mybest_2026": {"title": "寝室向けの観葉植物のおすすめ人気ランキング", "publisher": "マイベスト", "year": "2026-11-10",
        "url": "https://my-best.com/17125", "grade": "market", "used_for": "JP market evidence"},
    "jp_rankking_2025": {"title": "大型観葉植物の人気おすすめランキング19選", "publisher": "ランク王", "year": "2025-06-23",
        "url": "https://rank-king.jp/article/29942", "grade": "market", "used_for": "JP market evidence"},
    "cn_pconline_2026": {"title": "适合新手的植物室内盆栽有哪些", "publisher": "太平洋电脑网", "year": "2026-08-02",
        "url": "https://best.pconline.com.cn/guide/77740.html", "grade": "market", "used_for": "CN market evidence"},
    "cn_smzdm_2026": {"title": "别只看颜值！选对大型室内绿植", "publisher": "什么值得买", "year": "2026-02-06",
        "url": "https://post.smzdm.com/p/aogznvor", "grade": "market", "used_for": "CN market evidence"},
    "eu_livingetc_2025": {"title": "What Were the Most Popular Houseplants in 2025?",
        "author": "Amiya Baratan, quoting Plants & Flowers Foundation Holland", "publisher": "Livingetc", "year": "2025-12-30",
        "url": "https://www.livingetc.com/advice/most-loved-houseplants-of-2025", "grade": "market", "used_for": "EU market evidence"},
}

# ---------------------------------------------------------------- light model
FC_TO_MOL_12H = 12 * 3600 / 5.0 / 1e6        # ft-c -> mol/m2/day at 12 h (msu_sensor_2012, uf_rh917)
# UGA Table 3: tier -> (minimum ft-c lower bound, preferred ft-c low, preferred ft-c high or None)
UGA_TIERS = {4: (25, 75, 200), 3: (75, 200, 500), 2: (150, 500, 1000), 1: (1000, 1000, None)}
TIER_NAMES = {1: "sunny", 2: "high", 3: "medium", 4: "low"}
NCSU = {"full": 1, "partial": 2, "dappled": 3, "deep": 4}

def r1(x):
    return None if x is None else round(x + 1e-9, 1)

def light_block(tiers, tier_source, conover_fc=None, herb=False):
    tiers = sorted(set(tiers))
    dimmest, brightest = max(tiers), min(tiers)
    ideal_tiers = tiers if len(tiers) == 1 else [t for t in tiers if t != dimmest]
    lo = min(UGA_TIERS[t][1] for t in ideal_tiers) * FC_TO_MOL_12H
    highs = [UGA_TIERS[t][2] for t in ideal_tiers]
    hi = None if None in highs else max(highs) * FC_TO_MOL_12H
    ideal_src = "tier_rule_v1"
    if herb:
        lo, hi, ideal_src = 12.0, None, "msu_dli_2019"
    if conover_fc:
        dmin, dmin_src = conover_fc * FC_TO_MOL_12H, "uf_rh917"
    else:
        dmin, dmin_src = UGA_TIERS[dimmest][0] * FC_TO_MOL_12H, "tier_rule_v1"
    return {
        "tiers": [TIER_NAMES[t] for t in tiers], "tier_source": tier_source,
        "dli_min": r1(dmin), "dli_min_source": dmin_src,
        "dli_ideal_low": r1(lo), "dli_ideal_high": r1(hi), "dli_ideal_source": ideal_src,
        "direct_sun_ok": brightest == 1,
    }

WATER_DAYS = {1: 5, 2: 7, 3: 14}            # assumption_v1, corrected per pot by user feedback
WATER_NAMES = {1: "keep_moist", 2: "surface_dry", 3: "mostly_dry"}
HUM = {1: "high", 2: "average", 3: "low"}
TEMP = {1: "cool", 2: "average", 3: "warm"}

# ---------------------------------------------------------------- species
# (id, scientific, rank, zh, ja, en, category, markets, market_evidence,
#  light_src, tiers, conover_fc, T, H, W, hc365_name)
U, N = "uga_b1318", "ncsu_toolbox"
P = [
 ("aglaonema", "Aglaonema spp.", "genus", "粗肋草（万年青）", "アグラオネマ", "Chinese evergreen", "foliage", "CN US", "", U, [3,4], 75, 2, 2, 2, None),
 ("aloe-vera", "Aloe vera", "species", "芦荟", "アロエ・ベラ", "Aloe vera", "succulent", "CN JP US EU", "cn_pconline_2026", U, [1], None, 3, 3, 3, "Aloe vera"),
 ("aspidistra-elatior", "Aspidistra elatior", "species", "一叶兰（蜘蛛抱蛋）", "ハラン", "Cast-iron plant", "foliage", "JP US EU", "", U, [3,4], None, 2, 3, 2, "Aspidistra elatior 'Milky Way'"),
 ("asplenium-nidus", "Asplenium nidus", "species", "鸟巢蕨", "アスプレニウム", "Bird's nest fern", "fern", "CN JP US", "", U, [3], None, 2, 2, 1, "Asplenium nidus"),
 ("adiantum-raddianum", "Adiantum raddianum", "species", "铁线蕨", "アジアンタム", "Maidenhair fern", "fern", "JP US EU", "", U, [2,3], None, 2, 1, 1, "Adiantum raddianum"),
 ("beaucarnea-recurvata", "Beaucarnea recurvata", "species", "酒瓶兰", "トックリラン", "Ponytail palm", "succulent", "CN JP US", "", U, [1], 225, 2, 3, 3, "Beaucarnea recurvata"),
 ("schefflera-arboricola", "Heptapleurum arboricola", "species", "鹅掌藤（鸭脚木）", "シェフレラ", "Dwarf umbrella tree", "foliage", "CN JP US EU", "cn_smzdm_2026", U, [2,3], 150, 2, 2, 2, None),
 ("calathea", "Goeppertia spp. (Calathea)", "genus", "竹芋", "カラテア", "Calathea", "foliage", "CN US EU", "eu_livingetc_2025", U, [2,3], 150, 2, 2, 1, None),
 ("goeppertia-orbifolia", "Goeppertia orbifolia", "species", "青苹果竹芋", "カラテア・オルビフォリア", "Calathea orbifolia", "foliage", "CN US EU", "", N, [NCSU["partial"]], None, None, None, 1, None),
 ("chamaedorea-elegans", "Chamaedorea elegans", "species", "袖珍椰子", "テーブルヤシ", "Parlor palm", "palm", "CN JP US EU", "jp_mybest_2026", U, [3,4], 75, 2, 2, 2, None),
 ("chlorophytum-comosum", "Chlorophytum comosum", "species", "吊兰", "オリヅルラン", "Spider plant", "foliage", "CN JP US EU", "cn_pconline_2026", U, [2,3], None, 2, 2, 1, "Chlorophytum comosum"),
 ("dypsis-lutescens", "Dypsis lutescens", "species", "散尾葵", "アレカヤシ", "Areca palm", "palm", "CN JP US EU", "jp_rankking_2025", U, [2,3], None, 2, 2, 1, None),
 ("clivia-miniata", "Clivia miniata", "species", "君子兰", "クンシラン", "Clivia", "flowering", "CN JP", "", U, [2], None, 2, 2, 2, None),
 ("codiaeum-variegatum", "Codiaeum variegatum", "species", "变叶木", "クロトン", "Croton", "foliage", "CN JP US", "", U, [1], 150, 2, 1, 1, None),
 ("coffea-arabica", "Coffea arabica", "species", "咖啡树", "コーヒーの木", "Coffee plant", "foliage", "JP US EU", "", U, [2], None, 2, 2, 2, None),
 ("crassula-ovata", "Crassula ovata", "species", "玉树（燕子掌）", "金のなる木（カゲツ）", "Jade plant", "succulent", "CN JP US EU", "", U, [2,3], None, 2, 2, 2, "Crassula ovata 'Crosby's Compact'"),
 ("dieffenbachia", "Dieffenbachia spp.", "genus", "花叶万年青", "ディフェンバキア", "Dumb cane", "foliage", "CN US", "", U, [2,3], 150, 2, 2, 2, None),
 ("dracaena-fragrans", "Dracaena fragrans", "species", "香龙血树（巴西木）", "幸福の木（ドラセナ・マッサンゲアナ）", "Corn plant", "foliage", "CN JP US EU", "cn_smzdm_2026", U, [2,3], 150, 2, 2, 2, None),
 ("dracaena-marginata", "Dracaena marginata", "species", "千年木（红边龙血树）", "ドラセナ・コンシンネ", "Dragon tree", "foliage", "CN JP US EU", "", U, [2,3,4], 150, 2, 2, 2, None),
 ("dracaena-trifasciata", "Dracaena trifasciata", "species", "虎尾兰（虎皮兰）", "サンスベリア", "Snake plant", "succulent", "CN JP US EU", "cn_pconline_2026 cn_smzdm_2026 jp_mybest_2026 jp_rankking_2025", U, [2,3,4], None, 2, 3, 3, "Dracaena trifasciata"),
 ("epipremnum-aureum", "Epipremnum aureum", "species", "绿萝", "ポトス", "Golden pothos", "foliage", "CN JP US EU", "cn_pconline_2026 jp_mybest_2026", U, [2,3,4], 75, 2, 2, 2, "Epipremnum aureum"),
 ("euphorbia-milii", "Euphorbia milii", "species", "虎刺梅（铁海棠）", "ハナキリン", "Crown of thorns", "succulent", "CN JP", "", U, [1], None, 2, 2, 3, "Euphorbia milii"),
 ("fatsia-japonica", "Fatsia japonica", "species", "八角金盘", "ヤツデ", "Japanese aralia", "foliage", "CN JP EU", "", U, [3,4], None, 1, 2, 2, None),
 ("ficus-benjamina", "Ficus benjamina", "species", "垂叶榕", "ベンジャミン", "Weeping fig", "foliage", "CN JP US EU", "jp_mybest_2026 jp_rankking_2025", U, [1,2,3], 150, 2, 2, 2, None),
 ("ficus-elastica", "Ficus elastica", "species", "橡皮树", "フィカス・エラスティカ（インドゴムノキ）", "Rubber plant", "foliage", "CN JP US EU", "cn_smzdm_2026", U, [1,2,3], None, 2, 2, 2, "Ficus elastica 'Variegata'"),
 ("ficus-lyrata", "Ficus lyrata", "species", "琴叶榕", "フィカス・リラータ（カシワバゴムノキ）", "Fiddle-leaf fig", "foliage", "CN JP US EU", "cn_smzdm_2026", U, [1,2,3], 150, 2, 2, 2, "Ficus lyrata"),
 ("ficus-microcarpa", "Ficus microcarpa", "species", "榕树（人参榕）", "ガジュマル", "Chinese banyan", "foliage", "CN JP", "jp_mybest_2026", N, [NCSU["full"], NCSU["partial"]], None, None, None, 2, None),
 ("fittonia", "Fittonia albivenis", "species", "网纹草", "フィットニア", "Nerve plant", "foliage", "CN JP US", "", U, [2,3], None, 2, 1, 1, "Fittonia albivenis"),
 ("haworthia", "Haworthiopsis fasciata", "species", "条纹十二卷", "ハオルチア（十二の巻）", "Zebra haworthia", "succulent", "CN JP US", "", U, [1,2], None, 2, 3, 3, None),
 ("hedera-helix", "Hedera helix", "species", "常春藤", "ヘデラ（アイビー）", "English ivy", "foliage", "CN JP US EU", "cn_pconline_2026", U, [2,3], 150, 1, 2, 2, "Hedera helix"),
 ("howea-forsteriana", "Howea forsteriana", "species", "荷威椰子", "ケンチャヤシ", "Kentia palm", "palm", "JP US EU", "", U, [2,3,4], 150, 2, 2, 2, None),
 ("hoya-carnosa", "Hoya carnosa", "species", "球兰", "ホヤ・カルノーサ", "Wax plant", "foliage", "CN JP US EU", "", U, [2,3], None, 2, 2, 2, "Hoya carnosa"),
 ("hoya-kerrii", "Hoya kerrii", "species", "心叶球兰", "ホヤ・ケリー", "Sweetheart hoya", "succulent", "CN JP US EU", "", U, [2], None, 2, 2, 2, "Hoya kerrii"),
 ("kalanchoe-blossfeldiana", "Kalanchoe blossfeldiana", "species", "长寿花", "カランコエ", "Flaming Katy", "flowering", "CN JP EU", "", U, [1,2], None, 2, 2, 2, None),
 ("maranta-leuconeura", "Maranta leuconeura", "species", "豹纹竹芋", "マランタ", "Prayer plant", "foliage", "CN US EU", "", U, [2,3], None, 2, 2, 2, "Maranta leuconeura v. kerchoveana"),
 ("monstera-deliciosa", "Monstera deliciosa", "species", "龟背竹", "モンステラ", "Monstera", "foliage", "CN JP US EU", "cn_pconline_2026 cn_smzdm_2026 eu_livingetc_2025", U, [2,3,4], None, 2, 2, 2, "Monstera deliciosa"),
 ("nephrolepis-exaltata", "Nephrolepis exaltata", "species", "波士顿蕨", "ネフロレピス", "Boston fern", "fern", "CN JP US EU", "", U, [2,3], 150, 2, 1, 2, None),
 ("peperomia-obtusifolia", "Peperomia obtusifolia", "species", "豆瓣绿", "ペペロミア・オブツシフォリア", "Baby rubber plant", "foliage", "CN JP US", "", U, [2,3], None, 2, 2, 2, "Peperomia obtusifolia 'Variegata'"),
 ("peperomia-caperata", "Peperomia caperata", "species", "皱叶椒草", "ペペロミア・カペラータ", "Emerald ripple peperomia", "foliage", "CN JP US", "", U, [2,3], None, 2, 2, 2, "Peperomia caperata"),
 ("philodendron-hederaceum", "Philodendron hederaceum", "species", "心叶蔓绿绒", "フィロデンドロン・オキシカルジウム", "Heartleaf philodendron", "foliage", "CN JP US EU", "", U, [2,3,4], 75, 2, 2, 2, "Philodendron hederaceum"),
 ("thaumatophyllum-bipinnatifidum", "Thaumatophyllum bipinnatifidum", "species", "春羽", "セローム", "Lacy tree philodendron", "foliage", "CN JP US", "", U, [2,3,4], None, 2, 2, 2, None),
 ("pilea-cadierei", "Pilea cadierei", "species", "冷水花", "ピレア・カディエレイ", "Aluminum plant", "foliage", "CN JP", "", U, [2,3], None, 2, 1, 1, "Pilea cadierei 'Variegata'"),
 ("polyscias-fruticosa", "Polyscias fruticosa", "species", "南洋参", "ポリシャス", "Ming aralia", "foliage", "JP US", "jp_rankking_2025", U, [2,3], None, 2, 2, 2, None),
 ("radermachera-sinica", "Radermachera sinica", "species", "幸福树（菜豆树）", "ステレオスペルマム", "China doll", "foliage", "CN JP", "", "uf_rh917", [2], 225, None, None, None, None),
 ("rhapis-excelsa", "Rhapis excelsa", "species", "棕竹", "カンノンチク", "Lady palm", "palm", "CN JP", "", U, [2,3], None, 2, 2, 2, None),
 ("saintpaulia", "Streptocarpus sect. Saintpaulia", "genus", "非洲紫罗兰", "セントポーリア", "African violet", "flowering", "CN JP US EU", "", U, [2,3], None, 2, 2, 1, "Streptocarpus ionantha"),
 ("schlumbergera-truncata", "Schlumbergera truncata", "species", "蟹爪兰", "シャコバサボテン", "Christmas cactus", "succulent", "CN JP US EU", "", U, [2,3], None, 2, 2, 2, "Schlumbergera truncata"),
 ("scindapsus-pictus", "Scindapsus pictus", "species", "银星绿萝", "スキンダプサス", "Satin pothos", "foliage", "CN JP US", "", U, [3], None, 2, 2, 2, "Scindapsus pictus 'Silvery Anne'"),
 ("spathiphyllum", "Spathiphyllum spp.", "genus", "白掌（一帆风顺）", "スパティフィラム", "Peace lily", "foliage", "CN JP US EU", "cn_pconline_2026", U, [2,3], None, 2, 2, 1, "Spathiphyllum wallisii"),
 ("syngonium-podophyllum", "Syngonium podophyllum", "species", "合果芋", "シンゴニウム", "Arrowhead plant", "foliage", "CN JP US", "", U, [2,3,4], 75, 2, 2, 2, "Syngonium podophyllum albo-variegatum 'Marble'"),
 ("tillandsia", "Tillandsia spp.", "genus", "空气凤梨", "エアプランツ（チランジア）", "Air plant", "bromeliad", "CN JP US EU", "jp_mybest_2026", U, [2], None, 2, 2, 2, "Tillandsia ionantha"),
 ("yucca-gigantea", "Yucca gigantea", "species", "象脚丝兰（荷兰铁）", "ユッカ", "Spineless yucca", "foliage", "CN JP EU", "jp_mybest_2026", U, [2], None, 2, 3, 2, None),
 ("agave", "Agave spp.", "genus", "龙舌兰", "アガベ", "Agave", "succulent", "CN JP US", "", U, [1], None, 2, 2, 2, None),
 ("echeveria", "Echeveria spp.", "genus", "拟石莲花", "エケベリア", "Echeveria", "succulent", "CN JP US", "", U, [1,2], None, 2, 3, 3, None),
 ("platycerium-bifurcatum", "Platycerium bifurcatum", "species", "鹿角蕨", "ビカクシダ", "Staghorn fern", "fern", "CN JP US", "", U, [2,3], None, 2, 2, 2, "Platycerium bifurcatum"),
 ("ardisia-crenata", "Ardisia crenata", "species", "朱砂根（富贵籽）", "マンリョウ", "Coral berry", "flowering", "CN JP", "", U, [2,3], None, 2, 2, 1, "Ardisia crenata"),
 ("citrus-microcarpa", "Citrus × microcarpa", "species", "四季橘", "シキキツ（カラマンシー）", "Calamondin", "flowering", "CN JP US", "", U, [1,2], None, 1, 2, 2, None),
 ("hibiscus-rosa-sinensis", "Hibiscus rosa-sinensis", "species", "朱槿（扶桑）", "ハイビスカス", "Chinese hibiscus", "flowering", "CN JP", "", U, [1], None, 2, 2, 2, None),
 ("pelargonium-hortorum", "Pelargonium × hortorum", "species", "天竺葵", "ゼラニウム", "Geranium", "flowering", "CN JP EU", "", U, [1,2], None, 1, 2, 2, None),
 ("euphorbia-pulcherrima", "Euphorbia pulcherrima", "species", "一品红", "ポインセチア", "Poinsettia", "flowering", "CN JP US EU", "", U, [1,2], None, 2, 2, 2, None),
 ("araucaria-heterophylla", "Araucaria heterophylla", "species", "南洋杉", "シマナンヨウスギ（アラウカリア）", "Norfolk Island pine", "foliage", "CN JP US EU", "", U, [2,3], 150, 2, 2, 1, None),
 ("ceropegia-woodii", "Ceropegia woodii", "species", "爱之蔓", "ハートカズラ", "String of hearts", "succulent", "CN JP US EU", "", U, [2,3], None, 2, 2, 2, "Ceropegia linearis subsp. woodii 'Variegata'"),
 ("begonia-rex", "Begonia Rex Cultorum Group", "group", "蟆叶秋海棠", "レックスベゴニア", "Rex begonia", "foliage", "CN JP US EU", "", U, [2,3], None, 2, 2, 2, None),
 ("phalaenopsis", "Phalaenopsis spp.", "genus", "蝴蝶兰", "コチョウラン", "Moth orchid", "orchid", "CN JP US EU", "", N, [NCSU["dappled"], NCSU["deep"]], None, None, None, 2, "Phalaenopsis sp."),
 ("zamioculcas-zamiifolia", "Zamioculcas zamiifolia", "species", "金钱树（雪铁芋）", "ザミオクルカス", "ZZ plant", "foliage", "CN JP US EU", "", N, [NCSU["partial"], NCSU["deep"]], None, None, None, 3, "Zamioculcas zamiifolia"),
 ("dracaena-sanderiana", "Dracaena sanderiana", "species", "富贵竹", "ミリオンバンブー", "Lucky bamboo", "foliage", "CN JP US", "", N, [NCSU["dappled"], NCSU["deep"]], None, None, None, 1, None),
 ("pachira-aquatica", "Pachira aquatica", "species", "发财树", "パキラ", "Money tree", "foliage", "CN JP US", "cn_smzdm_2026 jp_mybest_2026", N, [NCSU["partial"]], None, None, None, 2, "Pachira aquatica 'Variegata'"),
 ("pilea-peperomioides", "Pilea peperomioides", "species", "镜面草", "ピレア・ペペロミオイデス", "Chinese money plant", "foliage", "CN JP US EU", "", N, [NCSU["dappled"], NCSU["partial"]], None, None, None, 2, "Pilea peperomioides"),
 ("olea-europaea", "Olea europaea", "species", "油橄榄", "オリーブ", "Olive tree", "tree", "JP US EU", "", N, [NCSU["full"]], None, None, None, None, None),
 ("strelitzia-reginae", "Strelitzia reginae", "species", "鹤望兰（天堂鸟）", "ストレリチア・レギネ", "Bird of paradise", "foliage", "CN JP US EU", "cn_smzdm_2026 jp_mybest_2026", N, [NCSU["full"], NCSU["partial"]], None, None, None, 2, None),
 ("strelitzia-nicolai", "Strelitzia nicolai", "species", "大鹤望兰", "ストレリチア・オーガスタ", "Giant bird of paradise", "foliage", "CN JP US EU", "jp_mybest_2026 jp_rankking_2025", N, [NCSU["partial"]], None, None, None, 2, None),
 ("asparagus-setaceus", "Asparagus setaceus", "species", "文竹", "アスパラガス・プルモーサス", "Asparagus fern", "foliage", "CN JP", "", N, [NCSU["dappled"], NCSU["partial"]], None, None, None, 2, None),
 ("alocasia", "Alocasia spp.", "genus", "海芋（滴水观音）", "クワズイモ（アロカシア）", "Alocasia / elephant ear", "foliage", "CN JP US EU", "", N, [NCSU["dappled"], NCSU["partial"]], None, None, None, 1, None),
 ("gardenia-jasminoides", "Gardenia jasminoides", "species", "栀子花", "クチナシ", "Gardenia", "flowering", "CN JP US", "", N, [NCSU["full"], NCSU["partial"], NCSU["dappled"]], None, None, None, 1, None),
 ("jasminum-sambac", "Jasminum sambac", "species", "茉莉花", "マツリカ（ジャスミン）", "Arabian jasmine", "flowering", "CN JP", "", N, [NCSU["full"]], None, None, None, 1, None),
 ("kroenleinia-grusonii", "Kroenleinia grusonii", "species", "金琥", "キンシャチ（金鯱）", "Golden barrel cactus", "succulent", "CN JP US", "", N, [NCSU["full"], NCSU["partial"]], None, None, None, 3, None),
 ("curio-rowleyanus", "Curio rowleyanus", "species", "珍珠吊兰（佛珠）", "グリーンネックレス", "String of pearls", "succulent", "CN JP US EU", "", N, [NCSU["partial"]], None, None, None, 2, "Curio rowleyanus"),
 ("ocimum-basilicum", "Ocimum basilicum", "species", "罗勒", "バジル", "Basil", "herb", "CN JP US EU", "", N, [NCSU["full"], NCSU["partial"]], None, None, None, None, None),
 ("mentha", "Mentha spp.", "genus", "薄荷", "ミント", "Mint", "herb", "CN JP US EU", "", "msu_dli_2019", [1], None, None, None, None, None),
 ("salvia-rosmarinus", "Salvia rosmarinus", "species", "迷迭香", "ローズマリー", "Rosemary", "herb", "CN JP US EU", "", "msu_dli_2019", [1], None, None, None, None, None),
]

# species wanted for the markets but not yet backed by a source we opened
NEEDS_SOURCE = [
 ("ficus-umbellata", "Ficus umbellata", "species", "伞叶榕", "フィカス・ウンベラータ", "Umbrella fig", "foliage", "JP"),
 ("ficus-benghalensis", "Ficus benghalensis", "species", "孟加拉榕", "フィカス・ベンガレンシス", "Banyan fig", "foliage", "JP"),
 ("cojoba-arborea", "Cojoba arborea", "species", "美洲合欢（含羞树）", "エバーフレッシュ", "Ever fresh tree", "foliage", "JP"),
 ("cinnamomum-kotoense", "Cinnamomum kotoense", "species", "平安树（兰屿肉桂）", "ランダイニッケイ", "Lanyu cinnamon", "foliage", "CN"),
 ("hydrocotyle-verticillata", "Hydrocotyle verticillata", "species", "铜钱草", "ウォーターコイン", "Whorled pennywort", "foliage", "CN JP"),
]

HERBS = {"ocimum-basilicum", "mentha", "salvia-rosmarinus"}

# ---------------------------------------------------------------- HC365 sheet
wb = openpyxl.load_workbook(XLSX, data_only=True)
ws = wb.active
rows = list(ws.iter_rows(values_only=True))
H = rows[0]
HC = {r[0]: dict(zip(H, r)) for r in rows[1:] if r and r[0]}
FERT = {"Weekly": 7, "Biweekly": 14, "Monthly": 30, "Bimonthly": 60, "Quarterly": 90, "Twice/year": 180, "Annually": 365}
FORM = {"Trailing/Hanging": "trailing", "Upright": "upright", "Compact": "compact", "Bushy": "bushy",
        "Climbing/Vining": "climbing", "Rosette": "rosette", "Mounding": "mounding", "Caudex": "caudex", "Creeping": "creeping"}

def first(v):
    return str(v).split(",")[0].strip() if v else None

plants, flat = [], []
for (pid, sci, rank, zh, ja, en, cat, mk, ev, lsrc, tiers, cfc, T, Hh, W, hcname) in P:
    light = light_block(tiers, lsrc, cfc, herb=pid in HERBS)
    hc = HC.get(hcname) if hcname else None
    if hcname and not hc:
        raise SystemExit(f"HC365 name not found: {hcname}")
    fert = FERT.get(first(hc["Fertilize Frequency"])) if hc else None
    form = FORM.get(first(hc["Growth Structure"])) if hc else None
    tmin = hc["Min Day ºC"] if hc else None
    water_src = None if W is None else ("uga_b1318" if lsrc == U else ("ncsu_toolbox_text_interpreted" if lsrc == N else lsrc))
    care = {
        "water_code": WATER_NAMES.get(W), "water_source": water_src,
        "water_interval_days_base": WATER_DAYS.get(W), "water_interval_method": "assumption_v1" if W else None,
        "humidity": HUM.get(Hh), "temperature_class": TEMP.get(T),
        "temp_min_c": tmin, "fertilize_days": fert, "growth_form": form,
        "hc365_match": hcname,
        "turn_pot_reminder": form in ("upright", "bushy") if form else None,
    }
    missing = [k for k in ("water_code",) if care[k] is None]
    status = "ready" if not missing else "partial"
    rec = {
        "id": pid, "scientific_name": sci, "rank": rank,
        "names": {"zh": zh, "ja": ja, "en": en}, "names_review": "pending_native_review",
        "category": cat, "markets": mk.split(), "market_evidence": ev.split(),
        "light": light, "care": care, "status": status,
    }
    plants.append(rec)
    flat.append({
        "id": pid, "status": status, "scientific_name": sci, "rank": rank, "zh": zh, "ja": ja, "en": en,
        "category": cat, "markets": mk, "market_evidence": ev,
        "light_tiers": "/".join(light["tiers"]), "light_source": lsrc,
        "dli_min": light["dli_min"], "dli_min_source": light["dli_min_source"],
        "dli_ideal_low": light["dli_ideal_low"], "dli_ideal_high": light["dli_ideal_high"] if light["dli_ideal_high"] is not None else "no cap",
        "dli_ideal_source": light["dli_ideal_source"], "direct_sun_ok": light["direct_sun_ok"],
        "water_code": care["water_code"], "water_interval_days_base": care["water_interval_days_base"],
        "humidity": care["humidity"], "temperature_class": care["temperature_class"],
        "temp_min_c (HC365)": tmin, "fertilize_days (HC365)": fert, "growth_form (HC365)": form,
        "turn_pot_reminder": care["turn_pot_reminder"],
    })

for (pid, sci, rank, zh, ja, en, cat, mk) in NEEDS_SOURCE:
    plants.append({"id": pid, "scientific_name": sci, "rank": rank, "names": {"zh": zh, "ja": ja, "en": en},
                   "names_review": "pending_native_review", "category": cat, "markets": mk.split(),
                   "market_evidence": [], "light": None, "care": None, "status": "needs_source"})
    flat.append({"id": pid, "status": "needs_source", "scientific_name": sci, "rank": rank, "zh": zh, "ja": ja, "en": en,
                 "category": cat, "markets": mk})

light_model = {
    "version": "tier_rule_v1",
    "constants": {"ftc_per_umol_sunlight": 5.0, "lux_per_umol_sunlight": 54, "photoperiod_h": 12,
                  "mol_per_day_per_ftc": round(FC_TO_MOL_12H, 5),
                  "sources": ["msu_sensor_2012", "uf_rh917"]},
    "tiers": {TIER_NAMES[t]: {"uga_min_ftc": v[0], "uga_preferred_ftc": [v[1], v[2]],
                              "dli_survive": r1(v[0] * FC_TO_MOL_12H),
                              "dli_preferred": [r1(v[1] * FC_TO_MOL_12H), r1(v[2] * FC_TO_MOL_12H) if v[2] else None]}
              for t, v in UGA_TIERS.items()},
    "rules": [
        "dli_min = UF RH-91-7 species minimum (ft-c x 12 h) when listed, else the survive value of the dimmest listed tier",
        "dli_ideal = union of preferred bands of the listed tiers, leaving out the dimmest tier when 2+ tiers are listed",
        "herbs: dli_ideal_low = 12 (MSU, leafy greens and herbs 12+)",
        "NCSU light categories map to tiers: full sun=sunny, partial shade=high, dappled=medium, deep shade=low",
    ],
}

out = {"schema_version": "0.1", "generated": "2026-11-16", "light_model": light_model,
       "sources": SOURCES, "plants": plants}
with open(f"{OUT}/plants_seed_v0.1.json", "w", encoding="utf-8") as f:
    json.dump(out, f, ensure_ascii=False, indent=2)

cols = list(flat[0].keys())
with open(f"{OUT}/plants_seed_v0.1.csv", "w", encoding="utf-8-sig", newline="") as f:
    w = csv.DictWriter(f, fieldnames=cols)
    w.writeheader()
    for row in flat:
        w.writerow({c: row.get(c, "") for c in cols})

from collections import Counter
print("plants", len(plants), Counter(p["status"] for p in plants))
print("markets", Counter(m for p in plants for m in p["markets"]))
print(json.dumps(light_model["tiers"], ensure_ascii=False))
for p in plants:
    if p["light"]:
        L = p["light"]
        print(f'{p["id"]:30} {"/".join(L["tiers"]):22} min {L["dli_min"]:>4} ({L["dli_min_source"]:12}) ideal {L["dli_ideal_low"]}-{L["dli_ideal_high"]}')
