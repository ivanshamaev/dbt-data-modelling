"""Build the self-contained RetailCo flow diagram with Graphviz and diagrams."""
from base64 import b64encode
from html import escape
from pathlib import Path
from tempfile import TemporaryDirectory
from xml.etree import ElementTree as ET

from diagrams import Diagram, Edge, Node
from diagrams.onprem.analytics import Dbt
from diagrams.onprem.database import Postgresql

ROOT = Path(__file__).resolve().parents[1]
MODELS = ROOT / "dbt/models"
ASSETS = Path(__file__).parent / "diagram_assets"
INK, MUTED, BLUE = "#202c37", "#506071", "#08689e"
GREY, RULE, TEAL = "#84919e", "#dde3e8", "#148075"
COPPER, GOLD, DBT = "#ba5514", "#986400", "#e6553b"

# Each row represents a separate dbt branch, not a sequence of methodologies.
# Folder, title, transformation. Row heights follow the number of marts.
BRANCHES = [
    ("inmon", "Inmon", "3НФ · int_*"),
    ("kimball", "Kimball", "Звезда · dim_* · fact_*"),
    ("vault", "Data Vault", "Hub · Link · Satellite"),
    ("anchor", "Anchor", "6НФ → latest_anc_*"),
    ("medallion", "Medallion", "Silver · slv_*"),
]


def models(folder):
    return [path.stem for path in (MODELS / folder).rglob("*.sql")]


def marts(branch):
    names = models(branch + ("/gold" if branch == "medallion" else "/marts"))
    if not names:
        raise ValueError(f"No marts found for {branch}")
    return sorted(names, key=lambda name: (name == "im_promo", name))


def position(x, y, w, h):
    """Use points from the top left. Graphviz expects dimensions in inches."""
    return dict(pos=f"{x},{-y}!", width=str(w / 72), height=str(h / 72))


def label(key, x, y, text, size=19, color=INK, bold=False, width=200):
    family = "Liberation Sans Bold" if bold else "Liberation Sans"
    return Node(text, nodeid=key, shape="plaintext", fontsize=str(size), fontname=family,
                fontcolor=color, **position(x, y, width, size + 6))


def picture(key, x, y, w, h, icon):
    attrs = position(x, y, w, h)
    if isinstance(icon, str):
        return Node(nodeid=key, shape="none", image=str(ASSETS / f"{icon}.svg"), **attrs)
    return icon(nodeid=key, **attrs)


def box(key, x, y, w, h, color=GREY, *, title="", lines=(), ink=INK, solid=False):
    rows = []
    if title:
        rows.append(f'<TR><TD><FONT POINT-SIZE="20" COLOR="{ink}"><B>{escape(title)}</B></FONT></TD></TR>')
    for line in lines:
        rows.append(f'<TR><TD><FONT POINT-SIZE="17" COLOR="{ink}">{escape(line)}</FONT></TD></TR>')
    table = '<<TABLE BORDER="0" CELLBORDER="0" CELLSPACING="0" CELLPADDING="0">'
    text = table + "".join(rows) + "</TABLE>>" if rows else ""
    return Node(text, nodeid=key, color=color, style="rounded" if solid else "rounded,dotted",
                **position(x, y, w, h))


def arrow(a, b, *points, color=MUTED, style="dotted"):
    """Route a Graphviz spline through the specified corners of the lanes."""
    start, (x, y) = points[-2:]
    last = (x + 9 * ((start[0] > x) - (start[0] < x)),
            y + 9 * ((start[1] > y) - (start[1] < y)))
    route = [*points[:-1], last]
    spline = [route[0]]
    for p, q in zip(route, route[1:]):
        spline.extend([p, q, q])
    pos = f"e,{x},{-y} " + " ".join(f"{u},{-v}" for u, v in spline)
    a >> Edge(pos=pos, color=color, style=style) >> b


