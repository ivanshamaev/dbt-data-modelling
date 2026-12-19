"""Render docs/data-flow.svg with Graphviz and diagrams. Run from any directory."""
from html import escape
from pathlib import Path
from tempfile import TemporaryDirectory

from diagrams import Diagram, Edge, Node

ROOT = Path(__file__).resolve().parents[1]
MODELS = ROOT / "dbt/models"
INK, BLUE, GREEN, ORANGE = "#163453", "#225ca2", "#09695f", "#a84622"
ICE, NATIVE = "#e6f1ff", "#dcf5ed"
W = 260
X = [150 + i * 300 for i in range(5)]


def card(key, x, y, h, title, *lines, w=W, bg="white", ink=INK, dark=False):
    """All coordinates are Graphviz points measured from the top left."""
    heading, body = ("white", "#edf6ff") if dark else (ink, INK)
    rows = [f'<TR><TD><FONT COLOR="{heading}" POINT-SIZE="19"><B>{escape(title)}</B></FONT></TD></TR>']
    for line in lines:
        rows.append(f'<TR><TD><FONT COLOR="{body}" POINT-SIZE="16">{escape(line)}</FONT></TD></TR>')
    label = '<<TABLE BORDER="0" CELLBORDER="0" CELLSPACING="2" CELLPADDING="0">' + "".join(rows) + "</TABLE>>"
    return Node(label, nodeid=key, pos=f"{x},{-y}!", width=str(w/72), height=str(h/72),
                fillcolor=bg, color=bg if dark else ink)


def link(a, b, *points, color="#446587", control=False):
    """Route via explicit corners so direct Bronze dependencies bypass staging."""
    start, end = points[-2:]
    x, y = end
    last = (x + 10*((start[0] > x)-(start[0] < x)), y + 10*((start[1] > y)-(start[1] < y)))
    route = [*points[:-1], last]
    spline = [route[0]]
    for p, q in zip(route, route[1:]):
        spline.extend([p, q, q])
    pos = f"e,{x},{-y} " + " ".join(f"{u},{-v}" for u, v in spline)
    a >> Edge(pos=pos, color=color, style="dashed" if control else "solid") >> b


