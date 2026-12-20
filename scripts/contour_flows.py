"""Render the five RetailCo lineage maps from the dbt manifest."""
from base64 import b64encode
from dataclasses import dataclass
from html import escape
import json
from pathlib import Path

import cairocffi as cairo
from cairosvg import svg2png

from check_contours import check
from data_flow import ASSETS, BLUE, COPPER, DBT, GOLD, INK, MUTED, ROOT, RULE, TEAL, Dbt, Postgresql

# Each column specifies a title, a width and the vertical positions of the
# models. All edges, schema names and membership in a mart's lineage come from dbt.
# One slot is 42 units high. Anchor needs additional rows for single-value attributes.
ERP = "categories products stores inventory customers orders order_lines payments returns"
CRM = "promotions promo_participation"
SOURCE_NAMES = set(ERP.split() + CRM.split())
MART_LABELS = {
    'net_sales_daily': 'Чистая выручка',
    'returns_daily': 'Возвраты по дням',
    'inventory_daily': 'Остатки по дням',
    'sales_daily': 'Продажи по дням',
    'customer_ltv': 'LTV клиентов',
    'promo_effect': 'Эффект акций',
    'im_promo': 'Механики акций',
}


def layout(branch):
    if branch == 'inmon':
        return (
            'Inmon', 'Нормализованное ядро в 3НФ',
            'categories products stores inventory customers payments order_lines returns orders '
            'promo_participation promotions',
            [
                ('Наблюдения', 300, {
                    'obs_in_erp__products': 1.6, 'obs_in_erp__customers': 8,
                    'obs_in_erp__payments': 10, 'obs_in_erp__order_lines': 12,
                    'obs_in_erp__orders': 15.4, 'obs_in_crm__promotions': 20,
                }),
                ('Ядро 3НФ', 304, {
                    'int_categories': 0, 'int_product_categories': 1.4, 'int_products': 2.8,
                    'int_stores': 4.2, 'int_inventory': 5.6, 'int_customer_attributes': 7,
                    'int_customers': 8.4, 'int_payments': 9.8, 'int_order_lines': 11.2,
                    'int_returns': 12.6, 'int_order_states': 14, 'int_orders': 15.4,
                    'int_promo_participation': 17, 'int_promotions': 18.5,
                    'int_promotion_versions': 20,
                }),
                ('Витрины', 300, {
                    'dm_inventory_daily': 2.8, 'dm_customer_ltv': 7,
                    'dm_sales_daily': 10, 'dm_net_sales_daily': 13,
                    'dm_returns_daily': 16, 'dm_promo_effect': 19,
                }),
            ])
    if branch == 'kimball':
        return (
            'Kimball', 'Звезда с историей измерений и фактами продаж',
            'inventory categories products stores returns order_lines orders payments customers ' + CRM,
            [
                ('История', 300, {
                    'obs_kim_erp__products': 3.6, 'kim_product_category_history': 5.35,
                    'obs_kim_erp__customers': 13.55, 'kim_customer_history': 15.3,
                    'obs_kim_crm__promotions': 18.8,
                }),
                ('Измерения', 190, {
                    'dim_date': 1.6, 'dim_product': 5.35, 'dim_store': 7.45,
                    'dim_customer': 15.8, 'dim_promo': 18.8,
                }),
                ('Факты и срезы', 273, {
                    'vw_dim_order_date': 0, 'vw_dim_paid_date': 1.6,
                    'vw_dim_delivered_date': 3.2, 'fact_assortment_coverage': 5,
                    'fact_inventory_daily': 6.8, 'fact_returns': 8.8, 'fact_payments': 10.6,
                    'fact_order_lifecycle': 12.4, 'agg_sales_daily': 14.2,
                    'fact_sales': 16.2, 'obt_sales': 19.2,
                }),
                ('Витрины', 238, {
                    'km_sales_daily': 16.2, 'km_customer_ltv': 12.8, 'km_promo_effect': 19.2,
                }),
            ])
    if branch == 'vault':
        return (
            'Data Vault', 'Хабы, связи и спутники с историей изменений',
            'categories products stores inventory customers orders order_lines payments returns ' + CRM,
            [
                ('Хабы и версии', 255, {
                    'h_category': 0, 'h_product': 1.6,
                    'obs_dv_erp__products': 3.2, 'h_store': 4.8,
                    'h_customer': 6.5, 'obs_dv_erp__customers': 8,
                    'obs_dv_erp__orders': 10, 'h_order': 11.7,
                    'h_promo': 16.8, 'obs_dv_crm__promotions': 18.5,
                }),
                ('Связи и спутники', 265, {
                    's_category_erp': 0, 's_product_erp': 1.8, 's_inventory_daily': 3.6,
                    's_customer_erp': 6, 'l_order_customer': 7.6,
                    's_order_lifecycle': 9.2, 's_order_amounts': 10.8,
                    'l_order_line': 12.4, 'l_order_store': 14, 'l_payment_order': 15.5,
                    'l_return_order_line': 17, 's_promo_crm': 18.5, 'l_order_promo': 20,
                }),
                ('Business Vault', 254, {
                    'b_product_categories': 2.2, 's_customer_current': 5, 'pit_customer': 7,
                    'b_order_effective_state': 10,
                }),
                ('Витрины', 235, {
                    'im_inventory_daily': 2.2, 'im_customer_ltv': 6.5, 'im_sales_daily': 10,
                    'im_promo': 15.1, 'im_promo_effect': 19,
                }),
            ])
    if branch == 'anchor':
        attributes = '''
            attr_category_name tie_category_parent tie_product_category attr_store_name
            tie_inventory_on_hand tie_inventory_reserved
            attr_customer_city attr_customer_segment tie_customer_order
            attr_order_channel attr_order_amount attr_order_order_ts attr_order_paid_at
            attr_order_status attr_order_shipped_at attr_order_delivered_at
            attr_order_line_amount tie_order_order_line tie_order_line_product
            tie_return_line attr_return_ts attr_return_qty attr_return_reason attr_return_refund_amount
            tie_payment_order attr_payment_amount attr_payment_refunded_amount attr_payment_refunded_at
            attr_payment_status attr_payment_method attr_payment_paid_ts
            tie_order_promo attr_promo_mechanics
        '''.split()
        return (
            'Anchor', 'Якоря, атрибуты и связи в 6НФ',
            'categories products stores inventory customers orders order_lines returns payments '
            'promo_participation promotions',
            [
                ('Наблюдения', 233, {
                    'obs_anc_erp__products': 3.2, 'obs_anc_erp__customers': 11,
                    'obs_anc_erp__orders': 19, 'obs_anc_erp__order_lines': 27,
                    'obs_anc_erp__payments': 43, 'obs_anc_crm__promotions': 51.2,
                }),
                ('Якоря и кноты', 199, {
                    'anc_category': 0.8, 'anc_product': 3.2, 'anc_store': 5.2,
                    'anc_customer': 9.6, 'knot_segment': 12, 'knot_channel': 15,
                    'anc_order': 19, 'knot_order_status': 21.4, 'anc_order_line': 27,
                    'anc_return': 33.6, 'anc_payment': 43,
                    'anc_promo': 48.8, 'knot_mechanics': 51.2,
                }),
                ('Атрибуты и связи', 246, {name: i*1.6 for i, name in enumerate(attributes)}),
                ('Состояния', 206, {
                    'latest_anc_customer': 10.4, 'latest_anc_order': 19,
                    'latest_anc_order_line': 27, 'latest_anc_return': 33.6,
                    'latest_anc_payment': 43,
                }),
                ('Витрины', 229, {
                    'agg_anc_inventory_daily': 4, 'agg_anc_customer_ltv': 13,
                    'agg_anc_sales_daily': 22, 'agg_anc_returns_daily': 30,
                    'agg_anc_net_sales_daily': 38, 'agg_anc_promo_effect': 48,
                }),
            ])
    if branch == 'medallion':
        order = 'categories products stores inventory customers orders order_lines payments returns ' + CRM
        return (
            'Medallion', 'От исходных записей Bronze через Silver к витринам Gold',
            order, [
                ('Silver', 397, {'slv_' + entity(table): 2 * i for i, table in enumerate(order.split())}),
                ('Gold', 340, {
                    'gld_customer_ltv': 7.5, 'gld_sales_daily': 11, 'gld_promo_effect': 16,
                }),
            ])
    raise ValueError(branch)


