#!/usr/bin/env python3
"""Generate the PowerFTP vs FileZilla comparison chart and report assets."""

from __future__ import annotations

import csv
import os
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont
from docx import Document
from docx.enum.table import WD_CELL_VERTICAL_ALIGNMENT, WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Inches, Pt, RGBColor


OUT = Path(__file__).resolve().parent
ROOT = Path(__file__).resolve().parents[3]
BUILD = ROOT / "build" / "benchmark-pos-filezilla"
BUILD.mkdir(parents=True, exist_ok=True)

CHART = OUT / "pos_filezilla_comparison.png"
CSV_PATH = OUT / "pos_filezilla_metrics.csv"
DOCX_PATH = BUILD / "PowerFTP-vs-FileZilla-pos-comparison.docx"

FONT_DIR = Path(os.environ.get("WINDIR", r"C:\Windows")) / "Fonts"

INK = "#0F172A"
MUTED = "#64748B"
LINE = "#E2E8F0"
WHITE = "#FFFFFF"
PANEL_BG = "#F8FAFC"
PFTP = "#0D9488"
FZ_AUTO = "#D97706"
FZ_BINARY = "#2563EB"
GOOD = "#059669"
BAD = "#DC2626"

INK_HEX = "0F172A"
MUTED_HEX = "64748B"
TEAL_HEX = "0F766E"
GOOD_HEX = "047857"
BAD_HEX = "B91C1C"
PFTP_HEX = "0F766E"
FZ_AUTO_HEX = "B45309"
FZ_BINARY_HEX = "1D4ED8"


def format_duration(seconds: int) -> str:
    minutes, remainder = divmod(int(seconds), 60)
    return f"{minutes}m{remainder:02d}s"


def load_font(name: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONT_DIR / name), size)


def draw_wrapped(
    draw: ImageDraw.ImageDraw,
    x: int,
    y: int,
    text: str,
    font: ImageFont.FreeTypeFont,
    fill: str,
    max_width: int,
    line_height: int,
) -> int:
    words = text.split()
    lines: list[str] = []
    current = ""
    for word in words:
        candidate = f"{current} {word}".strip()
        if draw.textlength(candidate, font=font) <= max_width or not current:
            current = candidate
        else:
            lines.append(current)
            current = word
    if current:
        lines.append(current)
    for line in lines:
        draw.text((x, y), line, font=font, fill=fill, anchor="la")
        y += line_height
    return y


def draw_panel(
    draw: ImageDraw.ImageDraw,
    box: tuple[int, int, int, int],
    title: str,
    subtitle: str,
    fonts: dict[str, ImageFont.FreeTypeFont],
) -> None:
    draw.rounded_rectangle(box, radius=28, fill=WHITE, outline=LINE, width=2)
    x, y, _, _ = box
    draw.text((x + 40, y + 30), title, font=fonts["panel_title"], fill=INK)
    draw.text((x + 40, y + 78), subtitle, font=fonts["panel_sub"], fill=MUTED)


