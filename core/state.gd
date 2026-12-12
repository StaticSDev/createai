extends Node
## State (autoload) — V3. Состояние, формулы, экономика, сейв.
## Модель: params_b задаётся свободно 0.001B (1M) .. 100000B (100T), лог-шкала.
## Всё производное (работа/RAM/цена/качество/доход) считается по формулам ниже.

signal changed
signal logged(text: String, color: String)

const SAVE_PATH := "user://save_v3.json"

const PRESETS := {
	"gpu1": {"name": "GPU-узел RTX 4090 ×4", "cost": 4500, "desc": "Четыре народных карты. Дёшево, горячо, сердито."},
	"gpu2": {"name": "H100-кластер ×8 NVLink", "cost": 26000, "desc": "Серьёзный машинный зал в одной стойке. Требует охлаждения."},
	"gpu3": {"name": "TPU Pod v5p", "cost": 95000, "req": "distributed", "req_text": "нужно исследование «Распределённое обучение»", "desc": "Монстр для больших моделей. Обучает в разы быстрее."},
	"cpu": {"name": "Data-узел 128 ядер + 1 ТБ RAM", "cost": 1900, "desc": "Готовит датасеты: +20% к скорости за каждые 128 ядер."},
	"store": {"name": "NVMe-хранилище · 400 ТБ", "cost": 3200, "desc": "Качество моделей: +4% за 8 ТБ (до +28%)."},
	"cool": {"name": "Чиллер + кондиционеры зала", "cost": 2400, "desc": "Снимает ~14°C с зала под нагрузкой."},
	"gen": {"name": "Генератор + линия 10 кВт", "cost": 5200, "desc": "+10 кВт к мощности зала."},
	"net": {"name": "InfiniBand-сеть 400 Гбит/с", "cost": 7200, "desc": "Синхронизация узлов: +15% к обучению за штуку (до +60%)."},
}
const GPU_OPTS := {
	"none": {"name": "Без GPU (CPU-only)", "short": "CPU-only", "cost": 0, "tf": 25.0, "power": 0.3, "heat": 0.08, "kind": "cpu"},
	"rtx2": {"name": "RTX 4090 ×2", "short": "RTX4090×2", "cost": 2200, "tf": 165.0, "power": 1.3, "heat": 0.55, "kind": "gpu"},
	"rtx4": {"name": "RTX 4090 ×4", "short": "RTX4090×4", "cost": 4200, "tf": 330.0, "power": 2.6, "heat": 1.0, "kind": "gpu"},
	"rtx8": {"name": "RTX 4090 ×8", "short": "RTX4090×8", "cost": 8200, "tf": 660.0, "power": 5.0, "heat": 1.6, "kind": "gpu"},
	"h1004": {"name": "H100 ×4 NVLink", "short": "H100×4", "cost": 16000, "tf": 820.0, "power": 4.2, "heat": 1.25, "kind": "gpu"},
	"h1008": {"name": "H100 ×8 NVLink", "short": "H100×8", "cost": 30000, "tf": 1650.0, "power": 8.5, "heat": 1.9, "kind": "gpu"},
	"tpu1": {"name": "TPU v5e ×1", "short": "TPU×1", "cost": 14000, "tf": 700.0, "power": 3.0, "heat": 0.9, "kind": "tpu", "req": "distributed"},
	"tpu4": {"name": "TPU Pod ×4", "short": "TPU×4", "cost": 52000, "tf": 2800.0, "power": 9.0, "heat": 1.6, "kind": "tpu", "req": "tpu_fabric"},
}
const CPU_OPTS := {
	"c4": {"name": "CPU 4 ядра", "cost": 120, "cores": 4, "power": 0.15},
	"c16": {"name": "CPU 16 ядер", "cost": 300, "cores": 16, "power": 0.3},
	"c64": {"name": "CPU 64 ядра", "cost": 1100, "cores": 64, "power": 0.7},
	"c128": {"name": "CPU 128 ядер", "cost": 2400, "cores": 128, "power": 1.2},
}
const RAM_OPTS := {
	"r128": {"name": "RAM 128 ГБ", "cost": 250, "gb": 128, "power": 0.1},
	"r512": {"name": "RAM 512 ГБ", "cost": 900, "gb": 512, "power": 0.2},
	"r2048": {"name": "RAM 2 ТБ", "cost": 3200, "gb": 2048, "power": 0.5},
	"r8192": {"name": "RAM 8 ТБ", "cost": 11000, "gb": 8192, "power": 1.2},
	"r65536": {"name": "RAM 64 ТБ", "cost": 78000, "gb": 65536, "power": 3.2, "req": "gen4"},
	"r1048576": {"name": "RAM 1 ПБ", "cost": 980000, "gb": 1048576, "power": 16.0, "req": "gen5"},
}
const NVME_OPTS := {
	"nv0": {"name": "NVMe нет", "cost": 0, "tb": 0, "power": 0.0},
	"nv2": {"name": "NVMe 2 ТБ", "cost": 350, "tb": 2, "power": 0.05},
	"nv8": {"name": "NVMe 8 ТБ", "cost": 1200, "tb": 8, "power": 0.1},
	"nv32": {"name": "NVMe 32 ТБ", "cost": 4200, "tb": 32, "power": 0.25},
	"nv128": {"name": "NVMe 128 ТБ", "cost": 14000, "tb": 128, "power": 0.6},
}
const COOL_OPTS := {
	"air": {"name": "Воздух (вентиляторы)", "cost": 0, "heat_mult": 1.0, "cool_bonus": 0.0, "power": 0.0},
	"liquid": {"name": "Жидкостное (СЖО)", "cost": 1800, "heat_mult": 0.55, "cool_bonus": 4.0, "power": 0.4, "req": "liquid_ops"},
	"immersion": {"name": "Иммерсионное", "cost": 4500, "heat_mult": 0.3, "cool_bonus": 9.0, "power": 0.9, "req": "gen4"},
}
const NET_OPTS := {
	"none": {"name": "Встроенный Ethernet", "cost": 0, "bonus": 0.0, "power": 0.05},
	"eth25": {"name": "25 Гбит/с", "cost": 300, "bonus": 0.05, "power": 0.15},
	"ib400": {"name": "InfiniBand 400 Гбит/с", "cost": 6500, "bonus": 0.15, "power": 0.7},
}
const PSU_OPTS := {
	"none": {"name": "Обычное питание", "cost": 0, "kw": 0.0},
	"line10": {"name": "Линия +10 кВт в зал", "cost": 2000, "kw": 10.0},
}
const PART_CATS := {"case": "Корпуса", "gpu": "Видеокарты", "mb": "Материнские платы", "cpu": "Процессоры", "ram": "Оперативная память", "psu": "Блоки питания", "cooler": "Охлаждение", "nvme": "Накопители", "router": "Сеть и кабели"}
const PARTS := {
	"case_atx": {"cat": "case", "name": "Корпус ATX Meshify", "cost": 140, "gpu_slots": 2, "power": 0.05, "desc": "2 видеокарты, хороший продув."},
	"case_tower": {"cat": "case", "name": "Корпус Tower XL", "cost": 420, "gpu_slots": 4, "power": 0.08, "desc": "4 видеокарты, место под СЖО."},
	"case_rack": {"cat": "case", "name": "Шасси стоечное 4U", "cost": 980, "gpu_slots": 8, "power": 0.15, "desc": "8 GPU в одну стойку."},
	"gpu_4070": {"cat": "gpu", "name": "RTX 4070 12 ГБ", "cost": 650, "tf": 48.0, "power": 0.25, "heat": 0.22, "kind": "gpu", "desc": "Народная карта для первых моделей."},
	"gpu_4090": {"cat": "gpu", "name": "RTX 4090 24 ГБ", "cost": 1750, "tf": 85.0, "power": 0.55, "heat": 0.38, "kind": "gpu", "desc": "Флагман потребительского сегмента."},
	"gpu_h100": {"cat": "gpu", "name": "H100 80 ГБ SXM", "cost": 9200, "tf": 215.0, "power": 1.15, "heat": 0.62, "kind": "gpu", "desc": "Профессиональный ускоритель data-центров."},
	"gpu_tpu5e": {"cat": "gpu", "name": "TPU v5e модуль", "cost": 6800, "tf": 330.0, "power": 1.4, "heat": 0.5, "kind": "tpu", "req": "distributed", "desc": "Тензорный модуль Google."},
	"mb_b650": {"cat": "mb", "name": "Материнская плата B650 ATX", "cost": 190, "pcie": 2, "ram_slots": 4, "power": 0.1, "desc": "2 PCIe и 4 слота RAM — стартовая."},
	"mb_eatx": {"cat": "mb", "name": "Материнская плата E-ATX Workstation", "cost": 640, "pcie": 4, "ram_slots": 8, "power": 0.18, "desc": "4 PCIe и 8 слотов RAM."},
	"mb_server": {"cat": "mb", "name": "Материнская плата Server Dual", "cost": 1550, "pcie": 8, "ram_slots": 16, "power": 0.3, "req": "distributed", "desc": "Стоечная: 8 PCIe, 16 слотов RAM."},
	"pcpu_8": {"cat": "cpu", "name": "CPU 8 ядер", "cost": 220, "cores": 8, "power": 0.12, "desc": "Базовый процессор."},
	"pcpu_32": {"cat": "cpu", "name": "CPU 32 ядра", "cost": 780, "cores": 32, "power": 0.35, "desc": "Рабочая лошадка сборки."},
	"pcpu_128": {"cat": "cpu", "name": "CPU 128 ядер Epyc", "cost": 2600, "cores": 128, "power": 1.1, "desc": "Серверный монстр."},
	"pram_32": {"cat": "ram", "name": "DDR5 32 ГБ", "cost": 95, "gb": 32, "power": 0.03, "desc": "Одна планка памяти."},
	"pram_128": {"cat": "ram", "name": "DDR5 Registered 128 ГБ", "cost": 420, "gb": 128, "power": 0.08, "desc": "Серверная планка RAM."},
	"pram_512": {"cat": "ram", "name": "Модуль RAM 512 ГБ", "cost": 1900, "gb": 512, "power": 0.2, "req": "gen4", "desc": "Плотная память для больших моделей."},
	"ppsu_750": {"cat": "psu", "name": "Блок питания 750 Вт", "cost": 110, "kw": 1.1, "power": 0.02, "desc": "Тянет стартовую сборку."},
	"ppsu_1600": {"cat": "psu", "name": "Блок питания 1600 Вт", "cost": 340, "kw": 2.2, "power": 0.03, "desc": "Держит две RTX 4090 и CPU."},
	"ppsu_3200": {"cat": "psu", "name": "Блок питания 3200 Вт Platinum", "cost": 890, "kw": 4.2, "power": 0.05, "desc": "Питание плотной сборки."},
	"pcool_air": {"cat": "cooler", "name": "Башенное воздушное охлаждение", "cost": 60, "heat_mult": 1.0, "cool_bonus": 0.0, "power": 0.05, "desc": "Тихий воздух, без излишеств."},
	"pcool_liquid": {"cat": "cooler", "name": "СЖО 360 мм", "cost": 240, "heat_mult": 0.55, "cool_bonus": 4.0, "power": 0.25, "req": "liquid_ops", "desc": "Жидкость снимает тепло с GPU."},
	"pcool_oil": {"cat": "cooler", "name": "Иммерсионный бак", "cost": 1200, "heat_mult": 0.3, "cool_bonus": 9.0, "power": 0.6, "req": "gen4", "desc": "Погружное охлаждение."},
	"pnvme_2": {"cat": "nvme", "name": "NVMe SSD 2 ТБ", "cost": 170, "tb": 2, "power": 0.05, "desc": "Системный и датасетный диск."},
	"pnvme_8": {"cat": "nvme", "name": "NVMe SSD 8 ТБ", "cost": 620, "tb": 8, "power": 0.12, "desc": "Большой кэш датасетов: +качество."},
	"prouter": {"cat": "router", "name": "Роутер 10 Гбит/с + свитч", "cost": 260, "net_bonus": 0.08, "power": 0.06, "desc": "Сеть между узлами: +8% к обучению."},
	"pcable": {"cat": "router", "name": "Кабель питания + Ethernet", "cost": 25, "power": 0.0, "desc": "Без него ПК в стойку не воткнуть. Расходник на сборку."},
}
const FAB_NODES := {
	"n7": {"name": "7 нм", "tf_mult": 1.0, "cost_mult": 1.0, "pow_mult": 1.0},
	"n5": {"name": "5 нм", "tf_mult": 1.3, "cost_mult": 1.6, "pow_mult": 0.85, "req": "fab5"},
	"n3": {"name": "3 нм", "tf_mult": 1.75, "cost_mult": 2.6, "pow_mult": 0.7, "req": "fab3"},
	"n2": {"name": "2 нм", "tf_mult": 2.3, "cost_mult": 4.2, "pow_mult": 0.55, "req": "fab2"},
}
const FAB_SCALES := {
	"S": {"cores": 64, "mem": 16},
	"M": {"cores": 128, "mem": 64},
	"L": {"cores": 512, "mem": 256},
	"XL": {"cores": 2048, "mem": 1024},
}
const RENT_OPTS := {
	"aws_g6": {"name": "Amazon EC2 G6e · L4", "provider": "Amazon Web Services", "tf": 220.0, "ram_gb": 192, "rate": 1.1},
	"aws_p5": {"name": "Amazon EC2 P5 · H100 ×8", "provider": "Amazon Web Services", "tf": 1650.0, "ram_gb": 1024, "rate": 7.5},
	"aws_ultra": {"name": "Amazon UltraClusters · H100 ×64", "provider": "Amazon Web Services", "tf": 12000.0, "ram_gb": 8192, "rate": 42.0},
	"gcp_a2": {"name": "Google Compute A2 · A100", "provider": "Google Cloud", "tf": 320.0, "ram_gb": 256, "rate": 1.5},
	"gcp_a3": {"name": "Google Compute A3 · H100 ×8", "provider": "Google Cloud", "tf": 1800.0, "ram_gb": 2048, "rate": 8.4},
	"gcp_tpu": {"name": "Google Cloud TPU v5p Pod", "provider": "Google Cloud", "tf": 6000.0, "ram_gb": 4096, "rate": 26.0, "kind": "tpu"},
	"az_nc": {"name": "Microsoft Azure NC A100 ×4", "provider": "Microsoft Azure", "tf": 900.0, "ram_gb": 512, "rate": 4.4},
	"az_nd": {"name": "Microsoft Azure ND H100 ×8", "provider": "Microsoft Azure", "tf": 1750.0, "ram_gb": 1536, "rate": 8.0},
	"az_max": {"name": "Microsoft Azure HPC Max", "provider": "Microsoft Azure", "tf": 9000.0, "ram_gb": 6144, "rate": 34.0},
}
const STAGE_NAMES := ["Гараж", "Мастерская", "Зал", "Кампус", "Мегацентр"]
const STAGE_CAPS := [12, 36, 108, 216, 432]
const STAGE_RACKS := [2, 6, 18, 18, 18]
const STAGE_POWER := [14.0, 60.0, 180.0, 500.0, 1200.0]
const STAGE_COSTS := [15000, 120000, 900000, 6000000]