def entity(table):
    return ('crm__' if table in CRM.split() else 'erp__') + table


def lineage(manifest, branch):
    models = {node['name']: node for node in manifest['nodes'].values()
              if node['resource_type'] == 'model' and node['original_file_path'].split('/')[1] == branch}
    links = {key: [parent.split('.')[-1] for parent in node['depends_on']['nodes']]
             for key, node in models.items()}
    marts = {key for key, node in models.items()
             if Path(node['original_file_path']).parent.name in {'gold', 'marts'}}
    active = set()
    pending = list(marts)
    while pending:
        name = pending.pop()
        if name not in active:
            active.add(name)
            pending.extend(links.get(name, []))
    return models, links, marts, active


W, H = 2000, 1386
LEFT, RIGHT = 40, W - 40
FONT = 'Liberation Sans, Arial, sans-serif'
MEASURE = cairo.Context(cairo.ImageSurface(cairo.FORMAT_ARGB32, 1, 1))


@dataclass
class Box:
    col: int
    x: float
    y: float
    width: int
    height: int = 46

    @property
    def right(self):
        return self.x + self.width


class Drawing:
    def __init__(self, extra_height=0):
        self.extra_height = extra_height
        height = H + extra_height
        self.svg = [f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
                    f'width="{W}" height="{height}" viewBox="0 0 {W} {height}">',
                    '<rect width="100%" height="100%" fill="white"/>']

    def text(self, x, y, line, size=22, color=INK, bold=False, limit=None, anchor='middle'):
        if limit:
            MEASURE.select_font_face('Liberation Sans', 0, int(bold))
            MEASURE.set_font_size(size)
            size *= min(1, limit / max(MEASURE.text_extents(line)[4], 1))
        self.svg.append(f'<text x="{x}" y="{y + size * .34}" font-size="{size}" font-family="{FONT}" '
                        f'font-weight="{700 if bold else 400}" fill="{color}" text-anchor="{anchor}">'
                        f'{escape(line)}</text>')

    def icon(self, icon, x, y, width, height):
        file = ASSETS / f'{icon}.svg' if isinstance(icon, str) else Path(icon._load_icon(icon))
        mime = 'svg+xml' if file.suffix == '.svg' else 'png'
        data = b64encode(file.read_bytes()).decode()
        self.svg.append(f'<image x="{x-width/2}" y="{y-height/2}" width="{width}" height="{height}" '
                        f'xlink:href="data:image/{mime};base64,{data}"/>')

    def line(self, path, color=RULE, width=2, dash=''):
        self.svg.append(f'<path d="{path}" fill="none" stroke="{color}" stroke-width="{width}" '
                        f'stroke-linecap="round" stroke-dasharray="{dash or "none"}"/>')

    def box(self, box, color, fill):
        self.svg.append(f'<rect x="{box.x}" y="{box.y-box.height/2}" width="{box.width}" '
                        f'height="{box.height}" rx="13" stroke="{color}" stroke-width="1.9" fill="{fill}"/>')

    def tip(self, x, y, color, angle=0):
        self.svg.append(f'<path transform="translate({x} {y}) rotate({angle})" '
                        f'd="M0 0 L-11 -5 L-11 5 Z" fill="{color}"/>')

    def export(self, branch):
        svg2png(bytestring=''.join(self.svg + ['</svg>']).encode(), output_width=3840,
                write_to=str(ROOT / f'docs/data-flow-{branch}.png'))