def build_chart() -> None:
    width, height = 2400, 1500
    image = Image.new("RGB", (width, height), PANEL_BG)
    draw = ImageDraw.Draw(image)
    fonts = {
        "title": load_font("segoeuib.ttf", 64),
        "subtitle": load_font("segoeui.ttf", 30),
        "panel_title": load_font("segoeuib.ttf", 36),
        "panel_sub": load_font("segoeui.ttf", 23),
        "label": load_font("segoeuib.ttf", 28),
        "label_small": load_font("segoeuib.ttf", 26),
        "detail": load_font("segoeui.ttf", 21),
        "value": load_font("segoeuib.ttf", 30),
        "status": load_font("segoeuib.ttf", 34),
        "note": load_font("segoeui.ttf", 21),
    }

    margin, gap, top, bottom_margin = 70, 32, 198, 86
    panel_width = (width - 2 * margin - gap) // 2
    panel_height = (height - top - bottom_margin - gap) // 2
    left_x, right_x = margin, margin + panel_width + gap
    top_y, bottom_y = top, top + panel_height + gap
    boxes = {
        "time": (left_x, top_y, left_x + panel_width, top_y + panel_height),
        "files": (right_x, top_y, right_x + panel_width, top_y + panel_height),
        "line_endings": (left_x, bottom_y, left_x + panel_width, bottom_y + panel_height),
        "git": (right_x, bottom_y, right_x + panel_width, bottom_y + panel_height),
    }

    draw.text(
        (margin, 44),
        "pos folder download: PowerFTP vs FileZilla",
        font=fonts["title"],
        fill=INK,
        anchor="la",
    )
    draw.text(
        (margin, 118),
        "easy2ticket.com  ·  plain FTP  ·  2 concurrent transfers  ·  same remote folder",
        font=fonts["subtitle"],
        fill=MUTED,
        anchor="la",
    )
    draw.line((margin, 170, width - margin, 170), fill=LINE, width=2)

    # Transfer time
    box = boxes["time"]
    draw_panel(
        draw,
        box,
        "Transfer time",
        "Main-pass transfer phase; manual retry time is additional",
        fonts,
    )
    x, y, x2, y2 = box
    base_x = x + 370
    max_width = x2 - 205 - base_x
    max_seconds = 1500
    rows = [
        ("PowerFTP", "1.32 successful retry", 1279, PFTP),
        ("FileZilla Auto", "Auto; +3m07s manual retry", 1299, FZ_AUTO),
        ("FileZilla Binary", "Binary; +2m47s manual retry", 1289, FZ_BINARY),
    ]
    for index, (label, detail, seconds, color) in enumerate(rows):
        row_y = y + 142 + index * 106
        draw.text((x + 40, row_y), label, font=fonts["label"], fill=INK, anchor="la")
        draw.text(
            (x + 40, row_y + 41),
            detail,
            font=fonts["detail"],
            fill=MUTED,
            anchor="la",
        )
        bar_width = max(6, round(seconds / max_seconds * max_width))
        draw.rounded_rectangle(
            (base_x, row_y + 7, base_x + bar_width, row_y + 47),
            radius=15,
            fill=color,
        )
        draw.text(
            (base_x + bar_width + 16, row_y + 2),
            format_duration(seconds),
            font=fonts["value"],
            fill=INK,
            anchor="la",
        )
    note = (
        "PowerFTP: successful 1.32 retry transfer phase. FileZilla totals including manual "
        "retry: 24m46s (Auto) and 24m16s (Binary). 1.33 adds automatic retry."
    )
    draw_wrapped(
        draw,
        x + 40,
        y2 - 90,
        note,
        fonts["note"],
        MUTED,
        panel_width - 80,
        27,
    )

    # Files delivered
    box = boxes["files"]
    draw_panel(
        draw,
        box,
        "Files delivered",
        "Final count after retry; all 16,086 common files present",
        fonts,
    )
    x, y, x2, y2 = box
    baseline = y2 - 170
    chart_top = y + 165
    max_files = 17000
    slot = (panel_width - 120) / 3
    draw.line((x + 80, baseline, x2 - 80, baseline), fill="#CBD5E1", width=2)
    file_rows = [
        ("PowerFTP", 16086, PFTP),
        ("FileZilla Auto", 16088, FZ_AUTO),
        ("FileZilla Binary", 16088, FZ_BINARY),
    ]
    for index, (label, count, color) in enumerate(file_rows):
        center_x = int(x + 60 + slot * (index + 0.5))
        bar_height = round(count / max_files * (baseline - chart_top))
        draw.rounded_rectangle(
            (center_x - 58, baseline - bar_height, center_x + 58, baseline),
            radius=16,
            fill=color,
        )
        draw.text(
            (center_x, baseline - bar_height - 28),
            f"{count:,}",
            font=fonts["value"],
            fill=INK,
            anchor="mm",
        )
        draw.text(
            (center_x, baseline + 30),
            label,
            font=fonts["label_small"],
            fill=INK,
            anchor="mm",
        )
    file_note = [
        "PowerFTP ran before two new remote exports appeared:",
        "export/CNN Warehouse/export_20261231_202744.zip",
        "export/CNN Warehouse/stock_20261231_202743.txt",
    ]
    for index, line in enumerate(file_note):
        draw.text(
            (x + 40, y2 - 90 + index * 27),
            line,
            font=fonts["note"],
            fill=MUTED,
            anchor="la",
        )

    # Line-ending changes
    box = boxes["line_endings"]
    draw_panel(
        draw,
        box,
        "Line-ending changes",
        "Common files whose bytes differ from the PowerFTP copy",
        fonts,
    )
    x, y, x2, y2 = box
    base_x = x + 370
    max_width = x2 - 205 - base_x
    max_changed = 7000
    changed_rows = [
        ("PowerFTP", "baseline", 0, PFTP),
        ("FileZilla Auto", "Auto/ASCII mode", 6280, FZ_AUTO),
        ("FileZilla Binary", "Binary mode", 0, FZ_BINARY),
    ]
    for index, (label, detail, count, color) in enumerate(changed_rows):
        row_y = y + 142 + index * 106
        draw.text((x + 40, row_y), label, font=fonts["label"], fill=INK, anchor="la")
        draw.text(
            (x + 40, row_y + 41),
            detail,
            font=fonts["detail"],
            fill=MUTED,
            anchor="la",
        )
        bar_width = round(count / max_changed * max_width)
        if bar_width > 0:
            draw.rounded_rectangle(
                (base_x, row_y + 7, base_x + bar_width, row_y + 47),
                radius=15,
                fill=color,
            )
        else:
            draw.rounded_rectangle(
                (base_x, row_y + 19, base_x + 6, row_y + 35),
                radius=3,
                fill=color,
            )
        draw.text(
            (base_x + bar_width + 18, row_y + 2),
            f"{count:,}",
            font=fonts["value"],
            fill=INK,
            anchor="la",
        )
    line_note = (
        "Auto/ASCII: 6,280 common files converted LF→CRLF (5,298 in .git); the extra "
        "stock_20261231_202743.txt grew by 347 bytes. Binary: 0 differing bytes across "
        "all 16,086 common files."
    )
    draw_wrapped(
        draw,
        x + 40,
        y2 - 102,
        line_note,
        fonts["note"],
        MUTED,
        panel_width - 80,
        26,
    )

    # Git repository integrity
    box = boxes["git"]
    draw_panel(
        draw,
        box,
        "Git repository integrity",
        "git fsck --full on the downloaded copy",
        fonts,
    )
    x, y, x2, y2 = box
    git_rows = [
        ("PowerFTP", True, "git fsck exit 0"),
        ("FileZilla Auto", False, "corrupt loose object"),
        ("FileZilla Binary", True, "git fsck exit 0"),
    ]
    column_width = (panel_width - 80) / 3
    for index, (label, ok, detail) in enumerate(git_rows):
        center_x = int(x + 40 + column_width * (index + 0.5))
        draw.text(
            (center_x, y + 153),
            label,
            font=fonts["label_small"],
            fill=INK,
            anchor="mm",
        )
        center_y = y + 283
        radius = 55
        draw.ellipse(
            (
                center_x - radius,
                center_y - radius,
                center_x + radius,
                center_y + radius,
            ),
            fill="#DCFCE7" if ok else "#FEE2E2",
        )
        if ok:
            draw.line(
                [
                    (center_x - 24, center_y + 1),
                    (center_x - 6, center_y + 20),
                    (center_x + 28, center_y - 21),
                ],
                fill=GOOD,
                width=12,
                joint="curve",
            )
        else:
            draw.line(
                (center_x - 20, center_y - 20, center_x + 20, center_y + 20),
                fill=BAD,
                width=12,
            )
            draw.line(
                (center_x + 20, center_y - 20, center_x - 20, center_y + 20),
                fill=BAD,
                width=12,
            )
        draw.text(
            (center_x, center_y + 92),
            "PASS" if ok else "FAIL",
            font=fonts["status"],
            fill=GOOD if ok else BAD,
            anchor="mm",
        )
        draw.text(
            (center_x, center_y + 137),
            detail,
            font=fonts["detail"],
            fill=MUTED,
            anchor="mm",
        )
    git_note = (
        "FileZilla Auto fails git fsck with a corrupt loose object (59a0aa…); "
        "PowerFTP and FileZilla Binary pass."
    )
    draw_wrapped(
        draw,
        x + 40,
        y2 - 92,
        git_note,
        fonts["note"],
        MUTED,
        panel_width - 80,
        27,
    )

    draw.text(
        (margin, height - 58),
        "Source: easy2ticket.com  ·  /domains/cnn-distribution.com/public_html/pos",
        font=fonts["note"],
        fill=MUTED,
        anchor="la",
    )
    draw.text(
        (width - margin, height - 58),
        "Measured 2026-12-31 → 2027-01-01  ·  SHA-256 & git fsck checked",
        font=fonts["note"],
        fill=MUTED,
        anchor="ra",
    )

    image.save(CHART, format="PNG", optimize=True)