const MODEL_TYPES := {
	"chat": {"name": "Чат-бот", "price": 1.0},
	"code": {"name": "Генератор кода", "price": 1.25},
	"image": {"name": "Генератор изображений", "price": 1.5},
	"voice": {"name": "Синтез голоса", "price": 1.1},
	"analyst": {"name": "Аналитик данных", "price": 1.35},
}
const DATASETS := {
	"web": {"name": "Веб-скрейп", "q": 0.62, "cost": 150},
	"wiki": {"name": "Курируемый корпус", "q": 0.84, "cost": 900},
	"synth": {"name": "Синтетика от учителя", "q": 0.95, "cost": 4200},
}
const ARCHS := {
	"rnn": {"name": "Gen1 · MLP/RNN", "work": 0.7, "quality": 0.92, "income": 0.7, "req": ""},
	"transformer": {"name": "Gen2 · Transformer", "work": 1.0, "quality": 1.0, "income": 1.0, "req": "gen2"},
	"moe": {"name": "Gen3 · Mixture of Experts", "work": 1.3, "quality": 1.03, "income": 1.6, "req": "moe"},
	"diffusion": {"name": "Gen4 · Diffusion + SSM", "work": 1.5, "quality": 1.08, "income": 1.9, "req": "gen4"},
	"agi": {"name": "Gen5 · AGI-прототип", "work": 2.2, "quality": 1.12, "income": 2.6, "req": "gen5"},
}
const PREC_OPTS := {
	"fp32": {"name": "FP32", "bytes": 4.0, "speed": 0.55, "q": 1.05},
	"bf16": {"name": "BF16", "bytes": 2.0, "speed": 1.0, "q": 1.0},
	"fp8": {"name": "FP8", "bytes": 1.0, "speed": 1.35, "q": 0.97},
	"int4": {"name": "INT4", "bytes": 0.5, "speed": 1.6, "q": 0.94},
}
const LR_OPTS := {
	"low": {"name": "LR низкий ×0.55", "speed": 0.55, "q": 1.05},
	"std": {"name": "LR стандартный ×1.0", "speed": 1.0, "q": 1.0},
	"high": {"name": "LR высокий ×1.65", "speed": 1.65, "q": 0.94},
}
const BATCH_OPTS := {
	"small": {"name": "Батч малый ×0.8", "speed": 0.8, "q": 1.04},
	"std": {"name": "Батч стандартный", "speed": 1.0, "q": 1.0},
	"large": {"name": "Батч большой ×1.25", "speed": 1.25, "q": 0.96},
}
const RESEARCH := {
	"chip_design": {"name": "Свои чипы", "cost": 8, "branch": "compute", "req": "", "desc": "Открывает фабрику чипов: свои GPU/CPU/RAM на 7 нм."},
	"attention": {"name": "FlashAttention-2", "cost": 6, "branch": "compute", "req": "", "desc": "+25% к скорости обучения."},
	"distributed": {"name": "Распределённое обучение", "cost": 12, "branch": "compute", "req": "attention", "desc": "TPU в конструкторе. GPU ≥3 — ещё +30% к скорости."},
	"tpu_fabric": {"name": "TPU-фабрика", "cost": 22, "branch": "compute", "req": "distributed", "desc": "TPU Pod ×4 и +30% скорости с TPU."},
	"fab5": {"name": "Фаб 5 нм", "cost": 16, "branch": "compute", "req": "chip_design", "desc": "Техпроцесс 5 нм для своих чипов."},
	"fab4": {"name": "Фаб 4 нм", "cost": 24, "branch": "compute", "req": "fab5", "desc": "Техпроцесс 4 нм для своих чипов."},
	"fab3": {"name": "Фабрика 3 нм", "cost": 34, "branch": "compute", "req": "fab4", "desc": "Техпроцесс 3 нм для своих чипов."},
	"fab2": {"name": "Фабрика 2 нм", "cost": 48, "branch": "compute", "req": "fab3", "desc": "Техпроцесс 2 нм — максимум своих чипов."},
	"quant": {"name": "Квантование INT4", "cost": 10, "branch": "efficiency", "req": "", "desc": "GPU −20% энергии, доход от деплоя +15%."},
	"fp8": {"name": "FP8-ядра", "cost": 18, "branch": "efficiency", "req": "quant", "desc": "Ещё −15% энергии и +10% доходу моделей."},
	"liquid_ops": {"name": "СЖО-инфраструктура", "cost": 16, "branch": "efficiency", "req": "quant", "desc": "Жидкостное охлаждение. Зал −4°C."},
	"autotune": {"name": "Авто-тюнинг охлаждения", "cost": 7, "branch": "efficiency", "req": "liquid_ops", "desc": "Температура зала −6°C."},
	"gen2": {"name": "Gen2: Transformer", "cost": 8, "branch": "arch", "req": "", "desc": "Открывает архитектуру Transformer."},
	"lora": {"name": "LoRA и дообучение", "cost": 8, "branch": "arch", "req": "gen2", "desc": "+6% к качеству моделей."},
	"moe": {"name": "Gen3: Mixture of Experts", "cost": 20, "branch": "arch", "req": "gen2", "desc": "Gen3 MoE. Старым моделям доход +80%."},
	"gen4": {"name": "Gen4: Diffusion + SSM", "cost": 34, "branch": "arch", "req": "moe", "desc": "Gen4 и иммерсионное охлаждение."},
	"gen5": {"name": "Gen5: AGI-прототип", "cost": 60, "branch": "arch", "req": "gen4", "desc": "Gen5: двойной доход, максимум качества."},
	"planet_scale": {"name": "Планетарный масштаб", "cost": 50, "branch": "arch", "req": "gen5", "desc": "Модели до 100T параметров без штрафов масштаба."},
	"data_pipe": {"name": "Дата-пайплайны", "cost": 9, "branch": "data", "req": "", "desc": "+4% к качеству всех моделей."},
	"synth_gen": {"name": "Синтетическая генерация данных", "cost": 14, "branch": "data", "req": "data_pipe", "desc": "Синтетика +3% качества и −30% цены."},
	"pricing": {"name": "Динамическое ценообразование", "cost": 9, "branch": "commerce", "req": "", "desc": "+25% к доходу моделей."},
	"enterprise": {"name": "Enterprise-продажи", "cost": 16, "branch": "commerce", "req": "pricing", "desc": "Награды по заказам +50%."},
	"viral": {"name": "Виральность", "cost": 14, "branch": "commerce", "req": "pricing", "desc": "Пользователи растут на 50% быстрее."},
}
const BRANCHES := {"compute": "ВЫЧИСЛЕНИЯ", "efficiency": "ЭФФЕКТИВНОСТЬ", "arch": "АРХИТЕКТУРА МОДЕЛЕЙ", "data": "ДАННЫЕ", "commerce": "КОММЕРЦИЯ"}
const WORKER_ROLES := {
	"ml": {"name": "ML-инженер", "base_cost": 1200, "desc": "+8% скорость обучения и +1% качества за уровень."},
	"devops": {"name": "DevOps", "base_cost": 900, "desc": "−1.5°C в зале за уровень, перегревы реже."},
	"data": {"name": "Data Scientist", "base_cost": 1000, "desc": "+1.5% качества моделей за уровень."},
	"sales": {"name": "Продакт", "base_cost": 800, "desc": "+6% дохода моделей за уровень."},
}
const TIERS := [
	{"at": 0.0, "name": "ГАРАЖ"}, {"at": 15000.0, "name": "СТАРТАП"}, {"at": 80000.0, "name": "ДАТА-ЦЕНТР"},
	{"at": 400000.0, "name": "КЛАСТЕРНЫЙ МАГНАТ"}, {"at": 2000000.0, "name": "ГИПЕРМАСШТАБ"}, {"at": 10000000.0, "name": "КОРПОРАЦИЯ ИИ"},
]