def draw_frame(pic, branch, title, subtitle, n_models, n_marts):
    pic.text(LEFT, 37, 'RetailCo   /   Потоки данных', 23, BLUE, True, anchor='start')
    pic.text(LEFT, 90, title, 52, INK, True, anchor='start')
    pic.text(LEFT, 137, subtitle, 25, MUTED, anchor='start')
    pic.icon(Postgresql, 887, 65, 75, 75)
    pic.text(887, 129, 'PostgreSQL', 21, INK, True)
    pic.line('M944 67 H1054', MUTED, 2.5, '2 6')
    pic.tip(1062, 67, MUTED)
    pic.text(1002, 46, 'JDBC', 19, MUTED)
    pic.icon('starrocks', 1194, 68, 235, 55)
    pic.text(1194, 129, 'dbt-starrocks', 21, MUTED)
    pic.icon(Dbt, 1446, 66, 81, 81)
    pic.line('M1397 67 H1338', DBT, 2.7, '9 6')
    pic.tip(1330, 67, DBT, 180)
    pic.text(1446, 129, f'make {branch}', 20, INK, True)
    counts = [(11, 'таблиц'), (n_models, 'модели' if n_models % 10 in (2, 3, 4) else 'моделей'),
              (n_marts, 'витрины' if n_marts < 5 else 'витрин')]
    for i, (num, caption) in enumerate(counts):
        x = 1630 + 131 * i
        pic.text(x, 73, str(num), 43, BLUE, True)
        pic.text(x, 120, caption, 21, MUTED)
    pic.line(f'M{LEFT} 170 H{RIGHT}')
    pic.svg.append(f'<g transform="translate(0 {pic.extra_height})">')
    pic.line(f'M{LEFT} 1189 H{RIGHT}')
    pic.text(LEFT, 1235, 'Как читать схему', 26, BLUE, True, anchor='start')
    for y, color, dash, desc in [(1286, BLUE, '', 'Путь данных к витринам'),
                                  (1335, '#8294a4', '3 6', 'Остальные зависимости dbt')]:
        pic.line(f'M40 {y} H115', color, 2.8, dash)
        pic.tip(121, y, color)
        pic.text(140, y, desc, 22, MUTED, anchor='start')
    pic.text(657, 1235, 'Хранение данных', 26, TEAL, True, anchor='start')
    pic.icon('iceberg', 756, 1290, 198, 53)
    pic.icon('lakekeeper', 971, 1290, 58, 58)
    pic.text(1072, 1290, 'Lakekeeper', 23, INK, True)
    pic.icon('rustfs', 1320, 1290, 182, 48)
    for x, cap in [(756, 'Таблицы'), (1040, 'REST-каталог'), (1320, 'Файлы в S3')]:
        pic.text(x, 1345, cap, 21, MUTED)
    if branch == 'kimball':
        pic.text(1727, 1273, 'default_catalog.analytics', 25, TEAL, True)
        pic.text(1727, 1316, 'Звезда и витрины Kimball', 22, MUTED)
    else:
        pic.icon('reconcile', 1588, 1296, 78, 74)
        pic.text(1792, 1273, 'make reconcile', 25, TEAL, True)
        pic.text(1792, 1316, 'Сверка пяти контуров', 22, MUTED)
    pic.svg.append('</g>')