def draw():
    count = len(list(MODELS.rglob("*.sql")))
    card("title", 750, 28, 52, f"RetailCo    /    От генерации до витрин     •     {count} моделей dbt     •     5 методологий",
         w=1460, bg=INK, dark=True)
    gen = card("generator", 178, 132, 106, "Генератор SQL", "meta.seed_history()", "meta.simulate_day()", w=316)
    pg = card("postgres", 554, 132, 106, "PostgreSQL  ·  retailco", "ERP  ·  9 таблиц", "CRM  ·  2 таблицы", w=316)
    sr = card("starrocks", 930, 132, 106, "StarRocks", "JDBC  ·  erp_pg", "Выполнение SQL", w=316, bg=INK, dark=True)
    dbt = card("dbt", 1306, 132, 106, "dbt build", "dbt-starrocks", "Модели SQL и тесты", w=348, ink=ORANGE, bg="#fff0e7")
    link(gen, pg, (336,132), (396,132))
    link(pg, sr, (712,132), (772,132))
    link(dbt, sr, (1132,132), (1088,132), color=ORANGE, control=True)

    bronze = card("bronze", 600, 270, 84, "Общий Bronze   /   iceberg.bronze   /   11 моделей raw_*",
                  "Версии источников для четырёх контуров   ·   10 инкрементальных моделей и 1 таблица",
                  w=1160, bg=BLUE, dark=True)
    med = card("med_source", 1350, 270, 84, "Отдельное чтение", "Те же 11 таблиц", bg=BLUE, dark=True)
    link(sr, bronze, (880,185), (880,228))
    link(sr, med, (980,185), (980,206), (1350,206), (1350,228))

    # Each column groups models by the physical schema where they run.
    columns = [
        ("inmon", "Inmon", "inmon_stage", "11 моделей stg_in_*",
         "inmon_core", "3НФ  ·  10 моделей int_*", "Сущности и их история", "inmon_marts"),
        ("kimball", "Kimball", "kimball_stage", "11 staging + 2 истории",
         "analytics  ·  Звезда", "dim_*  ·  fact_*", "agg_*  ·  obt_sales", "analytics"),
        ("vault", "Data Vault", "vault_stage", "11 моделей staging",
         "vault_core", "Hub  ·  Link  ·  Satellite", "PIT и Bridge", "vault_marts"),
        ("anchor", "Anchor", "anchor_stage", "11 моделей staging",
         "anchor_core", "Якоря, атрибуты и связи", "Knot  ·  latest_anc_*", "anchor_marts"),
        ("medallion", "Medallion", "med_bronze", "11 моделей brz_*",
         "med_silver", "11 моделей slv_*", "Сущности и версии", "med_gold"),
    ]
    for x, (name, title, stage, desc, core, line1, line2, mart) in zip(X, columns):
        internal = name == "kimball"
        color, fill = (GREEN, NATIVE) if internal else (BLUE, ICE)
        s = card(name+"_stage", x, 405, 104, title, stage, desc, ink=BLUE, bg=ICE)
        c = card(name+"_core", x, 558, 106, core, line1, line2, ink=color, bg=fill)
        folder = MODELS / name / ("gold" if name == "medallion" else "marts")
        views = sorted((f.stem for f in folder.glob("*.sql")), key=lambda v: (v == "im_promo", v))
        m = card(name+"_marts", x, 729, 148, mart, *views, bg=color, dark=True)
        link(med if name == "medallion" else bronze, s, (x,312), (x,353))
        if name != "anchor":
            link(s, c, (x,457), (x,505))
        if name != "medallion":
            bypass = [(x+140,312)]
            if name == "anchor":
                bypass = [(x+88,312), (x+88,332), (x+140,332)]
            link(bronze, c, *bypass, (x+140,481), (x+65,481), (x+65,505))
        link(c, m, (x,611), (x,655))
        if name == "inmon":
            link(s, m, (20,405), (0,405), (0,729), (20,729))

    card("outputs", 750, 879, 84, "Витрины пяти контуров    /    15 сопоставимых представлений + im_promo в Data Vault",
         "sales_daily  ·  продажи по дням и каналам      /      customer_ltv  ·  ценность клиента      /      promo_effect  ·  эффект акций",
         w=1460, bg=INK, dark=True)
    card("iceberg", 405, 995, 94, "Синий   /   Apache Iceberg", "Lakekeeper  ·  REST-каталог     /     RustFS  ·  файлы в S3",
         "Все схемы моделей dbt, кроме analytics", w=770, bg=ICE, ink=BLUE)
    card("native", 1155, 995, 94, "Зелёный   /   StarRocks", "default_catalog.analytics   ·   Kimball",
         "13 KPI-запросов к звезде", w=650, bg=NATIVE, ink=GREEN)
    card("legend", 750, 1090, 54, "Стрелки — поток данных     •     Пунктир — команды dbt     •     make reconcile — сверка контуров",
         w=1460, bg="#f3f7fb", ink=INK)


if __name__ == "__main__":
    with TemporaryDirectory() as tmp:
        base = Path(tmp) / "data-flow"
        with Diagram(filename=str(base), outformat="svg", show=False,
                     graph_attr={"layout":"nop2", "splines":"true", "pad":"0.26", "bgcolor":"#f3f7fb"},
                     node_attr={"style":"rounded,filled", "labelloc":"c", "fontname":"DejaVu Sans", "penwidth":"1.4"},
                     edge_attr={"penwidth":"2.4", "arrowsize":"0.95"}):
            draw()
        (ROOT / "docs/data-flow.svg").write_bytes(base.with_suffix(".svg").read_bytes())