var money: float = 12000.0
var rp: int = 0
var stage: int = 0
var slots_bonus: int = 0
var servers: Array = []
var models: Array = []
var research: Dictionary = {}
var contracts: Array = []
var workers: Array = []
var training: Dictionary = {}
var fab_chips: Array = []
var fab_rd: Dictionary = {}
var parts_stock: Dictionary = {}
var rent_key: String = "aws_g6"
var rent_tf: float = 0.0
var uid_counter: int = 1
var game_time: float = 0.0
var next_contract_at: float = 25.0
var ambient_hot: float = 0.0
var hot_until: float = 0.0
var stats: Dictionary = {"trained": 0, "earned": 0.0, "spent": 0.0}

func _ready() -> void:
	randomize()
	reset_fresh()
	load_save()

func reset_fresh() -> void:
	money = 12000.0
	rp = 0
	stage = 0
	slots_bonus = 0
	servers = []
	models = []
	research = {}
	contracts = []
	workers = []
	training = {}
	fab_chips = []
	fab_rd = {}
	rent_tf = 0.0
	uid_counter = 1
	game_time = 0.0
	next_contract_at = 25.0
	ambient_hot = 0.0
	hot_until = 0.0
	stats = {"trained": 0, "earned": 0.0, "spent": 0.0}
	parts_stock = {}

func log_msg(msg: String, color: String = "") -> void:
	logged.emit(msg, color)

func _changed() -> void:
	changed.emit()

func slots_cap() -> int:
	return int(STAGE_CAPS[stage]) + slots_bonus

func fmt_money(n: int) -> String:
	var sgn = "-" if n < 0 else ""
	var s = str(abs(n))
	var out = ""
	var cnt = 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		cnt += 1
		if cnt % 3 == 0 and i > 0:
			out = " " + out
	return sgn + "$" + out

func fmt_params(b: float) -> String:
	if b < 1.0:
		return "%dM" % int(round(b * 1000.0))
	if b < 1000.0:
		return ("%dB" % int(round(b))) if absf(b - roundf(b)) < 0.05 else ("%.1fB" % b)
	var t = b / 1000.0
	return ("%dT" % int(round(t))) if absf(t - roundf(t)) < 0.05 else ("%.1fT" % t)

func fmt_tokens(b: float) -> String:
	if b < 1.0:
		return "%dM токенов" % int(round(b * 1000.0))
	if b < 1000.0:
		return ("%dB токенов" % int(round(b))) if absf(b - roundf(b)) < 0.05 else ("%.1fB токенов" % b)
	var t = b / 1000.0
	return ("%dT токенов" % int(round(t))) if absf(t - roundf(t)) < 0.05 else ("%.1fT токенов" % t)

# ---------- формулы модели ----------
func optimal_tokens(params_b: float) -> float:
	return 20.0 * params_b

func model_ram_gb(params_b: float, prec_key: String) -> float:
	return params_b * float(PREC_OPTS[prec_key].bytes) * 4.0

func model_work(params_b: float, tokens_b: float, arch_key: String) -> float:
	var ratio = clampf(tokens_b / maxf(0.0001, optimal_tokens(params_b)), 0.05, 20.0)
	return (25.0 + 700.0 * pow(maxf(params_b, 0.0001), 0.6)) * sqrt(ratio) * float(ARCHS[arch_key].work)

func token_factor(params_b: float, tokens_b: float) -> float:
	var ratio = clampf(tokens_b / maxf(0.0001, optimal_tokens(params_b)), 0.02, 50.0)
	return clampf(pow(ratio, 0.18), 0.55, 1.12)

func dataset_cost(params_b: float, tokens_b: float, dkey: String) -> int:
	var base = float(DATASETS[dkey].cost)
	var ratio = clampf(tokens_b / maxf(0.0001, optimal_tokens(params_b)), 0.1, 3.0)
	var c = base * clampf(pow(maxf(params_b, 0.001), 0.35), 1.0, 200.0) * (0.4 + 0.6 * ratio)
	if dkey == "synth" and research.has("synth_gen"):
		c *= 0.7
	return int(c)

func build_cost(params_b: float, tokens_b: float, dkey: String) -> int:
	return int(pow(maxf(params_b, 0.0001), 0.85) * 2600.0) + dataset_cost(params_b, tokens_b, dkey)

func forecast_score(cfg: Dictionary, a: Dictionary) -> float:
	var q = float(DATASETS[cfg.dataset].q)
	if str(cfg.dataset) == "synth" and research.has("synth_gen"):
		q = minf(0.99, q * 1.03)
	var score = q * token_factor(float(cfg.params_b), float(cfg.tokens_b))
	score *= float(ARCHS[cfg.arch].quality)
	score *= float(PREC_OPTS[cfg.precision].q) * float(LR_OPTS[cfg.lr].q) * float(BATCH_OPTS[cfg.batch].q)
	score *= 1.0 + minf(0.28, float(a.get("nvme_tb", 0.0)) / 8.0 * 0.04)
	if research.has("lora"):
		score *= 1.06
	if research.has("data_pipe"):
		score *= 1.04
	score *= 1.0 + 0.01 * float(role_levels("ml")) + 0.015 * float(role_levels("data"))
	return clampf(score * 100.0, 5.0, 99.0)

func speed_mult_cfg(cfg: Dictionary) -> float:
	return float(PREC_OPTS[cfg.precision].speed) * float(LR_OPTS[cfg.lr].speed) * float(BATCH_OPTS[cfg.batch].speed)

# ---------- агрегаты ----------
func server_power(srv: Dictionary) -> float:
	var c: Dictionary = srv.get("custom", {})
	var oc = clampf(float(srv.get("oc", 0.0)), 0.0, 0.3)
	return float(c.get("power_used", 0.0)) * (1.0 + oc * 0.8)

func agg() -> Dictionary:
	var a = {"tflops": 0.0, "power_used": 0.0, "heat": 0.0, "cool": 6.0, "gpu": 0, "data_cores": 0.0, "ram": 0.0, "nvme_tb": 0.0, "net_bonus": 0.0, "tpu": false, "power_cap": float(STAGE_POWER[stage]), "rent_tf": 0.0}
	for srv in servers:
		if int(srv.get("rack", -1)) < 0:
			continue
		var c: Dictionary = srv.get("custom", {})
		if c.is_empty():
			continue
		var oc = clampf(float(srv.get("oc", 0.0)), 0.0, 0.3)
		a["tflops"] = float(a.tflops) + float(c.get("gpu_tf", 0.0)) * (1.0 + oc)
		a["power_used"] = float(a.power_used) + server_power(srv)
		a["heat"] = float(a.heat) + float(c.get("gpu_heat", 0.0)) * (1.0 + oc * 1.2) * float(c.get("heat_mult", 1.0)) + float(c.get("cores", 0)) / 128.0 * 0.2
		a["cool"] = float(a.cool) + float(c.get("cool_bonus", 0.0))
		a["data_cores"] = float(a.data_cores) + float(c.get("cores", 0))
		a["ram"] = float(a.ram) + float(c.get("ram_gb", 0))
		a["nvme_tb"] = float(a.nvme_tb) + float(c.get("nvme_tb", 0))
		a["net_bonus"] = float(a.net_bonus) + float(c.get("net_bonus", 0.0))
		a["power_cap"] = float(a.power_cap) + float(c.get("gen_kw", 0.0))
		if float(c.get("gpu_tf", 0.0)) >= 100.0:
			a["gpu"] = int(a.gpu) + 1
		if str(c.get("gpu_kind", "")) == "tpu":
			a["tpu"] = true
	if research.has("quant"):
		a["power_used"] = float(a.power_used) * 0.8
	if research.has("fp8"):
		a["power_used"] = float(a.power_used) * 0.85
	if rent_tf > 0.0:
		a["ram"] = float(a.ram) + rent_ram_gb()
		a["rent_ram"] = rent_ram_gb()
		if str(RENT_OPTS.get(rent_key, {}).get("kind", "")) == "tpu":
			a["tpu"] = true
		if not training.is_empty():
			a["tflops"] = float(a.tflops) + rent_tf
			a["heat"] = float(a.heat) + rent_tf / 2000.0
			a["rent_tf"] = rent_tf
	return a