def draw():
    outputs = {name: marts(name) for name, *_ in BRANCHES}
    heights = {name: max(64, 20 * len(views) + 8) for name, views in outputs.items()}
    top = 300
    bottom = top + sum(heights.values()) + 8 * (len(heights) - 1)
    # Reserve 86 points below the rows for the StarRocks logo and caption.
    footer = bottom + 86
    center, height = (244 + footer) / 2, footer - 244
    for key, x, y, text in [("generation", 152, 28, "Генерация данных"),
                            ("batch", 162, 220, "Пакетная обработка"),
                            ("lake", 124, footer + 64, "Озеро данных")]:
        label(key, x, y, text, 24, BLUE, True, 235)
    for y in (190, footer + 32):
        Node(nodeid=f"rule_{y}", color=RULE, penwidth="0", style="filled", fillcolor=RULE,
             **position(722, y, 1410, 1.5))

    # PostgreSQL runs the generator. dbt sends SQL to StarRocks independently.
    generator = picture("generator", 89, 101, 76, 80, "generator")
    label("history", 265, 76, "meta.seed_history()", 19)
    label("daily", 265, 120, "meta.simulate_day()", 19)
    pg = picture("postgres", 476, 85, 85, 85, Postgresql)
    label("retailco", 476, 146, "PostgreSQL · retailco", 20, INK, True, 250)
    arrow(generator, pg, (134, 98), (424, 98))

    dbt = picture("dbt", 748, 94, 90, 90, Dbt)
    label("build", 887, 81, "dbt build", 26, INK, True)
    label("adapter", 887, 115, "dbt-starrocks", 20, MUTED)
    counts = [(len(models(".")), "моделей dbt"), (len(outputs), "контуров"),
              (sum(map(len, outputs.values())), "витрины")]
    for i, (count, caption) in enumerate(counts):
        x = 1082 + i * 136
        label(f"count_{i}", x, 83, str(count), 36, BLUE, True, 125)
        label(f"caption_{i}", x, 119, caption, 18, MUTED, width=125)

    # Two schemas in one database, read via one external JDBC catalog.
    jdbc = box("erp_pg", 245, center, 122, height)
    picture("jdbc_source", 245, 465, 66, 66, Postgresql)
    label("jdbc", 245, 526, "JDBC", 25, INK, True, 120)
    label("catalog", 245, 558, "erp_pg", 21, BLUE, width=120)
    for schema, y, count in [("ERP", 353, "9 таблиц"), ("CRM", 580, "2 таблицы")]:
        source = picture(schema, 92, y, 76, 86, "database")
        label(schema + "_name", 92, y + 64, schema, 21, INK, True, 125)
        label(schema + "_size", 92, y + 90, count, 18, MUTED, width=125)
        arrow(pg, source, (476, 161), (476, 172), (16, 172), (16, y), (49, y))
        arrow(source, jdbc, (135, y), (184, y))

    warehouse = box("StarRocks", 764, center, 832, height, MUTED, solid=True)
    label("dwh", 1060, 223, "Хранилище данных", 21, TEAL, True, 250)
    arrow(dbt, warehouse, (748, 150), (748, 244), color=DBT, style="dashed")
    label("input", 462, 275, "Загрузка", 25, COPPER, True)
    label("transform", 745, 275, "Ядро / Silver", 24, MUTED, True, 225)
    label("marts", 1039, 275, "Витрины / Gold", 24, GOLD, True, 240)
    for x in (595, 891):
        picture(f"dbt_{x}", x, 275, 36, 36, Dbt)

    for name, title, detail in BRANCHES:
        y = top + heights[name] / 2
        top += heights[name] + 8
        layer = "bronze" if name == "medallion" else "staging"
        schema = "med_bronze" if name == "medallion" else name + "_stage"
        entry = box(schema, 461, y, 178, 64, "#cf783d", title=schema,
                    lines=(f"{len(models(f'{name}/{layer}'))} источников",), ink=COPPER)
        arrow(jdbc, entry, (306, y), (372, y))
        core = box(name, 745, y, 222, 64, title=title, lines=(detail,))
        views = outputs[name]
        mart = box(name + "_marts", 1039, y, 242, heights[name],
                   "#d4a632", lines=views, ink="#775100")
        arrow(entry, core, (550, y), (634, y))
        arrow(core, mart, (856, y), (918, y))
    picture("engine", 580, bottom + 47, 253, 56, "starrocks")
    label("native", 919, bottom + 35, "default_catalog.analytics", 19, TEAL, True, 302)
    label("native_models", 919, bottom + 59, "Звезда и витрины Kimball", 18, MUTED, width=302)

    analytics = box("analytics", 1323, center, 206, height)
    arrow(warehouse, analytics, (1180, center), (1220, center))
    label("use", 1323, 277, "Аналитика", 23, INK, True)
    picture("chart", 1323, 348, 85, 77, "sales")
    for i, text in enumerate(("Продажи по дням", "LTV клиентов", "Эффект акций",
                              "Чистая выручка", "Возвраты и остатки")):
        label(f"metric_{i}", 1323, 413 + i * 27, text, 19)
    picture("compare", 1323, 620, 84, 76, "reconcile")
    label("reconcile", 1323, 705, "make reconcile", 20, TEAL, True)
    label("compare_cores", 1323, 733, "Сверка контуров", 18)
    label("kpi", 1323, 815, "make kpi", 20, TEAL, True)
    label("kimball_kpi", 1323, 843, "13 KPI по звезде", 18)
    label("kimball_star", 1323, 866, "Kimball", 18)

    lake = box("iceberg", 764, footer + 133, 832, 134)
    arrow(warehouse, lake, (696, footer), (696, footer + 66), color=TEAL, style="dashed")
    arrow(lake, warehouse, (832, footer + 66), (832, footer), color=TEAL, style="dashed")
    label("write", 647, footer + 45, "Запись", 17, TEAL, width=90)
    label("read", 882, footer + 45, "Чтение", 17, TEAL, width=90)
    picture("iceberg_format", 480, footer + 114, 197, 55, "iceberg")
    picture("lakekeeper", 690, footer + 114, 70, 70, "lakekeeper")
    label("rest", 798, footer + 116, "Lakekeeper", 25, INK, True, 150)
    picture("rustfs", 1040, footer + 114, 179, 40, "rustfs")
    for x, caption in [(480, "Таблицы Iceberg"), (764, "REST-каталог"), (1040, "Файлы в S3")]:
        label(f"storage_{x}", x, footer + 167, caption, 19, MUTED)


