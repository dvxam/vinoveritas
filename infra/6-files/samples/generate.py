# /// script
# requires-python = ">=3.11"
# dependencies = ["python-docx==1.2.0", "openpyxl==3.1.5", "pyyaml==6.0.3"]
# ///
"""Generate the sample files of FS01 (build/<share>/...) from dataset.yaml and documents/*.md."""

import re
import shutil
from datetime import date, timedelta
from pathlib import Path

import yaml
from docx import Document
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor
from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

HERE = Path(__file__).parent
BUILD = HERE / "build"
DATA = yaml.safe_load((HERE / "dataset.yaml").read_text())
WINES, CLIENTS, SUPPLIERS = DATA["wines"], DATA["clients"], DATA["suppliers"]
ORDERS, STAFF, TODAY = DATA["orders"], DATA["staff"], DATA["today"]
WINE_RED = "7B1E3A"
NOTICE = "Document fictif – TP IRIS, entreprise Vino Veritas"


# --- Formatting --------------------------------------------------------------------

def day(value):
    return value.strftime("%d/%m/%Y") if value else "—"


def number(value, decimals=0):
    return f"{value:,.{decimals}f}".replace(",", "\u202f").replace(".", ",")


def euros(value):
    return number(value, 2) + " €"


# --- Business rules ----------------------------------------------------------------

def unit_price(client, ref):
    return round(WINES[ref]["price"] * (1 - client["discount"] / 100), 2)


def complete(order):
    client = CLIENTS[order["client"]]
    net = round(sum(qty * unit_price(client, ref) for ref, qty in order["lines"].items()), 2)
    cost = sum(qty * WINES[ref]["cost"] for ref, qty in order["lines"].items())
    vat = round(net * client["vat"] / 100, 2)
    delivered, paid = order.get("delivered"), order.get("paid")
    due = delivered + timedelta(days=client["terms"]) if delivered else None
    if paid:
        status = "Payée"
    elif not delivered:
        status = "À livrer"
    else:
        status = "En retard" if due < TODAY else "À échoir"
    return order | {
        "ref": f"CMD-2026-{order['id']}", "invoice": f"F-2026-{order['id']}", "slip": f"BL-2026-{order['id']}",
        "who": client, "net": net, "cost": cost, "vat": vat, "total": round(net + vat, 2),
        "bottles": sum(order["lines"].values()), "due": due, "status": status,
    }


# --- Writers -----------------------------------------------------------------------

def target(path):
    path = BUILD / path
    path.parent.mkdir(parents=True, exist_ok=True)
    return path


def shade(cell, colour):
    fill = OxmlElement("w:shd")
    fill.set(qn("w:val"), "clear")
    fill.set(qn("w:fill"), colour)
    cell._tc.get_or_add_tcPr().append(fill)