def place(pic, branch, order, columns, models, links, marts):
    tables = order.split()
    inputs = {parents[0]: name for name, parents in links.items()
              if len(parents) == 1 and parents[0] in SOURCE_NAMES}
    assert len(tables) == len(inputs) == 11 and set(tables) == set(inputs) == SOURCE_NAMES
    med = branch == 'medallion'
    slots = ([0.8, 3.2, 5.2, 7.4, 11, 19, 27, 33.6, 43, 49, 51.2]
             if branch == 'anchor' else range(0, 22, 2))
    positions = dict(zip(tables, slots, strict=True))
    columns = [
        ('PostgreSQL', 275 if med else 223, positions),
        ('Bronze' if med else 'Загрузка', 395 if med else 314,
         {inputs[t]: slot for t, slot in positions.items()}),
        *columns,
    ]
    # Leave room for the fan-out from dimensions to facts in the star.
    weights = [0.55, 0.85, 0.95, 1.9, 0.75] if branch == 'kimball' else [1] * (len(columns)-1)
    gap = (RIGHT - LEFT - sum(c[1] for c in columns)) / sum(weights)
    boxes = {}
    x = LEFT
    for col, (title, width, rows) in enumerate(columns):
        color = BLUE if not col else COPPER if col == 1 else GOLD if col == len(columns)-1 else MUTED
        names = sorted({models[name]['schema'].split('.')[-1] for name in rows if name in models})
        schema = ' · '.join(names) if names else 'erp_pg'
        pic.text(x + width/2, 207, title, 27, color, True, width)
        pic.text(x + width/2, 241, schema, 20, TEAL, limit=width)
        for name, slot in rows.items():
            assert name not in boxes, name
            height = 88 if name in marts else 46
            if name in {'latest_anc_order', 'latest_anc_payment'}:
                height = 136
            elif name in {'obs_anc_erp__orders', 'obs_anc_erp__payments', 'latest_anc_return', 'fact_sales', 'obt_sales'}:
                height = 70
            boxes[name] = Box(col, x, 297 + slot*42, width, height)
        if col < len(weights):
            x += width + gap*weights[col]
    if boxes.keys() != models.keys() | SOURCE_NAMES:
        raise ValueError(f'Обновите схему {branch}: {boxes.keys() ^ (models.keys() | SOURCE_NAMES)}')
    return boxes