def embed_images(path):
    """Graphviz links to local image files. Embed them for Markdown renderers."""
    svg = "http://www.w3.org/2000/svg"
    xlink = "http://www.w3.org/1999/xlink"
    ET.register_namespace("", svg)
    ET.register_namespace("xlink", xlink)
    tree = ET.parse(path)
    root = tree.getroot()
    root.set("role", "img")
    title = ET.Element(f"{{{svg}}}title")
    root.insert(0, title)
    title.text = "RetailCo · От генерации данных PostgreSQL до витрин dbt"
    for image in root.iter(f"{{{svg}}}image"):
        href = f"{{{xlink}}}href"
        file = Path(image.get(href))
        mime = "svg+xml" if file.suffix == ".svg" else "png"
        data = b64encode(file.read_bytes()).decode("ascii")
        image.set(href, f"data:image/{mime};base64,{data}")
    for text in root.iter(f"{{{svg}}}text"):
        if "Bold" in text.get("font-family", ""):
            text.set("font-weight", "bold")
        text.set("font-family", "Liberation Sans, Arial, sans-serif")
    for path in root.iter(f"{{{svg}}}path"):
        if path.get("stroke-dasharray") == "1,5":
            path.set("stroke-linecap", "round")
    tree.write(ROOT / "docs/data-flow.svg", encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    with TemporaryDirectory() as tmp:
        base = Path(tmp) / "data-flow"
        with Diagram(filename=str(base), outformat="svg", show=False,
                     graph_attr={"layout": "nop2", "splines": "true", "pad": "0.20", "bgcolor": "white"},
                     node_attr={"style": "solid", "margin": "0", "labelloc": "c",
                                "fontname": "Liberation Sans", "penwidth": "1.65"},
                     edge_attr={"penwidth": "1.9", "arrowsize": "0.80"}):
            draw()
        embed_images(base.with_suffix(".svg"))