class Doc:
    def __init__(self, title, author):
        self.doc = Document()
        section = self.doc.sections[0]
        section.page_width, section.page_height = Cm(21), Cm(29.7)
        section.left_margin = section.right_margin = Cm(2)
        section.top_margin = section.bottom_margin = Cm(2)
        self.doc.styles["Normal"].font.name = "Calibri"
        self.doc.styles["Normal"].font.size = Pt(11)
        for level in range(3):
            style = self.doc.styles["Title" if level == 0 else f"Heading {level}"]
            style.font.name = "Calibri"
            style.font.color.rgb = RGBColor.from_string(WINE_RED)
            fonts = style.element.rPr.rFonts
            for theme in [key for key in fonts.attrib if key.endswith("Theme")]:
                del fonts.attrib[theme]
        self.doc.styles["Title"].font.size = Pt(22)
        footer = section.footer.paragraphs[0]
        footer.alignment = WD_ALIGN_PARAGRAPH.CENTER
        run = footer.add_run(NOTICE)
        run.font.size = Pt(8)
        properties = self.doc.core_properties
        properties.title, properties.author, properties.comments = title, author, NOTICE
        self.doc.add_heading(title, 0)

    def heading(self, text, level=1):
        self.doc.add_heading(text, level)

    def text(self, text, style=None):
        paragraph = self.doc.add_paragraph(style=style)
        for index, part in enumerate(text.split("**")):  # odd parts are between two **
            paragraph.add_run(part).bold = index % 2 == 1

    def table(self, header, rows, widths=None, right=()):
        table = self.doc.add_table(rows=0, cols=len(rows[0]), style="Table Grid")
        table.autofit = False
        widths = widths or [17 / len(rows[0])] * len(rows[0])
        for index, row in enumerate(([header] if header else []) + rows):
            for column, cell in enumerate(table.add_row().cells):
                cell.width = Cm(widths[column])
                cell.paragraphs[0].paragraph_format.space_after = Pt(2)
                text = str(row[column])
                run = cell.paragraphs[0].add_run(text.replace("**", ""))
                run.font.size, run.bold = Pt(10), text.startswith("**")
                if column in right:
                    cell.paragraphs[0].alignment = WD_ALIGN_PARAGRAPH.RIGHT
                if header and index == 0:
                    shade(cell, WINE_RED)
                    run.bold, run.font.color.rgb = True, RGBColor(255, 255, 255)
                elif not header and column == 0:
                    shade(cell, "F3E8EC")
                    run.bold = True
        for column, width in enumerate(widths):
            table.columns[column].width = Cm(width)
        self.doc.add_paragraph()

    def save(self, path):
        self.doc.save(target(path))


def workbook(path, sheets):
    """sheets: {name: (header, rows)}; floats are shown with two decimals, dates as dd/mm/yyyy."""
    book = Workbook()
    book.remove(book.active)
    book.properties.creator, book.properties.description = "Vino Veritas", NOTICE
    for name, (header, rows) in sheets.items():
        sheet = book.create_sheet(name)
        sheet.append(header)
        for row in rows:
            sheet.append(row)
        for cell in sheet[1]:
            cell.font = Font(bold=True, color="FFFFFF")
            cell.fill = PatternFill("solid", fgColor=WINE_RED)
            cell.alignment = Alignment(wrap_text=True, vertical="center")
        for column, cells in enumerate(sheet.columns, 1):
            longest = max(len(str(cell.value if cell.value is not None else "")) for cell in cells)
            sheet.column_dimensions[get_column_letter(column)].width = min(max(longest + 2, 11), 60)
            for cell in cells[1:]:
                if isinstance(cell.value, date):
                    cell.number_format = "dd/mm/yyyy"
                elif isinstance(cell.value, float):
                    cell.number_format = "#,##0.00"
        sheet.freeze_panes = "A2"
        sheet.auto_filter.ref = sheet.dimensions
    book.save(target(path))


# --- Documents written by hand (documents/<share>/...md) ----------------------------

def markdown(source):
    """Small Markdown subset: title, headings, bullets, tables, bold. Numbered items stay as typed."""
    lines = source.read_text().splitlines()
    author = re.fullmatch(r"<!-- author: (.+) -->", lines[0])[1]
    doc = Doc(lines[1].removeprefix("# "), author)
    table = []
    for line in lines[2:] + [""]:
        if line.startswith("|"):
            table.append([cell.strip() for cell in line.strip("|").split("|")])
            continue
        if table:
            doc.table(table[0], table[2:])
            table = []
        if match := re.match(r"(#{2,3}) (.+)", line):
            doc.heading(match[2], len(match[1]) - 1)
        elif line.startswith("- "):
            doc.text(line[2:], "List Bullet")
        elif line:
            doc.text(line)
    doc.save(source.relative_to(HERE / "documents").with_suffix(".docx"))


# --- Commercial -------------------------------------------------------------------