func hall_temp(a: Dictionary) -> float:
	var load = 1.0 if not training.is_empty() else 0.18
	var target = 30.0 + float(a.heat) * 7.0 * load - (float(a.cool) - 6.0) * 0.55 + ambient_hot
	if research.has("autotune"):
		target -= 6.0
	if research.has("liquid_ops"):
		target -= 4.0
	target -= 1.5 * float(role_levels("devops"))
	return clampf(target, 22.0, 125.0)

func train_speed(a: Dictionary) -> float:
	if float(a.tflops) <= 0.0:
		return 0.0
	var v = float(a.tflops) / 95.0
	v *= 1.0 + float(a.data_cores) / 128.0 * 0.20
	v *= 1.0 + minf(0.60, float(a.net_bonus))
	if research.has("attention"):
		v *= 1.25
	if research.has("distributed") and int(a.gpu) >= 3:
		v *= 1.30
	if research.has("tpu_fabric") and bool(a.tpu):
		v *= 1.30
	v *= 1.0 + 0.08 * float(role_levels("ml"))
	return v

func model_income(m: Dictionary) -> float:
	var arch_mm: Dictionary = ARCHS.get(str(m.get("arch", "transformer")), ARCHS["transformer"])
	var b = float(m.get("params_b", 0.1))
	var v = sqrt(maxf(b, 0.0001)) * pow(float(m.get("score", 50.0)) / 50.0, 2.0) * 2.1 * float(MODEL_TYPES[m.type].price) * float(arch_mm.income)
	if b > 70.0:
		v *= pow(b / 70.0, 0.25)
	if research.has("quant"):
		v *= 1.15
	if research.has("fp8"):
		v *= 1.1
	if research.has("pricing"):
		v *= 1.25
	if research.has("moe") and not str(m.get("arch", "transformer")) in ["moe", "diffusion", "agi"]:
		v *= 1.8
	v *= 1.0 + 0.06 * float(role_levels("sales"))
	return v

func sell_price(m: Dictionary) -> int:
	return int(model_income(m) * 620.0 + pow(maxf(float(m.get("params_b", 0.1)), 0.0001), 0.85) * 2600.0 * 0.4)

func net_worth() -> float:
	var w = money
	for srv in servers:
		w += float(srv.get("custom", {}).get("cost", 0)) * 0.55
	for m in models:
		w += model_income(m) * 420.0
	return w

func tier_info() -> Dictionary:
	var w = net_worth()
	var cur: Dictionary = TIERS[0]
	var nxt = null
	for i in TIERS.size():
		if w >= float(TIERS[i].at):
			cur = TIERS[i]
			nxt = TIERS[i + 1] if i + 1 < TIERS.size() else null
	return {"cur": cur, "next": nxt, "worth": w}

# ---------- пресеты и конструктор ----------
func preset_custom(key: String) -> Dictionary:
	match key:
		"gpu1":
			return {"gpu_tf": 330.0, "gpu_power": 2.6, "gpu_heat": 1.0, "gpu_kind": "gpu", "cores": 16, "ram_gb": 512, "nvme_tb": 2, "heat_mult": 1.0, "cool_bonus": 0.0, "net_bonus": 0.0, "gen_kw": 0.0, "power_used": 2.6, "cost": 4500, "tag": "gpu"}
		"gpu2":
			return {"gpu_tf": 1650.0, "gpu_power": 8.5, "gpu_heat": 1.5, "gpu_kind": "gpu", "cores": 64, "ram_gb": 2048, "nvme_tb": 8, "heat_mult": 1.0, "cool_bonus": 0.0, "net_bonus": 0.05, "gen_kw": 0.0, "power_used": 8.5, "cost": 26000, "tag": "gpu"}
		"gpu3":
			return {"gpu_tf": 4400.0, "gpu_power": 15.0, "gpu_heat": 1.25, "gpu_kind": "tpu", "cores": 32, "ram_gb": 4096, "nvme_tb": 8, "heat_mult": 0.8, "cool_bonus": 0.0, "net_bonus": 0.15, "gen_kw": 0.0, "power_used": 15.0, "cost": 95000, "tag": "gpu"}
		"cpu":
			return {"gpu_tf": 25.0, "gpu_power": 0.9, "gpu_heat": 0.25, "gpu_kind": "cpu", "cores": 128, "ram_gb": 1024, "nvme_tb": 4, "heat_mult": 1.0, "cool_bonus": 0.0, "net_bonus": 0.0, "gen_kw": 0.0, "power_used": 0.9, "cost": 1900, "tag": "data"}
		"store":
			return {"gpu_tf": 0.0, "gpu_power": 0.0, "gpu_heat": 0.05, "gpu_kind": "cpu", "cores": 16, "ram_gb": 256, "nvme_tb": 64, "heat_mult": 1.0, "cool_bonus": 0.0, "net_bonus": 0.0, "gen_kw": 0.0, "power_used": 0.6, "cost": 3200, "tag": "store"}
		"cool":
			return {"gpu_tf": 0.0, "gpu_power": 0.0, "gpu_heat": 0.0, "gpu_kind": "cpu", "cores": 8, "ram_gb": 128, "nvme_tb": 0, "heat_mult": 1.0, "cool_bonus": 14.0, "net_bonus": 0.0, "gen_kw": 0.0, "power_used": 1.3, "cost": 2400, "tag": "cool"}
		"gen":
			return {"gpu_tf": 0.0, "gpu_power": 0.0, "gpu_heat": 0.0, "gpu_kind": "cpu", "cores": 4, "ram_gb": 128, "nvme_tb": 0, "heat_mult": 1.0, "cool_bonus": 0.0, "net_bonus": 0.0, "gen_kw": 10.0, "power_used": 0.2, "cost": 5200, "tag": "power"}
		"net":
			return {"gpu_tf": 0.0, "gpu_power": 0.0, "gpu_heat": 0.05, "gpu_kind": "cpu", "cores": 16, "ram_gb": 256, "nvme_tb": 0, "heat_mult": 1.0, "cool_bonus": 0.0, "net_bonus": 0.15, "gen_kw": 0.0, "power_used": 0.7, "cost": 7200, "tag": "net"}
	return {"gpu_tf": 0.0, "gpu_power": 0.0, "gpu_heat": 0.0, "gpu_kind": "cpu", "cores": 8, "ram_gb": 128, "nvme_tb": 0, "heat_mult": 1.0, "cool_bonus": 0.0, "net_bonus": 0.0, "gen_kw": 0.0, "power_used": 0.3, "cost": 600, "tag": "cpu"}

func _new_server(custom: Dictionary, nm: String, ptype: String = "") -> Dictionary:
	var srv = {"id": uid_counter, "type": ptype, "temp": 25.0, "name": nm, "custom": custom, "oc": 0.0, "rack": -1, "slot": -1}
	uid_counter += 1
	return srv

func buy_preset(key: String) -> bool:
	var t: Dictionary = PRESETS[key]
	if t.has("req") and not research.has(t.req):
		log_msg(str(t.req_text), "#ff6b57")
		return false
	if money < float(t.cost):
		log_msg("Не хватает денег: нужно %s" % fmt_money(int(t.cost)), "#ff6b57")
		return false
	money -= float(t.cost)
	stats["spent"] = float(stats.get("spent", 0.0)) + float(t.cost)
	var srv = _new_server(preset_custom(key), str(t.name), key)
	servers.append(srv)
	log_msg("%s → на склад (−%s)" % [srv.name, fmt_money(int(t.cost))], "#ffb454")
	save()
	_changed()
	return true

func build_custom(sel: Dictionary) -> bool:
	var c = builder_custom(sel)
	if int(c.cost) > money:
		log_msg("Не хватает денег: нужно %s" % fmt_money(int(c.cost)), "#ff6b57")
		return false
	if builder_locked(sel) != "":
		log_msg("Закрыто: " + builder_locked(sel), "#ff6b57")
		return false
	money -= int(c.cost)
	stats["spent"] = float(stats.get("spent", 0.0)) + int(c.cost)
	var srv = _new_server(c, builder_name(sel))
	servers.append(srv)
	log_msg("Собран %s → на склад (−%s)" % [srv.name, fmt_money(int(c.cost))], "#ffb454")
	save()
	_changed()
	return true

func builder_custom(sel: Dictionary) -> Dictionary:
	var g: Dictionary = gpu_opt(str(sel.get("gpu", "rtx4"))).duplicate()
	var cpu: Dictionary = cpu_opt(str(sel.get("cpu", "c64")))
	var ram: Dictionary = ram_opt(str(sel.get("ram", "r512")))
	var nv: Dictionary = NVME_OPTS[str(sel.get("nvme", "nv2"))]
	var cool: Dictionary = COOL_OPTS[str(sel.get("cool", "air"))]
	var net: Dictionary = NET_OPTS[str(sel.get("net", "eth25"))]
	var psu: Dictionary = PSU_OPTS[str(sel.get("psu", "none"))]
	var cnt = int(sel.get("chip_count", 1))
	if str(sel.get("gpu", "")).begins_with("fab") and cnt > 1:
		var cf = float(cnt)
		g["tf"] = float(g.tf) * cf
		g["power"] = float(g.power) * cf * (0.85 if str(g.get("kind", "")) == "tpu" else 0.96)
		g["heat"] = float(g.heat) * pow(cf, 0.85)
		g["cost"] = int(float(int(g.cost)) * cf * (0.97 if cnt >= 8 else 1.0))
	var cost = 600 + int(g.cost) + int(cpu.cost) + int(ram.cost) + int(nv.cost) + int(cool.cost) + int(net.cost) + int(psu.cost)
	var power_used = float(g.power) + float(cpu.power) + float(ram.power) + float(nv.power) + float(cool.power) + float(net.power) + 0.2
	var tag = "cpu"
	if float(g.tf) >= 100.0:
		tag = "gpu"
	elif int(cpu.cores) >= 64:
		tag = "data"
	elif int(nv.tb) >= 8:
		tag = "store"
	elif float(cool.cool_bonus) > 0.0:
		tag = "cool"
	elif float(net.bonus) > 0.1:
		tag = "net"
	return {"gpu_tf": float(g.tf), "gpu_power": float(g.power), "gpu_heat": float(g.heat), "gpu_kind": str(g.kind), "cores": int(cpu.cores), "ram_gb": int(ram.gb), "nvme_tb": int(nv.tb), "heat_mult": float(cool.heat_mult), "cool_bonus": float(cool.cool_bonus), "net_bonus": float(net.bonus), "gen_kw": float(psu.kw), "power_used": power_used, "cost": cost, "tag": tag}