def set_run_font(
    run,
    size: float = 10,
    bold: bool = False,
    color: str = INK_HEX,
    italic: bool = False,
    font: str = "Segoe UI",
) -> None:
    run.font.name = font
    run.font.size = Pt(size)
    run.bold = bold
    run.italic = italic
    run.font.color.rgb = RGBColor.from_string(color)
    rpr = run._element.get_or_add_rPr()
    rfonts = rpr.get_or_add_rFonts()
    rfonts.set(qn("w:eastAsia"), font)


def add_para(
    doc: Document,
    text: str = "",
    *,
    size: float = 10,
    bold: bool = False,
    color: str = INK_HEX,
    before: float = 0,
    after: float = 4,
    align: WD_ALIGN_PARAGRAPH | None = None,
    italic: bool = False,
    line_spacing: float = 1.05,
    font: str = "Segoe UI",
):
    paragraph = doc.add_paragraph()
    paragraph.paragraph_format.space_before = Pt(before)
    paragraph.paragraph_format.space_after = Pt(after)
    paragraph.paragraph_format.line_spacing = line_spacing
    if align is not None:
        paragraph.alignment = align
    if text:
        run = paragraph.add_run(text)
        set_run_font(run, size=size, bold=bold, color=color, italic=italic, font=font)
    return paragraph