def client_sheet(code, client, orders):
    doc = Doc(f"Fiche client {code} – {client['name']}", client["sales"])
    doc.heading("Identité")
    doc.table(None, [
        ["Code client", code], ["Raison sociale", client["name"]], ["Type", client["type"]],
        ["Adresse", f"{client['address']}, {client['city']}, {client['country']}"],
        ["Client depuis", client["since"]], ["Commercial référent", client["sales"]],
    ], [5, 12])
    doc.heading("Contact principal")
    doc.table(None, [
        ["Nom", client["contact"]], ["Fonction", client["role"]],
        ["Téléphone", client["phone"]], ["Courriel", client["email"]],
    ], [5, 12])
    doc.heading("Conditions commerciales")
    doc.table(None, [
        ["Remise sur tarif", f"{client['discount']} %"], ["Délai de paiement", f"{client['terms']} jours après livraison"],
        ["Encours maximal autorisé", euros(client["credit"])],
        ["TVA", "20 %" if client["vat"] else "Exonérée (livraison hors de France)"],
        ["Chiffre d'affaires HT 2025", euros(client["ca2025"])],
        ["Chiffre d'affaires HT 2026 (à fin novembre)", euros(client["ca2026"])],
    ], [7, 10])
    doc.heading("Préférences et livraison")
    doc.text(f"**Goûts et besoins :** {client['tastes']}")
    doc.text(f"**Contraintes de livraison :** {client['delivery']}")
    doc.heading("Dernières commandes")
    if orders:
        doc.table(["Commande", "Date", "Vins", "Montant HT", "Facture"], [
            [o["ref"], day(o["date"]), ", ".join(f"{qty} × {WINES[ref]['name']}" for ref, qty in o["lines"].items()),
             euros(o["net"]), o["status"]] for o in orders
        ], [3.2, 2.3, 6.5, 2.8, 2.2], right=[3])
    else:
        doc.text("Aucune commande depuis octobre 2026.")
    doc.heading("Notes du commercial")
    doc.text(client["notes"])
    doc.save(f"Commercial/Clients/{code} - {client['name']}.docx")


def commercial(orders):
    for code, client in CLIENTS.items():
        client_sheet(code, client, [o for o in orders if o["client"] == code])
    workbook("Commercial/Tarifs/Tarifs 2026.xlsx", {
        "Tarif général": (
            ["Référence", "Vin", "Appellation", "Couleur", "Prix HT bouteille (€)", "Prix HT carton de 6 (€)", "Accords"],
            [[ref, w["name"], w["appellation"], w["colour"], float(w["price"]), round(w["price"] * 6, 2), w["pairing"]]
             for ref, w in WINES.items()]),
        "Tarifs négociés": (
            ["Code", "Client", "Remise (%)"] + [f"{ref} (€ HT)" for ref in WINES],
            [[code, c["name"], c["discount"]] + [unit_price(c, ref) for ref in WINES] for code, c in CLIENTS.items()]),
    })
    workbook("Commercial/Clients/Liste des clients.xlsx", {"Clients": (
        ["Code", "Client", "Type", "Ville", "Pays", "Contact", "Téléphone", "Courriel", "Commercial",
         "CA HT 2025 (€)", "CA HT 2026 à fin novembre (€)", "Évolution (%)"],
        [[code, c["name"], c["type"], c["city"], c["country"], c["contact"], c["phone"], c["email"], c["sales"],
          c["ca2025"], c["ca2026"], round((c["ca2026"] / c["ca2025"] - 1) * 100, 1)] for code, c in CLIENTS.items()])})


# --- Comptabilité -----------------------------------------------------------------

def invoice(o):
    client = o["who"]
    doc = Doc(f"Facture {o['invoice']}", "Émilie Faure")
    doc.table(None, [
        ["Client", f"{o['client']} – {client['name']}"],
        ["Adresse", f"{client['address']}, {client['city']}, {client['country']}"],
        ["Date de facture", day(o["delivered"])], ["Échéance", day(o["due"])],
        ["Commande / livraison", f"{o['ref']} / {o['slip']}"],
    ], [5, 12])
    doc.table(["Réf.", "Désignation", "Bouteilles", "Prix unitaire HT", "Total HT"], [
        [ref, f"{WINES[ref]['name']} – {WINES[ref]['appellation']}", number(qty),
         euros(unit_price(client, ref)), euros(qty * unit_price(client, ref))] for ref, qty in o["lines"].items()
    ], [1.5, 7.5, 2.2, 2.9, 2.9], right=[2, 3, 4])
    doc.table(None, [["Total HT", euros(o["net"])], [f"TVA {client['vat']} %", euros(o["vat"])],
                     ["Total à payer", euros(o["total"])]], [5, 4], right=[1])
    doc.text(f"Remise de {client['discount']} % déjà déduite des prix unitaires.")
    if not client["vat"]:
        doc.text("Livraison hors de France : facture sans TVA.")
    doc.text(f"Règlement par virement en rappelant la référence {o['invoice']}.")
    doc.save(f"Comptabilite/Factures clients/2026/{o['invoice']} - {client['name']}.docx")