func builder_name(sel: Dictionary) -> String:
	var go = gpu_opt(str(sel.get("gpu", "rtx4")))
	return "%s · %dC · %dGB" % [str(go.get("short", go.get("name", "GPU"))), int(cpu_opt(str(sel.get("cpu", "c64"))).cores), int(ram_opt(str(sel.get("ram", "r512"))).gb)]

func builder_locked(sel: Dictionary) -> String:
	for opt in [gpu_opt(str(sel.get("gpu", "rtx4"))), COOL_OPTS.get(str(sel.get("cool", "air")), {})]:
		if opt.has("req") and not research.has(str(opt.req)):
			return "нужно исследование «%s»" % str(RESEARCH.get(str(opt.req), {}).get("name", opt.req))
	return ""

# ---------- фабрика чипов ----------
func fab_compute(kind: String, node_key: String, scale_key: String) -> Dictionary:
	var node: Dictionary = FAB_NODES[node_key]
	var sc: Dictionary = FAB_SCALES[scale_key]
	var cores = int(sc.cores)
	var mem = int(sc.mem)
	var tf = 0.0
	var power = 0.2
	var heat = 0.05
	var gb = 0
	var unit = 0
	match kind:
		"gpu":
			tf = float(cores) * 0.9 * float(node.tf_mult)
			power = tf / 110.0 * float(node.pow_mult) + 0.2
			heat = tf / 300.0
			unit = int((tf * 2.2 + float(cores) * 3.0 + float(mem) * 6.0) * float(node.cost_mult))
		"tpu":
			tf = float(cores) * 1.5 * float(node.tf_mult)
			power = tf / 140.0 * float(node.pow_mult) + 0.2
			heat = tf / 380.0
			unit = int((tf * 2.6 + float(cores) * 3.0 + float(mem) * 6.0) * float(node.cost_mult))
		"cpu":
			tf = float(cores) * 0.35
			power = (0.4 + float(cores) * 0.008) * float(node.pow_mult)
			heat = 0.08 + float(cores) / 512.0
			unit = int(float(cores) * 9.0 * float(node.cost_mult))
		"ram":
			gb = mem * 4
			power = 0.1 + float(gb) / 8000.0
			unit = int(float(gb) * 3.0 * float(node.cost_mult))
	return {"tf": tf, "power": power, "heat": heat, "cores": cores, "gb": gb, "unit": unit, "rd": int(float(unit) * 2.5)}

func fab_key(kind: String, node_key: String, scale_key: String) -> String:
	return "%s-%s-%s" % [kind, node_key, scale_key]

func fab_rd_rp(kind: String, node_key: String, scale_key: String) -> int:
	return 2 + int(ceil(float(int(FAB_SCALES[scale_key].cores)) / 64.0)) + int(ceil(float(int(FAB_SCALES[scale_key].mem)) / 64.0))

func fab_locked(kind: String, node_key: String) -> bool:
	if not research.has("chip_design"):
		return true
	var node: Dictionary = FAB_NODES.get(node_key, {})
	return node.has("req") and not research.has(str(node.req))

func fab_build(kind: String, node_key: String, scale_key: String) -> bool:
	if fab_locked(kind, node_key):
		log_msg("Фабрика закрыта исследованием", "#ff6b57")
		return false
	var comp = fab_compute(kind, node_key, scale_key)
	var fkey = fab_key(kind, node_key, scale_key)
	var total = int(comp.unit) + (0 if fab_rd.has(fkey) else int(comp.rd))
	var rd_rp = 0 if fab_rd.has(fkey) else fab_rd_rp(kind, node_key, scale_key)
	if money < total:
		log_msg("Не хватает на изготовление: нужно %s" % fmt_money(total), "#ff6b57")
		return false
	if rp < rd_rp:
		log_msg("Не хватает RP на R&D: нужно %d очк." % rd_rp, "#ff6b57")
		return false
	money -= total
	rp -= rd_rp
	stats["spent"] = float(stats.get("spent", 0.0)) + total
	fab_rd[fkey] = true
	var cname = "%s-%s-%s" % [kind.to_upper(), str(FAB_NODES[node_key].name).replace(" ", ""), scale_key]
	var chip = {"id": uid_counter, "kind": kind, "gpu_kind": kind if kind in ["gpu", "tpu"] else "cpu", "name": cname, "cost": int(comp.unit), "tf": float(comp.tf), "power": float(comp.power), "heat": float(comp.heat), "cores": int(comp.cores), "gb": int(comp.gb)}
	uid_counter += 1
	fab_chips.append(chip)
	log_msg("Изготовлен свой чип %s (−%s)" % [cname, fmt_money(total)], "#ffb454")
	save()
	_changed()
	return true

func fab_by_id(fid: int) -> Dictionary:
	for chip in fab_chips:
		if int(chip.get("id", -999)) == fid:
			return chip
	return {}

func gpu_keys() -> Array:
	var ks: Array = GPU_OPTS.keys()
	for chip in fab_chips:
		if str(chip.get("kind", "")) in ["gpu", "tpu"]:
			ks.append("fab" + str(int(chip.id)))
	return ks

func gpu_opt(key: String) -> Dictionary:
	if key.begins_with("fab"):
		var c = fab_by_id(int(key.substr(3)))
		if not c.is_empty():
			return {"name": str(c.name), "short": str(c.name), "cost": int(c.cost), "tf": float(c.tf), "power": float(c.power), "heat": float(c.heat), "kind": str(c.get("gpu_kind", "gpu"))}
	return GPU_OPTS.get(key, GPU_OPTS["none"])

func cpu_keys() -> Array:
	var ks: Array = CPU_OPTS.keys()
	for chip in fab_chips:
		if str(chip.get("kind", "")) == "cpu":
			ks.append("fab" + str(int(chip.id)))
	return ks

func cpu_opt(key: String) -> Dictionary:
	if key.begins_with("fab"):
		var c = fab_by_id(int(key.substr(3)))
		if not c.is_empty():
			return {"name": str(c.name), "cost": int(c.cost), "cores": int(c.cores), "power": float(c.power)}
	return CPU_OPTS.get(key, CPU_OPTS["c16"])

func ram_keys() -> Array:
	var ks: Array = RAM_OPTS.keys()
	for chip in fab_chips:
		if str(chip.get("kind", "")) == "ram":
			ks.append("fab" + str(int(chip.id)))
	return ks

func ram_opt(key: String) -> Dictionary:
	if key.begins_with("fab"):
		var c = fab_by_id(int(key.substr(3)))
		if not c.is_empty():
			return {"name": str(c.name), "cost": int(c.cost), "gb": int(c.gb), "power": float(c.power)}
	return RAM_OPTS.get(key, RAM_OPTS["r512"])

# ---------- размещение ----------
func find_server(sid: int) -> Dictionary:
	for srv in servers:
		if int(srv.get("id", -999)) == sid:
			return srv
	return {}

func server_at(rack: int, slot: int) -> Dictionary:
	for srv in servers:
		if int(srv.get("rack", -1)) == rack and int(srv.get("slot", -1)) == slot:
			return srv
	return {}

func installed_count() -> int:
	var n = 0
	for srv in servers:
		if int(srv.get("rack", -1)) >= 0:
			n += 1
	return n

func storage_list() -> Array:
	var out: Array = []
	for srv in servers:
		if int(srv.get("rack", -1)) < 0:
			out.append(srv)
	return out

func can_install(srv: Dictionary, rack: int, slot: int) -> String:
	if rack >= int(STAGE_RACKS[stage]):
		return "стойка закрыта — расширь помещение (Серверы → Зал)"
	if rack * 6 + slot >= slots_cap():
		return "слот закрыт — расширь помещение"
	if not server_at(rack, slot).is_empty():
		return "слот занят"
	var a = agg()
	var c: Dictionary = srv.get("custom", {})
	var cap = float(a.power_cap) + float(c.get("gen_kw", 0.0))
	var used = float(a.power_used)
	if research.has("quant"):
		pass
	if used + server_power(srv) > cap:
		return "не хватает мощности: поставь генератор/линию +кВт"
	return ""

func install_server(sid: int, rack: int, slot: int) -> bool:
	var srv = find_server(sid)
	if srv.is_empty():
		return false
	var err = can_install(srv, rack, slot)
	if err != "":
		log_msg(err, "#ff6b57")
		return false
	srv["rack"] = rack
	srv["slot"] = slot
	log_msg("%s установлен в R-%d · слот %d" % [srv.name, rack + 1, slot + 1], "#a3e635")
	save()
	_changed()
	return true

func install_first_free(sid: int) -> bool:
	var srv = find_server(sid)
	if srv.is_empty():
		return false
	for rack in range(18):
		for slot in range(6):
			if can_install(srv, rack, slot) == "":
				return install_server(sid, rack, slot)
	log_msg("Не удалось поставить %s: нет слотов или мощности" % srv.name, "#ff6b57")
	return false

func uninstall_server(sid: int) -> void:
	var srv = find_server(sid)
	if srv.is_empty():
		return
	srv["rack"] = -1
	srv["slot"] = -1
	log_msg("%s снят на склад" % srv.name)
	save()
	_changed()

func oc_cycle(sid: int) -> void:
	var srv = find_server(sid)
	if srv.is_empty():
		return
	var cur = clampf(float(srv.get("oc", 0.0)), 0.0, 0.3)
	var nxt = cur + 0.1
	if nxt > 0.31:
		nxt = 0.0
	srv["oc"] = nxt
	log_msg("%s: разгон %d%%" % [srv.name, int(nxt * 100.0)])
	save()
	_changed()

func sell_server(sid: int) -> void:
	var idx = -1
	for i in servers.size():
		if int(servers[i].get("id", -999)) == sid:
			idx = i
	if idx < 0:
		return
	var srv: Dictionary = servers[idx]
	var c: Dictionary = srv.get("custom", {})
	var refund = int(int(c.get("cost", 600)) * 0.5)
	servers.remove_at(idx)
	money += refund
	stats["earned"] = float(stats.get("earned", 0.0)) + refund
	log_msg("%s продан (+%s)" % [srv.name, fmt_money(refund)], "#ffb454")
	save()
	_changed()