def add_heading(doc: Document, text: str, level: int = 1, size: float = 15):
    paragraph = doc.add_heading(level=level)
    paragraph.paragraph_format.space_before = Pt(5 if level == 1 else 4)
    paragraph.paragraph_format.space_after = Pt(3)
    paragraph.paragraph_format.keep_with_next = True
    run = paragraph.add_run(text)
    set_run_font(run, size=size, bold=True, color=INK_HEX)
    return paragraph


def add_bullet(doc: Document, text: str, size: float = 9.5):
    paragraph = doc.add_paragraph(style="List Bullet")
    paragraph.paragraph_format.space_before = Pt(0)
    paragraph.paragraph_format.space_after = Pt(2)
    paragraph.paragraph_format.line_spacing = 1.0
    run = paragraph.add_run(text)
    set_run_font(run, size=size, color=INK_HEX)
    return paragraph


def set_cell_shading(cell, fill: str) -> None:
    tc_pr = cell._tc.get_or_add_tcPr()
    shading = OxmlElement("w:shd")
    shading.set(qn("w:val"), "clear")
    shading.set(qn("w:color"), "auto")
    shading.set(qn("w:fill"), fill)
    tc_pr.append(shading)


def set_cell_margins(cell, top: int = 55, left: int = 90, bottom: int = 55, right: int = 90) -> None:
    tc_pr = cell._tc.get_or_add_tcPr()
    margins = OxmlElement("w:tcMar")
    for name, value in (("top", top), ("left", left), ("bottom", bottom), ("right", right)):
        node = OxmlElement(f"w:{name}")
        node.set(qn("w:w"), str(value))
        node.set(qn("w:type"), "dxa")
        margins.append(node)
    tc_pr.append(margins)


def set_table_borders(table, color: str = "CBD5E1", size: int = 4) -> None:
    tbl_pr = table._tbl.tblPr
    borders = OxmlElement("w:tblBorders")
    for edge in ("top", "left", "bottom", "right", "insideH", "insideV"):
        node = OxmlElement(f"w:{edge}")
        node.set(qn("w:val"), "single")
        node.set(qn("w:sz"), str(size))
        node.set(qn("w:space"), "0")
        node.set(qn("w:color"), color)
        borders.append(node)
    tbl_pr.append(borders)


def set_repeat_header(row) -> None:
    tr_pr = row._tr.get_or_add_trPr()
    header = OxmlElement("w:tblHeader")
    header.set(qn("w:val"), "true")
    tr_pr.append(header)


def set_cell_text(
    cell,
    text: str,
    *,
    size: float = 8.5,
    bold: bool = False,
    color: str = INK_HEX,
    align: WD_ALIGN_PARAGRAPH = WD_ALIGN_PARAGRAPH.LEFT,
    font: str = "Segoe UI",
) -> None:
    cell.text = ""
    paragraph = cell.paragraphs[0]
    paragraph.alignment = align
    paragraph.paragraph_format.space_before = Pt(0)
    paragraph.paragraph_format.space_after = Pt(0)
    paragraph.paragraph_format.line_spacing = 1.0
    run = paragraph.add_run(text)
    set_run_font(run, size=size, bold=bold, color=color, font=font)