def accounting(orders):
    billed = [o for o in orders if o["due"]]
    for o in billed:
        invoice(o)
    workbook("Comptabilite/Factures clients/Suivi des règlements 2026.xlsx", {"Règlements": (
        ["Facture", "Code", "Client", "Date", "Échéance", "HT (€)", "TVA (€)", "TTC (€)", "Réglée le", "État"],
        [[o["invoice"], o["client"], o["who"]["name"], o["delivered"], o["due"], o["net"], o["vat"], o["total"],
          o.get("paid"), o["status"]] for o in billed])})
    workbook("Comptabilite/Fournisseurs/RIB.xlsx", {"RIB fournisseurs": (
        ["Code", "Fournisseur", "Ville", "Contact", "Téléphone de contre-appel", "IBAN", "BIC",
         "Délai de paiement (jours)", "RIB vérifié le", "Vérifié par"],
        [[code, s["name"], s["city"], s["contact"], s["phone"], s["iban"], s["bic"], s["terms"], s["verified"], s["by"]]
         for code, s in SUPPLIERS.items()])})
    gross = {}
    for person in STAFF:
        gross[person["service"]] = gross.get(person["service"], 0) + person["gross"]
    workbook("Comptabilite/Paie/Masse salariale novembre 2026.xlsx", {"Par service": (
        ["Service", "Brut mensuel (€)"], [*([s, float(g)] for s, g in gross.items()), ["Total", float(sum(gross.values()))]])})


# --- Other services ---------------------------------------------------------------

def management(orders):
    def margins(groups):
        rows = [[*label, net, round(cost, 2), round(net - cost, 2), round((1 - cost / net) * 100, 1)]
                for label, (net, cost) in groups.items()]
        return sorted(rows, key=lambda row: -row[-2])

    by_wine, by_client = {}, {}
    for o in orders:
        key = (o["client"], o["who"]["name"])
        net, cost = by_client.get(key, (0, 0))
        by_client[key] = (round(net + o["net"], 2), cost + o["cost"])
        for ref, qty in o["lines"].items():
            net, cost = by_wine.get((ref, WINES[ref]["name"]), (0, 0))
            by_wine[(ref, WINES[ref]["name"])] = (
                round(net + qty * unit_price(o["who"], ref), 2), cost + qty * WINES[ref]["cost"])
    columns = ["Ventes HT (€)", "Coût d'achat (€)", "Marge brute (€)", "Taux de marge (%)"]
    workbook("Direction/Marges/Marges T4 2026.xlsx", {
        "Par client": (["Code", "Client", *columns], margins(by_client)),
        "Par vin": (["Référence", "Vin", *columns], margins(by_wine)),
    })


def human_resources():
    workbook("RH/Salaires/Salaires 2026.xlsx", {"Salaires": (
        ["Nom", "Prénom", "Service", "Fonction", "Statut", "Entrée", "Brut mensuel (€)", "Brut annuel, 13 mois (€)"],
        [[p["last"], p["first"], p["service"], p["title"], p["status"], p["hired"], float(p["gross"]), float(p["gross"] * 13)]
         for p in STAFF])})
    workbook("RH/Congés/Soldes de congés décembre 2026.xlsx", {"Soldes": (
        ["Nom", "Prénom", "Service", "Jours restants"], [[p["last"], p["first"], p["service"], p["leave"]] for p in STAFF])})
    for p in STAFF:
        doc = Doc(f"Fiche salarié – {p['first']} {p['last']}", "Sophie Morel")
        doc.table(None, [
            ["Service", p["service"]], ["Fonction", p["title"]], ["Statut", p["status"]], ["Contrat", "CDI, temps plein"],
            ["Date d'entrée", day(p["hired"])], ["Salaire brut mensuel", f"{euros(p['gross'])} sur 13 mois"],
            ["Congés restants au 21/12/2026", f"{str(p['leave']).replace('.', ',')} jours"], ["Poste téléphonique", p["ext"]],
        ], [6, 11])
        doc.save(f"RH/Dossiers du personnel/{p['last']} {p['first']}.docx")