func stage_up() -> bool:
	if stage >= 4:
		log_msg("Помещение уже на максимуме", "#ff6b57")
		return false
	var cost = int(STAGE_COSTS[stage])
	if money < cost:
		log_msg("Не хватает на расширение: нужно %s" % fmt_money(cost), "#ff6b57")
		return false
	money -= cost
	stats["spent"] = float(stats.get("spent", 0.0)) + cost
	stage += 1
	log_msg("Помещение расширено: теперь «%s» (−%s)" % [STAGE_NAMES[stage], fmt_money(cost)], "#ffb454")
	save()
	_changed()
	return true

func expand_slots_cost() -> int:
	return int(round(4000.0 * pow(1.65, float(slots_bonus))))

func expand_slots() -> bool:
	var cost = expand_slots_cost()
	if installed_count() >= slots_cap():
		log_msg("Достигнут предел слотов этой стадии", "#ff6b57")
		return false
	if money < cost:
		log_msg("Не хватает денег: нужно %s" % fmt_money(cost), "#ff6b57")
		return false
	money -= cost
	stats["spent"] = float(stats.get("spent", 0.0)) + cost
	slots_bonus += 4
	log_msg("Ёмкость зала +%d слотов (−%s)" % [4, fmt_money(cost)], "#ffb454")
	save()
	_changed()
	return true

# ---------- аренда ----------
func rent_toggle(key: String) -> void:
	if rent_tf > 0.0:
		rent_tf = 0.0
		log_msg("Аренда облака отменена")
		save()
		_changed()
		return
	rent_key = key
	rent_tf = float(RENT_OPTS[key].tf)
	log_msg("Аренда %s (%s): %d TFLOPS + %d ГБ RAM, плата $%.1f/сек только во время обучения" % [str(RENT_OPTS[key].name), str(RENT_OPTS[key].get("provider", "облако")), int(rent_tf), rent_ram_gb(), float(RENT_OPTS[key].rate)], "#ffb454")
	save()
	_changed()


# ---------- комплектующие: магазин и сборка ПК ----------
func rent_ram_gb() -> float:
	if rent_tf <= 0.0:
		return 0.0
	return float(RENT_OPTS.get(rent_key, {}).get("ram_gb", 0))

func part_stock(key: String) -> int:
	return int(parts_stock.get(key, 0))

func part_of(key: String) -> Dictionary:
	return PARTS.get(key, {})

func part_locked(key: String) -> bool:
	var p: Dictionary = part_of(key)
	return p.has("req") and not research.has(str(p.req))

func buy_part(key: String) -> bool:
	var p: Dictionary = part_of(key)
	if p.is_empty():
		return false
	if part_locked(key):
		log_msg("Деталь «%s» закрыта исследованием «%s»" % [str(p.get("name", key)), str(RESEARCH[str(p.req)].name)], "#ff6b57")
		return false
	var cost: int = int(p.cost)
	if money < cost:
		log_msg("Не хватает денег на «%s»: нужно %s" % [str(p.get("name", key)), fmt_money(cost)], "#ff6b57")
		return false
	money -= cost
	stats["spent"] = float(stats.get("spent", 0.0)) + cost
	parts_stock[key] = part_stock(key) + 1
	log_msg("Куплено: %s (−%s). На складе: %d шт" % [str(p.get("name", key)), fmt_money(cost), part_stock(key)], "#ffb454")
	save()
	_changed()
	return true

func parts_sel_default() -> Dictionary:
	return {"case": "case_atx", "mb": "mb_b650", "cpu": "pcpu_8", "gpu": "gpu_4070", "ram": "pram_32", "psu": "ppsu_750", "cooler": "pcool_air", "nvme": "pnvme_2", "router": false, "gpu_count": 1, "ram_count": 2}

func assemble_preview(sel: Dictionary) -> Dictionary:
	var errors: Array = []
	var pcase: Dictionary = part_of(str(sel.get("case", "case_atx")))
	var pmb: Dictionary = part_of(str(sel.get("mb", "mb_b650")))
	var pcpu: Dictionary = part_of(str(sel.get("cpu", "pcpu_8")))
	var pgpu: Dictionary = part_of(str(sel.get("gpu", "gpu_4070")))
	var pram: Dictionary = part_of(str(sel.get("ram", "pram_32")))
	var ppsu: Dictionary = part_of(str(sel.get("psu", "ppsu_750")))
	var pcool: Dictionary = part_of(str(sel.get("cooler", "pcool_air")))
	var nvme_key: String = str(sel.get("nvme", "pnvme_2"))
	var pnvme: Dictionary = part_of(nvme_key) if nvme_key != "" else {}
	var use_router: bool = bool(sel.get("router", false))
	var prouter: Dictionary = part_of("prouter") if use_router else {}
	var gcount: int = clampi(int(sel.get("gpu_count", 1)), 1, 8)
	var rcount: int = clampi(int(sel.get("ram_count", 1)), 1, 16)
	var need: Dictionary = {}
	need[str(sel.get("case", "case_atx"))] = int(need.get(str(sel.get("case", "case_atx")), 0)) + 1
	need[str(sel.get("mb", "mb_b650"))] = int(need.get(str(sel.get("mb", "mb_b650")), 0)) + 1
	need[str(sel.get("cpu", "pcpu_8"))] = int(need.get(str(sel.get("cpu", "pcpu_8")), 0)) + 1
	need[str(sel.get("gpu", "gpu_4070"))] = int(need.get(str(sel.get("gpu", "gpu_4070")), 0)) + gcount
	need[str(sel.get("ram", "pram_32"))] = int(need.get(str(sel.get("ram", "pram_32")), 0)) + rcount
	need[str(sel.get("psu", "ppsu_750"))] = int(need.get(str(sel.get("psu", "ppsu_750")), 0)) + 1
	need[str(sel.get("cooler", "pcool_air"))] = int(need.get(str(sel.get("cooler", "pcool_air")), 0)) + 1
	if nvme_key != "":
		need[nvme_key] = int(need.get(nvme_key, 0)) + 1
	if use_router:
		need["prouter"] = int(need.get("prouter", 0)) + 1
	need["pcable"] = int(need.get("pcable", 0)) + 1
	for key in need:
		var pk: Dictionary = part_of(str(key))
		if part_locked(str(key)):
			errors.append("«%s»: нужно исследование «%s»" % [str(pk.get("name", key)), str(RESEARCH[str(pk.req)].name)])
		elif part_stock(str(key)) < int(need[key]):
			errors.append("Не хватает на складе: %s (нужно %d, есть %d) — купи в магазине" % [str(pk.get("name", key)), int(need[key]), part_stock(str(key))])
	if gcount > int(pcase.get("gpu_slots", 0)):
		errors.append("Корпус «%s» держит до %d видеокарт" % [str(pcase.get("name", "?")), int(pcase.get("gpu_slots", 0))])
	if gcount > int(pmb.get("pcie", 0)):
		errors.append("Материнская плата «%s» имеет %d слотов PCIe" % [str(pmb.get("name", "?")), int(pmb.get("pcie", 0))])
	if rcount > int(pmb.get("ram_slots", 0)):
		errors.append("На плате «%s» только %d слотов RAM" % [str(pmb.get("name", "?")), int(pmb.get("ram_slots", 0))])
	var tf: float = float(pgpu.get("tf", 0.0)) * float(gcount)
	var power_used: float = float(pgpu.get("power", 0.0)) * float(gcount) + float(pcpu.get("power", 0.0)) + float(pmb.get("power", 0.0)) + float(pcase.get("power", 0.0)) + float(pram.get("power", 0.0)) * float(rcount) + float(ppsu.get("power", 0.0)) + float(pcool.get("power", 0.0)) + float(pnvme.get("power", 0.0)) + float(prouter.get("power", 0.0)) + 0.15
	if power_used > float(ppsu.get("kw", 0.0)):
		errors.append("Блок питания не тянет сборку: нужно %.2f кВт, БП даёт %.2f кВт — поставь мощнее" % [power_used, float(ppsu.get("kw", 0.0))])
	var parts_cost: int = 0
	for key in need:
		parts_cost += int(part_of(str(key)).get("cost", 0)) * int(need[key])
	var ram_gb: int = int(pram.get("gb", 0)) * rcount
	var cores: int = int(pcpu.get("cores", 0))
	var tag: String = "cpu"
	if tf >= 100.0:
		tag = "gpu"
	elif cores >= 64:
		tag = "data"
	var custom: Dictionary = {
		"gpu_tf": tf, "gpu_power": float(pgpu.get("power", 0.0)) * float(gcount),
		"gpu_heat": float(pgpu.get("heat", 0.0)) * pow(float(gcount), 0.8),
		"gpu_kind": str(pgpu.get("kind", "gpu")), "cores": cores, "ram_gb": ram_gb,
		"nvme_tb": int(pnvme.get("tb", 0)), "heat_mult": float(pcool.get("heat_mult", 1.0)),
		"cool_bonus": float(pcool.get("cool_bonus", 0.0)), "net_bonus": float(prouter.get("net_bonus", 0.0)),
		"gen_kw": 0.0, "power_used": power_used, "cost": parts_cost, "tag": tag,
	}
	var nm: String = "ПК: %s ×%d · %d ГБ · %d ядер" % [str(pgpu.get("name", "GPU")), gcount, ram_gb, cores]
	return {"custom": custom, "errors": errors, "name": nm, "parts_cost": parts_cost, "power": power_used}

func assemble_pc(sel: Dictionary) -> bool:
	var prev: Dictionary = assemble_preview(sel)
	var errs: Array = prev.get("errors", [])
	if not errs.is_empty():
		log_msg("Сборка не проходит: %s" % str(errs[0]), "#ff6b57")
		return false
	var need: Dictionary = {}
	need[str(sel.get("case", "case_atx"))] = int(need.get(str(sel.get("case", "case_atx")), 0)) + 1
	need[str(sel.get("mb", "mb_b650"))] = int(need.get(str(sel.get("mb", "mb_b650")), 0)) + 1
	need[str(sel.get("cpu", "pcpu_8"))] = int(need.get(str(sel.get("cpu", "pcpu_8")), 0)) + 1
	need[str(sel.get("gpu", "gpu_4070"))] = int(need.get(str(sel.get("gpu", "gpu_4070")), 0)) + clampi(int(sel.get("gpu_count", 1)), 1, 8)
	need[str(sel.get("ram", "pram_32"))] = int(need.get(str(sel.get("ram", "pram_32")), 0)) + clampi(int(sel.get("ram_count", 1)), 1, 16)
	need[str(sel.get("psu", "ppsu_750"))] = int(need.get(str(sel.get("psu", "ppsu_750")), 0)) + 1
	need[str(sel.get("cooler", "pcool_air"))] = int(need.get(str(sel.get("cooler", "pcool_air")), 0)) + 1
	var nvme_key: String = str(sel.get("nvme", "pnvme_2"))
	if nvme_key != "":
		need[nvme_key] = int(need.get(nvme_key, 0)) + 1
	if bool(sel.get("router", false)):
		need["prouter"] = int(need.get("prouter", 0)) + 1
	need["pcable"] = int(need.get("pcable", 0)) + 1
	for key in need:
		parts_stock[str(key)] = part_stock(str(key)) - int(need[key])
	var srv: Dictionary = _new_server(prev.custom, str(prev.name), "partpc")
	servers.append(srv)
	log_msg("Собран ПК «%s» → на склад. Подключи питание/кабель и поставь в стойку (E у слота)" % str(prev.name), "#a3e635")
	save()
	_changed()
	return true