def set_table_widths(table, widths: list[float]) -> None:
    table.autofit = False
    for row in table.rows:
        for index, width_inches in enumerate(widths):
            row.cells[index].width = Inches(width_inches)


def add_kpi_cards(doc: Document) -> None:
    cards = [
        ("21m19s", "POWERFTP · 1.32 successful retry", PFTP_HEX, "E6FFFA"),
        ("21m39s", "FILEZILLA AUTO · 24m46s with manual retry", FZ_AUTO_HEX, "FFF7ED"),
        ("21m29s", "FILEZILLA BINARY · 24m16s with manual retry", FZ_BINARY_HEX, "EFF6FF"),
        ("Byte-exact", "16,086 COMMON FILES · SHA-256 after Binary mode", GOOD_HEX, "F0FDF4"),
    ]
    table = doc.add_table(rows=1, cols=4)
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = False
    for index, (value, label, value_color, fill) in enumerate(cards):
        cell = table.rows[0].cells[index]
        cell.width = Inches(2.475)
        cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
        set_cell_shading(cell, fill)
        set_cell_margins(cell, top=120, left=140, bottom=120, right=120)
        cell.text = ""
        value_paragraph = cell.paragraphs[0]
        value_paragraph.alignment = WD_ALIGN_PARAGRAPH.LEFT
        value_paragraph.paragraph_format.space_after = Pt(2)
        value_run = value_paragraph.add_run(value)
        set_run_font(value_run, size=21, bold=True, color=value_color)
        label_paragraph = cell.add_paragraph()
        label_paragraph.alignment = WD_ALIGN_PARAGRAPH.LEFT
        label_paragraph.paragraph_format.space_after = Pt(0)
        label_run = label_paragraph.add_run(label)
        set_run_font(label_run, size=7.2, bold=True, color=MUTED_HEX)
    set_table_borders(table, color="FFFFFF", size=22)
    add_para(doc, "", after=1, line_spacing=1.0)


def add_results_table(doc: Document) -> None:
    headers = ["Metric", "PowerFTP", "FileZilla Auto", "FileZilla Binary"]
    rows = [
        ["Version / run", "1.32 successful retry", "3.72.1 · Auto mode", "3.72.1 · Binary mode"],
        ["Final files / folders", "16,086 / 770", "16,088 / 771", "16,088 / 771"],
        ["Total bytes", "1,489,378,045", "1,524,557,521", "1,521,575,936"],
        ["Main-pass transfer", "21m 19s", "21m 39s", "21m 29s"],
        ["Including manual retry", "Successful retry only", "24m 46s", "24m 16s"],
        [
            "Transfer-phase rate",
            "1.16 MB/s · 12.6 files/s",
            "1.17 MB/s · 12.4 files/s",
            "1.18 MB/s · 12.5 files/s",
        ],
        ["Timeouts", "0 in successful retry", "1 · bug.svg", "1 · heart.svg"],
    ]
    widths = [2.05, 2.62, 2.62, 2.61]
    table = doc.add_table(rows=1 + len(rows), cols=4)
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = False
    for col, header in enumerate(headers):
        cell = table.rows[0].cells[col]
        set_cell_shading(cell, TEAL_HEX)
        set_cell_text(
            cell,
            header,
            size=8.7,
            bold=True,
            color="FFFFFF",
            align=WD_ALIGN_PARAGRAPH.LEFT if col == 0 else WD_ALIGN_PARAGRAPH.RIGHT,
        )
    set_repeat_header(table.rows[0])
    for row_index, values in enumerate(rows, start=1):
        fill = "FFFFFF" if row_index % 2 else "F8FAFC"
        for col, value in enumerate(values):
            cell = table.rows[row_index].cells[col]
            set_cell_shading(cell, "F1F5F9" if col == 0 else fill)
            set_cell_text(
                cell,
                value,
                size=8.4,
                bold=(col == 0),
                color=INK_HEX,
                align=WD_ALIGN_PARAGRAPH.LEFT if col == 0 else WD_ALIGN_PARAGRAPH.RIGHT,
            )
    for row in table.rows:
        for cell in row.cells:
            set_cell_margins(cell, top=50, left=85, bottom=50, right=85)
    set_table_borders(table, color="CBD5E1", size=4)
    set_table_widths(table, widths)