def draw_links(pic, boxes, links, active):
    edges = [(src, dest) for dest, parents in links.items() for src in parents]
    # Distribute endpoints vertically so every incoming arrowhead stays distinct.
    ports = {}
    for node, box in boxes.items():
        for side in (0, 1):
            group = [edge for edge in edges if edge[side] == node
                     and boxes[edge[1-side]].col != box.col]
            group.sort(key=lambda e: boxes[e[1-side]].y)
            for i, edge in enumerate(group):
                spacing = min(14, (box.height-12)/max(1, len(group)-1))
                ports[edge, side] = box.y + (i-(len(group)-1)/2)*spacing

    # A link that skips a layer must cross that column in a free horizontal lane.
    lanes = {}
    for col in {b.col for b in boxes.values()}:
        nodes = [b for b in boxes.values() if b.col == col]
        vertical = [(boxes[a].y, boxes[b].y) for a, b in edges if boxes[a].col == boxes[b].col == col]
        lanes[col] = [y for y in range(262, 1177 + pic.extra_height)
                      if all(abs(b.y-y) > b.height/2+5 for b in nodes)
                      and not any(min(a, b) < y < max(a, b) for a, b in vertical)]
    for src, dest in sorted(edges, key=lambda e: e[1] in active):
        a, b = boxes[src], boxes[dest]
        color, stroke, dash = (BLUE, 2.6, '') if dest in active else ('#899aaa', 2.0, '4 6')
        if a.col == b.col:
            sign = 1 if b.y > a.y else -1
            x, y = a.x+a.width/2, b.y-sign*(b.height/2+1)
            assert not any(c.col == a.col and min(a.y,b.y) < c.y < max(a.y,b.y)
                           for c in boxes.values())
            pic.line(f'M{x} {a.y+sign*a.height/2} V{y-sign*6}', color, stroke, dash)
            pic.tip(x, y, color, sign*90)
            continue
        assert a.col < b.col, (src, dest)
        y1, y2 = ports[(src,dest), 0], ports[(src,dest), 1]
        path = f'M{a.right} {y1}'
        x, y = a.right, y1
        for col in range(a.col+1, b.col+1):
            target = b if col == b.col else next(c for c in boxes.values() if c.col == col)
            if col == b.col:
                end_y = y2
            else:
                wanted = y1 + (y2-y1)*(col-a.col)/(b.col-a.col)
                end_y = min(lanes[col], key=lambda v: abs(v-wanted))
                lanes[col] = [v for v in lanes[col] if abs(v-end_y) > 5]
            end_x = target.x - (9 if col == b.col else 0)
            d = (end_x-x)*.48
            path += f' C{x+d} {y} {end_x-d} {end_y} {end_x} {end_y}'
            if col != b.col:
                path += f' H{target.right}'
            x, y = target.right, end_y
        pic.line(path, 'white', stroke + 3)
        pic.line(path, color, stroke, dash)
        pic.tip(b.x-1, y2, color)


def render(manifest, branch):
    models, links, marts, active = lineage(manifest, branch)
    title, subtitle, order, columns = layout(branch)
    max_slot = max(slot for _, _, rows in columns for slot in rows.values())
    pic = Drawing(round(42 * max(0, max_slot-20)))
    draw_frame(pic, branch, title, subtitle, len(models), len(marts))
    boxes = place(pic, branch, order, columns, models, links, marts)
    draw_links(pic, boxes, links, active)
    for name, box in boxes.items():
        x, y = box.x + box.width/2, box.y
        if name in marts:
            pic.box(box, '#cf9a2b', '#fff9e9')
            desc = next(label for suffix, label in MART_LABELS.items() if name.endswith(suffix))
            pic.text(x, y-16, desc, 21, GOLD, True, box.width-18)
            pic.text(x, y+16, name, 21, '#775100', limit=box.width-16)
        else:
            border, fill, ink = {
                0: ('#80a7c1', '#f2f8fc', '#185f89'),
                1: ('#d88b54', '#fff7f1', '#a14a11'),
            }.get(box.col, ('#7d9daf', '#f7fafc', INK))
            if name not in active:
                border, fill, ink = '#bdcad2', '#ffffff', '#536879'
            pic.box(box, border, fill)
            line = entity(name).replace('__', '.') if not box.col else name
            pic.text(x, y, line, 21, ink, limit=box.width-18)
    pic.export(branch)
    print(f'{title}: {len(models)} моделей, {sum(map(len, links.values()))} связей')


if __name__ == '__main__':
    manifest_path = ROOT / 'dbt/target/manifest.json'
    if not manifest_path.is_file():
        raise SystemExit('Сначала выполните make contours-check для создания dbt/target/manifest.json')
    data = json.loads(manifest_path.read_text())
    _, errors = check(data)
    if errors:
        raise ValueError('\n'.join(errors))
    for branch in ('inmon', 'kimball', 'vault', 'anchor', 'medallion'):
        render(data, branch)