# ---------- обучение ----------
func _gen_name(type: String) -> String:
	var pre: String = {"chat": "Orator", "code": "Coder", "image": "Dreamer", "voice": "Echo", "analyst": "Lens"}.get(type, "Net")
	return "%s-%d%c" % [pre, randi_range(100, 999), 65 + randi_range(0, 25)]

func start_training(cfg: Dictionary) -> bool:
	if not training.is_empty():
		log_msg("Обучение уже идёт — один job на кластер.", "#ff6b57")
		return false
	var archd: Dictionary = ARCHS[cfg.arch]
	if str(archd.get("req", "")) != "" and not research.has(str(archd.req)):
		log_msg("Архитектура закрыта: нужно исследование «%s»" % RESEARCH[str(archd.req)].name, "#ff6b57")
		return false
	var a = agg()
	var avail_tf = float(a.tflops) + rent_tf
	if avail_tf <= 0.0:
		log_msg("Нет вычислений: поставь GPU-сервер или арендуй облако", "#ff6b57")
		return false
	var ram_need = model_ram_gb(float(cfg.params_b), str(cfg.precision))
	if float(a.ram) < ram_need:
		log_msg("Не хватает RAM: нужно %.0f ГБ, установлено %.0f ГБ" % [ram_need, float(a.ram)], "#ff6b57")
		return false
	var bcost = build_cost(float(cfg.params_b), float(cfg.tokens_b), str(cfg.dataset))
	if money < bcost:
		log_msg("Не хватает на сборку и датасет: %s" % fmt_money(bcost), "#ff6b57")
		return false
	money -= bcost
	stats["spent"] = float(stats.get("spent", 0.0)) + bcost
	training = {
		"id": uid_counter, "type": str(cfg.type), "params_b": float(cfg.params_b), "tokens_b": float(cfg.tokens_b),
		"dataset": str(cfg.dataset), "arch": str(cfg.arch), "precision": str(cfg.precision),
		"lr": str(cfg.lr), "batch": str(cfg.batch), "name": _gen_name(str(cfg.type)),
		"work": model_work(float(cfg.params_b), float(cfg.tokens_b), str(cfg.arch)), "done": 0.0, "history": [],
		"elapsed": 0.0, "hist_acc": 0.0, "last_loss": 2.9, "forecast": forecast_score(cfg, a),
		"finetune": false, "model_id": -1, "tickn": 0, "speed_mult": speed_mult_cfg(cfg),
	}
	uid_counter += 1
	log_msg("Старт обучения: %s (%s, %s, %s)" % [training.name, MODEL_TYPES[str(cfg.type)].name, fmt_params(float(cfg.params_b)), ARCHS[str(cfg.arch)].name], "#2dd4bf")
	save()
	_changed()
	return true

func finetune_model(model_id: int) -> bool:
	var m = find_model(model_id)
	if m.is_empty():
		return false
	if not training.is_empty():
		log_msg("Обучение уже идёт — один job на кластер.", "#ff6b57")
		return false
	var a = agg()
	if float(a.tflops) + rent_tf <= 0.0:
		log_msg("Нет вычислений для дообучения", "#ff6b57")
		return false
	var cost = int(pow(maxf(float(m.params_b), 0.0001), 0.85) * 2600.0 * 0.25) + 400
	if money < cost:
		log_msg("Не хватает на дообучение: %s" % fmt_money(cost), "#ff6b57")
		return false
	money -= cost
	stats["spent"] = float(stats.get("spent", 0.0)) + cost
	var cfg = {"params_b": float(m.params_b), "tokens_b": float(m.tokens_b), "dataset": str(m.dataset), "arch": str(m.get("arch", "transformer")), "precision": str(m.get("precision", "bf16")), "lr": "std", "batch": "std", "type": str(m.type)}
	training = {
		"id": uid_counter, "type": str(m.type), "params_b": float(m.params_b), "tokens_b": float(m.tokens_b),
		"dataset": str(m.dataset), "arch": str(m.get("arch", "transformer")), "precision": str(m.get("precision", "bf16")),
		"lr": "std", "batch": "std", "name": str(m.name) + " · дообучение",
		"work": model_work(float(m.params_b), float(m.tokens_b), str(m.get("arch", "transformer"))) * 0.3,
		"done": 0.0, "history": [], "elapsed": 0.0, "hist_acc": float(m.score), "last_loss": 0.4,
		"forecast": minf(99.0, float(m.score) + 5.0), "finetune": true, "model_id": model_id, "tickn": 0,
		"speed_mult": speed_mult_cfg(cfg),
	}
	uid_counter += 1
	log_msg("Дообучение %s за %s" % [m.name, fmt_money(cost)], "#2dd4bf")
	save()
	_changed()
	return true

func cancel_training() -> void:
	if training.is_empty():
		return
	log_msg("Обучение %s отменено. Прогресс потерян." % training.name, "#ff6b57")
	training = {}
	save()
	_changed()

func find_model(mid: int) -> Dictionary:
	for m in models:
		if int(m.get("id", -999)) == mid:
			return m
	return {}

func deploy_model(mid: int) -> void:
	var m = find_model(mid)
	if m.is_empty():
		return
	m["status"] = "deployed"
	grant_xp(["sales"])
	log_msg("%s задеплоен в продакшн" % m.name, "#a3e635")
	save()
	_changed()

func sell_model(mid: int) -> void:
	var idx = -1
	for i in models.size():
		if int(models[i].get("id", -999)) == mid:
			idx = i
	if idx < 0:
		return
	var m: Dictionary = models[idx]
	var price = sell_price(m)
	money += price
	stats["earned"] = float(stats.get("earned", 0.0)) + price
	log_msg("%s продан целиком за %s" % [m.name, fmt_money(price)], "#ffb454")
	models.remove_at(idx)
	save()
	_changed()

func delete_model(mid: int) -> void:
	models = models.filter(func(m: Dictionary) -> bool: return int(m.get("id", -999)) != mid)
	save()
	_changed()

func _finish_training() -> void:
	var tr = training
	if bool(tr.get("finetune", false)):
		var fm = find_model(int(tr.get("model_id", -1)))
		if not fm.is_empty():
			var gain = randf_range(2.0, 5.0) * (0.5 + (100.0 - float(fm.score)) / 40.0)
			fm["score"] = minf(99.0, float(fm.score) + gain)
			rp += 2
			log_msg("Дообучение готово: %s · качество %.1f%% (+2 RP)" % [fm.name, float(fm.score)], "#a3e635")
		training = {}
		grant_xp(["ml", "data"])
		save()
		_changed()
		return
	var score = clampf(float(tr.forecast) + randf_range(-2.0, 2.0), 5.0, 99.0)
	var model = {
		"id": int(tr.id), "name": tr.name, "type": str(tr.type), "params_b": float(tr.params_b), "tokens_b": float(tr.tokens_b),
		"dataset": str(tr.dataset), "arch": str(tr.arch), "precision": str(tr.precision),
		"score": round(score * 10.0) / 10.0, "status": "ready", "users": 0.0, "earned": 0.0,
	}
	models.insert(0, model)
	stats["trained"] = int(stats.get("trained", 0)) + 1
	var gain_rp = maxi(1, int(round(score / 18.0)))
	rp += gain_rp
	grant_xp(["ml", "data"])
	log_msg("Готово! %s: качество %.1f%% · +%d RP" % [model.name, score, gain_rp], "#a3e635")
	training = {}
	save()
	_changed()

# ---------- наука, команда, заказы ----------
func buy_research(key: String) -> bool:
	var r: Dictionary = RESEARCH.get(key, {})
	if r.is_empty() or research.has(key):
		return false
	var req = str(r.get("req", ""))
	if req != "" and not research.has(req):
		log_msg("Сначала изучи «%s»" % RESEARCH[req].name, "#ff6b57")
		return false
	if rp < int(r.cost):
		log_msg("Не хватает RP: нужно %d очк." % int(r.cost), "#ff6b57")
		return false
	rp -= int(r.cost)
	research[key] = true
	log_msg("Исследование завершено: %s" % r.name, "#ffb454")
	save()
	_changed()
	return true

func role_levels(role: String) -> int:
	var total = 0
	for w in workers:
		if str(w.get("role", "")) == role:
			total += int(w.get("level", 1))
	return total

func role_count(role: String) -> int:
	var n = 0
	for w in workers:
		if str(w.get("role", "")) == role:
			n += 1
	return n

func hire_cost(role: String) -> int:
	return int(float(WORKER_ROLES[role].base_cost) * pow(1.8, float(role_count(role))))

func hire(role: String) -> bool:
	var cost = hire_cost(role)
	if money < cost:
		log_msg("Не хватает на найм: %s" % fmt_money(cost), "#ff6b57")
		return false
	money -= cost
	stats["spent"] = float(stats.get("spent", 0.0)) + cost
	workers.append({"id": uid_counter, "role": role, "level": 1, "xp": 0})
	uid_counter += 1
	log_msg("Нанят: %s (−%s)" % [WORKER_ROLES[role].name, fmt_money(cost)], "#a3e635")
	save()
	_changed()
	return true

func fire(wid: int) -> void:
	workers = workers.filter(func(w: Dictionary) -> bool: return int(w.get("id", -999)) != wid)
	save()
	_changed()

func grant_xp(roles: Array) -> void:
	for w in workers:
		if not roles.has(str(w.get("role", ""))):
			continue
		w["xp"] = int(w.get("xp", 0)) + 1
		while int(w.level) < 5 and int(w.xp) >= 3 * int(w.level):
			w["xp"] = int(w.xp) - 3 * int(w.level)
			w["level"] = int(w.level) + 1
			log_msg("%s повысился до Lv%d" % [WORKER_ROLES[str(w.role)].name, int(w.level)], "#ffb454")