def add_verification_table(doc: Document) -> None:
    headers = ["Check", "PowerFTP", "FileZilla Auto", "FileZilla Binary"]
    rows = [
        ["Common files present", "16,086", "16,086", "16,086"],
        ["SHA-256 identical", "Baseline", "9,806 same-size files", "16,086 of 16,086"],
        ["Files with changed bytes", "0", "6,280 · line endings only", "0"],
        ["New remote files present", "0", "2", "2"],
        ["Git repository", "PASS · git fsck exit 0", "FAIL · corrupt loose object", "PASS · git fsck exit 0"],
    ]
    widths = [2.05, 2.55, 2.70, 2.60]
    table = doc.add_table(rows=1 + len(rows), cols=4)
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = False
    for col, header in enumerate(headers):
        cell = table.rows[0].cells[col]
        set_cell_shading(cell, TEAL_HEX)
        set_cell_text(cell, header, size=8.7, bold=True, color="FFFFFF")
    set_repeat_header(table.rows[0])
    for row_index, values in enumerate(rows, start=1):
        fill = "FFFFFF" if row_index % 2 else "F8FAFC"
        for col, value in enumerate(values):
            cell = table.rows[row_index].cells[col]
            color = INK_HEX
            if row_index == 5 and col > 0:
                color = GOOD_HEX if "PASS" in value else BAD_HEX
            set_cell_shading(cell, "F1F5F9" if col == 0 else fill)
            set_cell_text(
                cell,
                value,
                size=8.4,
                bold=(col == 0 or (row_index == 5 and col > 0)),
                color=color,
            )
    for row in table.rows:
        for cell in row.cells:
            set_cell_margins(cell, top=52, left=85, bottom=52, right=85)
    set_table_borders(table, color="CBD5E1", size=4)
    set_table_widths(table, widths)


def add_page_field(paragraph) -> None:
    run = paragraph.add_run("Page ")
    set_run_font(run, size=8, color=MUTED_HEX)
    field_run = paragraph.add_run()
    set_run_font(field_run, size=8, color=MUTED_HEX)
    begin = OxmlElement("w:fldChar")
    begin.set(qn("w:fldCharType"), "begin")
    instruction = OxmlElement("w:instrText")
    instruction.set(qn("xml:space"), "preserve")
    instruction.text = "PAGE"
    end = OxmlElement("w:fldChar")
    end.set(qn("w:fldCharType"), "end")
    field_run._r.append(begin)
    field_run._r.append(instruction)
    field_run._r.append(end)


def add_footer(section, usable_width: float) -> None:
    footer = section.footer
    paragraph = footer.paragraphs[0]
    paragraph.text = ""
    paragraph.paragraph_format.space_before = Pt(0)
    paragraph.paragraph_format.space_after = Pt(0)
    paragraph.paragraph_format.tab_stops.add_tab_stop(
        Inches(usable_width), alignment=2
    )
    run = paragraph.add_run(
        "PowerFTP vs FileZilla · pos folder download comparison · 2027-01-01\t"
    )
    set_run_font(run, size=8, color=MUTED_HEX)
    add_page_field(paragraph)