def logistics(orders):
    for o in (o for o in orders if o["due"]):
        client = o["who"]
        doc = Doc(f"Bon de livraison {o['slip']}", "Marc Blanc")
        doc.table(None, [
            ["Client", f"{o['client']} – {client['name']}"],
            ["Livraison", f"{client['address']}, {client['city']}, {client['country']}"],
            ["Commande", f"{o['ref']} du {day(o['date'])}"], ["Livré le", day(o["delivered"])],
            ["Transporteur", o["carrier"]], ["Consignes", client["delivery"]],
        ], [4, 13])
        doc.table(["Réf.", "Vin", "Emplacement", "Cartons de 6", "Bouteilles"], [
            [ref, WINES[ref]["name"], WINES[ref]["place"], number(qty // 6), number(qty)] for ref, qty in o["lines"].items()
        ], [1.5, 7.5, 3, 2.6, 2.4], right=[3, 4])
        if o["id"] == 1049:
            doc.text("**Réserve à la livraison :** un carton de 6 bouteilles V05 cassé (voir la fiche incident du 03/12/2026).")
        else:
            doc.text("Livraison acceptée sans réserve.")
        doc.save(f"Logistique/Bons de livraison/2026/{o['slip']} - {client['name']}.docx")
    booked = {}
    for o in orders:
        if not o["due"]:
            for ref, qty in o["lines"].items():
                booked[ref] = booked.get(ref, 0) + qty
    stock = []
    for ref, w in WINES.items():
        left = w["stock"] - booked.get(ref, 0)
        stock.append([ref, w["name"], w["place"], w["stock"], booked.get(ref, 0), left, w["threshold"],
                      "Rupture à prévoir" if left < 0 else "À réapprovisionner" if left < w["threshold"] else "OK",
                      SUPPLIERS[w["supplier"]]["name"]])
    workbook("Logistique/Stocks/Stock au 21-12-2026.xlsx", {"Stock": (
        ["Référence", "Vin", "Emplacement", "Stock physique (bouteilles)", "Réservé", "Disponible", "Seuil d'alerte", "État",
         "Fournisseur"], stock)})
    workbook("Logistique/Commandes/Suivi des commandes T4 2026.xlsx", {"Commandes": (
        ["Commande", "Code", "Client", "Date", "Bouteilles", "Transporteur", "Livraison prévue", "Livrée le", "État"],
        [[o["ref"], o["client"], o["who"]["name"], o["date"], o["bottles"], o["carrier"], o.get("planned"), o.get("delivered"),
          "Livrée" if o["due"] else "À livrer"] for o in orders])})


def common():
    workbook("Commun/Annuaire interne.xlsx", {"Annuaire": (
        ["Nom", "Prénom", "Service", "Fonction", "Poste"],
        [[p["last"], p["first"], p["service"], p["title"], p["ext"]] for p in STAFF])})


def main():
    shutil.rmtree(BUILD, ignore_errors=True)
    orders = [complete(order) for order in ORDERS]
    commercial(orders)
    accounting(orders)
    management(orders)
    human_resources()
    logistics(orders)
    common()
    for source in sorted((HERE / "documents").rglob("*.md")):
        markdown(source)
    for share in sorted(BUILD.iterdir()):
        print(f"{share.name:<14}{sum(path.is_file() for path in share.rglob('*')):>3} files")


if __name__ == "__main__":
    main()