func salary_total() -> float:
	var total = 0.0
	for w in workers:
		total += 0.12 * float(w.get("level", 1))
	return total

func contract_best(c: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var bs = -1.0
	for m in models:
		if str(m.type) == str(c.type) and float(m.score) > bs:
			bs = float(m.score)
			best = m
	return best

func contract_ready(c: Dictionary) -> bool:
	if bool(c.get("done", false)):
		return false
	var best = contract_best(c)
	return not best.is_empty() and float(best.score) >= float(c.min_score) and float(best.get("params_b", 0.0)) >= float(c.params_b) * 0.8

func claim_contract(cid: int) -> bool:
	for c in contracts:
		if int(c.get("id", -999)) != cid or bool(c.get("done", false)):
			continue
		if not contract_ready(c):
			log_msg("Нужна модель «%s» ≥ %s с качеством ≥ %d%%" % [MODEL_TYPES[str(c.type)].name, fmt_params(float(c.params_b)), int(c.min_score)], "#ff6b57")
			return false
		c["done"] = true
		money += float(c.reward)
		stats["earned"] = float(stats.get("earned", 0.0)) + float(c.reward)
		rp += 2
		grant_xp(["sales", "devops"])
		log_msg("Заказ выполнен: +%s и +2 RP" % fmt_money(int(c.reward)), "#ffb454")
		save()
		_changed()
		return true
	return false

func _new_contract() -> void:
	var types: Array = MODEL_TYPES.keys()
	var type: String = types[randi_range(0, types.size() - 1)]
	var pmin: float = [0.001, 0.1, 1.0, 7.0, 70.0, 1000.0][randi_range(0, 5)]
	var params_b: float = pmin * randf_range(0.8, 1.6)
	var min_score = randi_range(55, 89)
	var reward = int((pow(maxf(params_b, 0.001), 0.85) * 2600.0 * 1.4 + float(min_score) * 220.0) * randf_range(0.9, 1.4) * (1.5 if research.has("enterprise") else 1.0))
	var clients = ["Финтех «Рога и копыта»", "Ритейл «МаркетПлейс»", "Медстартап «Пульс»", "Логистика «Вектор»", "Медиа «Шум»"]
	contracts.insert(0, {"id": uid_counter, "type": type, "params_b": params_b, "min_score": min_score, "reward": reward, "done": false, "client": clients[randi_range(0, clients.size() - 1)]})
	uid_counter += 1
	if contracts.size() > 6:
		contracts.resize(6)
	log_msg("Новый заказ от %s — вкладка «Заказы»" % contracts[0].client, "#ffb454")
	_changed()

# ---------- тик ----------
func tick(dt: float) -> void:
	game_time += dt
	var a = agg()
	if game_time >= hot_until:
		ambient_hot = 0.0
	for m in models:
		if m.status != "deployed":
			continue
		var inc = model_income(m)
		var cap_users = 200.0 + float(m.score) * 180.0 + 300.0 * log(1.0 + float(m.get("params_b", 0.1)))
		var growth = 1.5 if research.has("viral") else 1.0
		m["users"] = minf(cap_users, float(m.users) + (2.0 + float(m.score) / 6.0) * dt * (0.5 + float(m.users) / 300.0) * growth)
		var got = inc * (0.3 + minf(1.0, float(m.users) / maxf(50.0, cap_users * 0.4)))
		money += got
		m["earned"] = float(m.earned) + got
		stats["earned"] = float(stats.get("earned", 0.0)) + got
	money -= float(a.power_used) * 0.16 * dt
	money -= salary_total() * dt
	if rent_tf > 0.0 and not training.is_empty():
		var rate = float(RENT_OPTS.get(rent_key, {}).get("rate", 0.0))
		if money >= rate * dt:
			money -= rate * dt
		else:
			rent_tf = 0.0
			log_msg("Аренда облака отключена: нет денег", "#ff6b57")
	if not training.is_empty():
		var tr = training
		tr["elapsed"] = float(tr.elapsed) + dt
		var sp = train_speed(a) * float(tr.get("speed_mult", 1.0))
		var tnow = hall_temp(a)
		if tnow > 92.0:
			sp *= 0.45
		if tnow > 108.0 and randf() < 0.02 * maxf(0.25, 1.0 - 0.12 * float(role_levels("devops"))):
			tr["done"] = maxf(0.0, float(tr.done) - float(tr.work) * 0.2)
			log_msg("ПЕРЕГРЕВ! %.0f°C — обучение откатилось на 20%%" % tnow, "#ff6b57")
		tr["done"] = float(tr.done) + sp * dt
		var p = clampf(float(tr.done) / float(tr.work), 0.0, 1.0)
		var loss = 2.9 * exp(-3.1 * p) + 0.06 + randf() * 0.02
		var fc = float(tr.get("forecast", 50.0))
		var acc = fc * (1.0 - exp(-2.9 * p)) / maxf(0.001, 1.0 - exp(-2.9))
		if bool(tr.get("finetune", false)):
			var fm = find_model(int(tr.get("model_id", -1)))
			var bs = float(fm.get("score", 0.0)) if not fm.is_empty() else 0.0
			acc = bs + (fc - bs) * (1.0 - exp(-2.9 * p))
		tr["hist_acc"] = acc
		tr["last_loss"] = loss
		var hist: Array = tr.history
		var tickn = int(tr.get("tickn", 0)) + 1
		tr["tickn"] = tickn
		if tickn % 3 == 0 or p >= 1.0:
			hist.append(Vector3(p, clampf(loss / 3.2, 0.0, 1.0), clampf(acc / 100.0, 0.0, 1.0)))
		if hist.size() > 200:
			hist.remove_at(0)
		tr["history"] = hist
		training = tr
		if float(tr.done) >= float(tr.work):
			_finish_training()
			return
	var ht = hall_temp(a)
	for srv in servers:
		if int(srv.get("rack", -1)) < 0:
			srv["temp"] = clampf(float(srv.temp) + (25.0 - float(srv.temp)) * 0.05, 20.0, 60.0)
			continue
		var cst: Dictionary = srv.get("custom", {})
		var ocf = clampf(float(srv.get("oc", 0.0)), 0.0, 0.3)
		var heat_v = float(cst.get("gpu_heat", 0.0)) * (1.0 + ocf * 1.2) * float(cst.get("heat_mult", 1.0))
		var drift = (ht + heat_v * 6.0 - float(srv.temp)) * 0.04
		srv["temp"] = clampf(float(srv.temp) + drift + randf_range(-0.3, 0.3), 20.0, 130.0)
	if randf() < dt / 42.0:
		var roll = randf()
		if roll < 0.22:
			ambient_hot = 9.0
			hot_until = game_time + 45.0
			log_msg("Жара на улице: +9°C к залу на ~45 сек", "#ff6b57")
		elif roll < 0.42:
			var bonus = randi_range(200, 1000)
			money += bonus
			stats["earned"] = float(stats.get("earned", 0.0)) + bonus
			log_msg("Грант от технопарка: +%s" % fmt_money(bonus), "#ffb454")
		elif roll < 0.58:
			var fine = int(minf(maxf(money, 0.0) * 0.03, 300.0))
			if fine > 0:
				money -= fine
				log_msg("Штраф за пиковую мощность: −%s" % fmt_money(fine), "#ff6b57")
		elif roll < 0.72:
			rp += 1
			log_msg("Инженер вычитал статью по оптимизации — +1 RP", "#a3e635")
		elif roll < 0.86:
			for m in models:
				if m.status == "deployed":
					var cap_u = 200.0 + float(m.score) * 180.0 + 300.0 * log(1.0 + float(m.get("params_b", 0.1)))
					m["users"] = minf(cap_u, float(m.users) + cap_u * 0.15)
			log_msg("Вирусный ролик: +15% пользователей у моделей в проде", "#ffb454")
		else:
			ambient_hot = 6.0
			hot_until = game_time + 20.0
			log_msg("Сбой чиллера: в зале жарче на ~20 сек", "#ff6b57")
	if game_time >= next_contract_at:
		_new_contract()
		next_contract_at = game_time + randf_range(50.0, 90.0)

# ---------- сейв ----------
func save() -> void:
	var data = {
		"money": money, "rp": rp, "stage": stage, "slots_bonus": slots_bonus,
		"servers": servers, "models": models, "research": research, "contracts": contracts,
		"workers": workers, "fab_chips": fab_chips, "fab_rd": fab_rd,
		"rent_key": rent_key, "parts_stock": parts_stock, "uid": uid_counter, "game_time": game_time, "stats": stats,
	}
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	money = float(d.get("money", money))
	rp = int(d.get("rp", 0))
	stage = int(d.get("stage", 0))
	slots_bonus = int(d.get("slots_bonus", 0))
	servers = d.get("servers", servers)
	models = d.get("models", [])
	research = d.get("research", {})
	contracts = d.get("contracts", [])
	workers = d.get("workers", [])
	fab_chips = d.get("fab_chips", [])
	fab_rd = d.get("fab_rd", {})
	rent_key = str(d.get("rent_key", "aws_g6"))
	if not RENT_OPTS.has(rent_key):
		rent_key = "aws_g6"
	parts_stock = d.get("parts_stock", {})
	uid_counter = int(d.get("uid", 1))
	game_time = float(d.get("game_time", 0.0))
	stats = d.get("stats", stats)
	_normalize()
	log_msg("Прогресс загружен: серверов %d, моделей %d" % [servers.size(), models.size()], "#a3e635")

func _normalize() -> void:
	for srv in servers:
		if not srv.has("custom"):
			srv["custom"] = preset_custom(str(srv.get("type", "gpu1")))
		if not srv.has("id"):
			srv["id"] = uid_counter
			uid_counter += 1
		if not srv.has("name"):
			srv["name"] = str(PRESETS.get(str(srv.get("type", "")), {}).get("name", "Сервер"))
		if not srv.has("oc"):
			srv["oc"] = 0.0
		if not srv.has("rack"):
			srv["rack"] = -1
			srv["slot"] = -1
	for m in models:
		if not m.has("params_b"):
			m["params_b"] = 0.1
		if not m.has("arch"):
			m["arch"] = "transformer"
		if not m.has("precision"):
			m["precision"] = "bf16"
		if not m.has("tokens_b"):
			m["tokens_b"] = optimal_tokens(float(m.params_b))