def build_docx() -> None:
    doc = Document()
    section = doc.sections[0]
    section.orientation = 1
    section.page_width = Inches(11)
    section.page_height = Inches(8.5)
    section.left_margin = Inches(0.55)
    section.right_margin = Inches(0.55)
    section.top_margin = Inches(0.45)
    section.bottom_margin = Inches(0.42)
    section.header_distance = Inches(0.2)
    section.footer_distance = Inches(0.2)
    usable_width = 9.9

    normal = doc.styles["Normal"]
    normal.font.name = "Segoe UI"
    normal.font.size = Pt(10)
    normal.font.color.rgb = RGBColor.from_string(INK_HEX)
    normal.paragraph_format.space_after = Pt(3)
    normal.paragraph_format.line_spacing = 1.05

    doc.core_properties.title = "PowerFTP vs FileZilla: pos folder download comparison"
    doc.core_properties.subject = "Download speed, content integrity and timeout behavior"
    doc.core_properties.author = "PowerFTP benchmark"
    doc.core_properties.comments = "Measured 2026-12-31 to 2027-01-01."
    add_footer(section, usable_width)

    add_para(
        doc,
        "BENCHMARK REPORT  ·  1 JANUARY 2027",
        size=8.5,
        bold=True,
        color=TEAL_HEX,
        after=1,
    )
    add_para(
        doc,
        "PowerFTP vs FileZilla: pos folder download",
        size=23,
        bold=True,
        color=INK_HEX,
        after=1,
        line_spacing=1.0,
    )
    add_para(
        doc,
        "easy2ticket.com  ·  plain FTP  ·  2 concurrent transfers  ·  "
        "16,086 common files checked byte-for-byte",
        size=10,
        color=MUTED_HEX,
        after=7,
    )
    add_kpi_cards(doc)

    add_heading(doc, "At a glance", level=2, size=12)
    add_bullet(
        doc,
        "Speed is effectively tied: the successful transfer phases were 21m19s "
        "(PowerFTP), 21m39s (FileZilla Auto), and 21m29s (FileZilla Binary), about "
        "1.16–1.18 MB/s for this 16k-file folder.",
    )
    add_bullet(
        doc,
        "Only FileZilla's Binary mode is byte-correct: all 16,086 common files match "
        "PowerFTP by SHA-256, and both the PowerFTP and Binary copies pass git fsck.",
    )
    add_bullet(
        doc,
        "FileZilla Auto rewrote line endings in 6,280 common files (5,298 inside .git), "
        "making its Git copy unreadable. The extra size is not extra content.",
    )
    add_bullet(
        doc,
        "The 16,086 vs 16,088 count difference is not missing data: two new remote "
        "export files appeared in export/CNN Warehouse after the PowerFTP run.",
    )

    add_heading(doc, "Results", level=2, size=12)
    add_results_table(doc)
    add_para(doc, "", after=0, line_spacing=1.0)
    setup = (
        "Test setup — Both clients used plain FTP, passive mode, two concurrent transfers, "
        "and the same remote folder. PowerFTP 1.32 retrieved pos into an existing "
        "C:\\xampp\\htdocs\\pos on 2026-12-31 (successful retry transfer phase, "
        "18:08:31–18:29:50 local). FileZilla 3.72.1 retrieved into empty folders on "
        "2027-01-01: Auto 00:08:42–00:33:28 and Binary 00:45:28–01:09:44, including "
        "each manual retry. PowerFTP enumerates before transferring; FileZilla scans "
        "while transferring. FileZilla totals for Auto and Binary include manual retry."
    )
    add_para(doc, setup, size=8.2, color=MUTED_HEX, after=0, line_spacing=1.02)

    doc.add_page_break()
    add_heading(doc, "Comparison chart", level=1, size=15)
    add_para(
        doc,
        "Same remote folder, same server, plain FTP and two concurrent transfers. "
        "The counts and byte checks come from the downloaded trees.",
        size=9.5,
        color=MUTED_HEX,
        after=4,
    )
    picture_paragraph = doc.add_paragraph()
    picture_paragraph.alignment = WD_ALIGN_PARAGRAPH.CENTER
    picture_paragraph.paragraph_format.space_before = Pt(0)
    picture_paragraph.paragraph_format.space_after = Pt(2)
    picture_paragraph.add_run().add_picture(str(CHART), width=Inches(9.9))
    add_para(
        doc,
        "Chart 1. Transfer phase, delivered files, byte-level line-ending changes, "
        "and Git integrity. PowerFTP timing is its successful 1.32 retry transfer phase; "
        "1.33 adds automatic retry.",
        size=8.2,
        color=MUTED_HEX,
        after=0,
        align=WD_ALIGN_PARAGRAPH.CENTER,
    )

    doc.add_page_break()
    add_heading(doc, "Content verification", level=1, size=15)
    add_para(
        doc,
        "Every common file was compared. SHA-256 checks covered all 16,086 common files; "
        "Auto-mode size differences were separately proven to be line-ending conversion.",
        size=9.3,
        color=MUTED_HEX,
        after=4,
    )
    add_verification_table(doc)

    add_heading(doc, "What differed", level=2, size=12)
    add_bullet(
        doc,
        "Only in FileZilla: export/CNN Warehouse/export_20261231_202744.zip "
        "(32,153,428 bytes) and export/CNN Warehouse/stock_20261231_202743.txt "
        "(44,463 bytes in the verified Binary copy). Their timestamped names place "
        "creation at 20:27 on 2026-12-31, after PowerFTP completed at 18:30. FileZilla "
        "Auto's copy of the text file is 44,810 bytes because of CRLF expansion.",
        size=9.1,
    )
    add_bullet(
        doc,
        "FileZilla Auto changed line endings in 6,280 common files: 4,716 normalized "
        "CRLF and 1,564 had every LF expanded; 5,298 affected files are under .git. "
        "The 9,806 common files that kept their size all matched SHA-256.",
        size=9.1,
    )
    add_bullet(
        doc,
        "The Auto copy fails git fsck (corrupt loose object 59a0aa…). The PowerFTP "
        "and FileZilla Binary copies both pass git fsck exit 0, and FileZilla Binary "
        "has zero SHA-256 mismatches across all 16,086 common files.",
        size=9.1,
    )

    add_heading(doc, "Timeout behavior", level=2, size=12)
    add_bullet(
        doc,
        "FileZilla recorded one timeout per run: pos/lib/font-awesome/6.4.2/svgs/solid/"
        "bug.svg (1,154 bytes) in Auto, and heart.svg (563 bytes) in Binary. It left "
        "each item in Failed transfers and required manual Reset and requeue selected "
        "files + Process Queue; both retries then succeeded.",
        size=9.1,
    )
    add_bullet(
        doc,
        "PowerFTP 1.32's initial attempt failed the whole folder on a passive-connection "
        "timeout; the retry succeeded. Version 1.33 now retries the passive data "
        "connection internally, so one timeout should not abort the folder.",
        size=9.1,
    )

    add_heading(doc, "Recommendation", level=2, size=12)
    add_para(
        doc,
        "Use FileZilla's Binary transfer type for source trees, Git repositories and "
        "byte-exact deployments. Auto/ASCII mode is unsuitable for this folder. The "
        "PowerFTP copy is still valid but predates the two new remote exports; re-download "
        "with PowerFTP or copy those two files to bring it current.",
        size=9.3,
        after=3,
    )
    add_para(
        doc,
        "Method note — PowerFTP timing is from the successful 1.32 retry, before 1.33 "
        "was installed; no fresh 1.33 benchmark was run. The PowerFTP run reused an "
        "existing folder tree, while FileZilla created empty targets, so the timing is "
        "directional rather than a controlled speed benchmark. The temporary FileZilla "
        "copies were removed after verification.",
        size=8.0,
        color=MUTED_HEX,
        after=0,
        line_spacing=1.02,
    )

    doc.save(DOCX_PATH)


def write_csv() -> None:
    fields = [
        "run",
        "mode",
        "version",
        "files",
        "folders",
        "bytes",
        "transfer_seconds",
        "manual_retry_seconds",
        "total_seconds",
        "line_ending_changed_files",
        "git_fsck",
        "sha256_identical_common_files",
        "sha256_checked_common_files",
        "new_remote_files",
    ]
    rows = [
        {
            "run": "PowerFTP",
            "mode": "Binary (explicit)",
            "version": "1.32 successful retry",
            "files": 16086,
            "folders": 770,
            "bytes": 1489378045,
            "transfer_seconds": 1279,
            "manual_retry_seconds": 0,
            "total_seconds": 1279,
            "line_ending_changed_files": 0,
            "git_fsck": "pass",
            "sha256_identical_common_files": 16086,
            "sha256_checked_common_files": 16086,
            "new_remote_files": 0,
        },
        {
            "run": "FileZilla Auto",
            "mode": "Auto/ASCII",
            "version": "3.72.1",
            "files": 16088,
            "folders": 771,
            "bytes": 1524557521,
            "transfer_seconds": 1299,
            "manual_retry_seconds": 187,
            "total_seconds": 1486,
            "line_ending_changed_files": 6280,
            "git_fsck": "fail",
            "sha256_identical_common_files": 9806,
            "sha256_checked_common_files": 16086,
            "new_remote_files": 2,
        },
        {
            "run": "FileZilla Binary",
            "mode": "Binary",
            "version": "3.72.1",
            "files": 16088,
            "folders": 771,
            "bytes": 1521575936,
            "transfer_seconds": 1289,
            "manual_retry_seconds": 167,
            "total_seconds": 1456,
            "line_ending_changed_files": 0,
            "git_fsck": "pass",
            "sha256_identical_common_files": 16086,
            "sha256_checked_common_files": 16086,
            "new_remote_files": 2,
        },
    ]
    with CSV_PATH.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields)
        writer.writeheader()
        writer.writerows(rows)


def main() -> None:
    build_chart()
    write_csv()
    build_docx()
    print(f"Chart: {CHART}")
    print(f"CSV:   {CSV_PATH}")
    print(f"DOCX:  {DOCX_PATH}")


if __name__ == "__main__":
    main()
