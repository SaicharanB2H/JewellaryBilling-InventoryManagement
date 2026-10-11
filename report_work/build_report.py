from pathlib import Path
from copy import deepcopy
from zipfile import ZipFile, ZIP_DEFLATED
from io import BytesIO
from hashlib import sha256
import json
from docx import Document
from docx.shared import Inches, Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT, WD_CELL_VERTICAL_ALIGNMENT
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from PIL import Image, ImageDraw, ImageFont
from lxml import etree

ROOT = Path(__file__).parent
REF = Path(r'C:\Users\saich\Downloads\Summer Internship Report Template (3).docx')
OUT = ROOT.parent / 'Industry Internship Report Sai Charan Chary.docx'
EXPECTED = 'c69ad14f611dda65ae0e4333c5eb26cffdce971c23be2f4a13bf256150a0b7e2'
assert sha256(REF.read_bytes()).hexdigest() == EXPECTED
D = Document(REF)
P = list(D.paragraphs)
TABLES = list(D.tables)
BODY = D._element.body
BODY_TEMPLATE = deepcopy(P[30]._p)
HEADING_TEMPLATE = deepcopy(P[117]._p)
CAPTION_TEMPLATE = deepcopy(P[127]._p)
COUNTER = 100

def format_run(r, size=12, bold=False, italic=False, font='Times New Roman'):
    r.font.name = font
    r.font.size = Pt(size)
    r.font.color.rgb = RGBColor(0,0,0)
    r.bold = bold
    r.italic = italic

def fill(p, text, size=12, bold=False, align=WD_ALIGN_PARAGRAPH.JUSTIFY, line=1.5, preserve_break=False):
    breaks = deepcopy(p._p.xpath('./w:r/w:br[@w:type="page"]')[0]) if preserve_break and p._p.xpath('./w:r/w:br[@w:type="page"]') else None
    for child in list(p._p):
        if child.tag != qn('w:pPr'): p._p.remove(child)
    p.paragraph_format.alignment = align
    p.paragraph_format.line_spacing = line
    p.paragraph_format.first_line_indent = Pt(0)
    p.paragraph_format.left_indent = Pt(0)
    p.paragraph_format.right_indent = Pt(0)
    p.paragraph_format.widow_control = True
    r = p.add_run(text)
    format_run(r,size,bold)
    if breaks is not None: p.add_run()._r.append(breaks)
    return p

def remove(p):
    p._p.getparent().remove(p._p)

def bookmark(p, name):
    global COUNTER
    COUNTER += 1
    start=OxmlElement('w:bookmarkStart'); start.set(qn('w:id'),str(COUNTER)); start.set(qn('w:name'),name)
    end=OxmlElement('w:bookmarkEnd'); end.set(qn('w:id'),str(COUNTER))
    p._p.insert(1 if p._p.find(qn('w:pPr')) is not None else 0,start); p._p.append(end)

def page_ref(p, name):
    for child in list(p._p):
        if child.tag != qn('w:pPr'): p._p.remove(child)
    r=p.add_run(); format_run(r,11)
    begin=OxmlElement('w:fldChar'); begin.set(qn('w:fldCharType'),'begin'); r._r.append(begin)
    r=p.add_run(); format_run(r,11)
    instr=OxmlElement('w:instrText'); instr.set(qn('xml:space'),'preserve'); instr.text=f' PAGEREF {name} \\h '; r._r.append(instr)
    r=p.add_run(); sep=OxmlElement('w:fldChar'); sep.set(qn('w:fldCharType'),'separate'); r._r.append(sep)
    format_run(p.add_run('1'),11)
    r=p.add_run(); end=OxmlElement('w:fldChar'); end.set(qn('w:fldCharType'),'end'); r._r.append(end)
    p.alignment=WD_ALIGN_PARAGRAPH.CENTER

def newp(text='', role='body', mark=None, page=False):
    from docx.text.paragraph import Paragraph
    template=HEADING_TEMPLATE if role=='chapter' else CAPTION_TEMPLATE if role=='caption' else BODY_TEMPLATE
    elem=deepcopy(template)
    for child in list(elem):
        if child.tag != qn('w:pPr'): elem.remove(child)
    for e in elem.xpath('./w:pPr/w:sectPr | ./w:pPr/w:numPr | ./w:pPr/w:pBdr | ./w:pPr/w:tabs'):
        e.getparent().remove(e)
    BODY.insert(len(BODY)-1, elem)
    p=Paragraph(elem,D)
    fill(p,text,16 if role=='chapter' else 12,role in ('chapter','sub'),WD_ALIGN_PARAGRAPH.CENTER if role in ('chapter','caption') else WD_ALIGN_PARAGRAPH.LEFT if role in ('sub','code') else WD_ALIGN_PARAGRAPH.JUSTIFY,1.0 if role in ('chapter','caption','code') else 1.5)
    p.paragraph_format.space_before=Pt(12 if role=='sub' else 0)
    p.paragraph_format.space_after=Pt(12 if role=='chapter' else 6)
    p.paragraph_format.keep_with_next=role in ('chapter','sub','caption')
    p.paragraph_format.page_break_before=page
    if role=='caption':
        for r in p.runs: r.italic=True
    if role=='code':
        for r in p.runs: format_run(r,9.5,font='Consolas')
        p.paragraph_format.space_after=Pt(2)
    if mark: bookmark(p,mark)
    return p

def table(data, widths, caption, mark):
    newp(caption,'caption',mark)
    t=D.add_table(rows=1,cols=len(widths))
    # Insert before final section properties; python-docx already places it there.
    t.alignment=WD_TABLE_ALIGNMENT.CENTER; t.autofit=False
    tPr=t._tbl.tblPr
    borders=OxmlElement('w:tblBorders')
    for edge in ['top','left','bottom','right','insideH','insideV']:
        e=OxmlElement('w:'+edge); e.set(qn('w:val'),'single'); e.set(qn('w:sz'),'4'); e.set(qn('w:color'),'D9D9D9'); borders.append(e)
    tPr.append(borders)
    margins=OxmlElement('w:tblCellMar')
    for edge in ['top','bottom','left','right']:
        e=OxmlElement('w:'+edge); e.set(qn('w:w'),'90' if edge in ['top','bottom'] else '100'); e.set(qn('w:type'),'dxa'); margins.append(e)
    tPr.append(margins)
    for i,w in enumerate(widths): t.columns[i].width=Inches(w)
    for row_idx,row_data in enumerate(data):
        row=t.rows[0] if row_idx==0 else t.add_row()
        pr=row._tr.get_or_add_trPr(); no_split=OxmlElement('w:cantSplit'); pr.append(no_split)
        if row_idx==0: pr.append(OxmlElement('w:tblHeader'))
        for j,value in enumerate(row_data):
            cell=row.cells[j]; cell.width=Inches(widths[j]); cell.vertical_alignment=WD_CELL_VERTICAL_ALIGNMENT.CENTER
            p=fill(cell.paragraphs[0],value,10.5,row_idx==0,WD_ALIGN_PARAGRAPH.LEFT,1.08)
            p.paragraph_format.space_after=Pt(1); p.paragraph_format.space_before=Pt(1)
            if row_idx==0:
                shade=OxmlElement('w:shd'); shade.set(qn('w:fill'),'E7E6E6'); cell._tc.get_or_add_tcPr().append(shade)
    newp('')
    return t

def diagram(path, boxes, arrows, size=(1500,690)):
    im=Image.new('RGB',size,'white'); draw=ImageDraw.Draw(im)
    font=ImageFont.truetype(r'C:\Windows\Fonts\times.ttf',34)
    for x,y,w,h,lines in boxes:
        draw.rounded_rectangle((x,y,x+w,y+h),radius=8,outline='black',width=3)
        draw.multiline_text((x+w/2,y+h/2),lines,font=font,fill='black',anchor='mm',align='center',spacing=8)
    for x1,y1,x2,y2 in arrows:
        draw.line((x1,y1,x2,y2),fill='black',width=4)
        import math
        a=math.atan2(y2-y1,x2-x1); l=19
        draw.polygon([(x2,y2),(x2-l*math.cos(a-0.5),y2-l*math.sin(a-0.5)),(x2-l*math.cos(a+0.5),y2-l*math.sin(a+0.5))],fill='black')
    im.save(path)

def picture(path, caption, mark):
    p=newp(''); p.alignment=WD_ALIGN_PARAGRAPH.CENTER; p.paragraph_format.keep_with_next=True
    p.add_run().add_picture(str(path),width=Inches(6.1))
    newp(caption,'caption',mark)

# Cover title text boxes, including the legacy fallback representation.
for box in P[0]._p.xpath('.//w:txbxContent'):
    ps=box.findall(qn('w:p'))
    from docx.text.paragraph import Paragraph
    fill(Paragraph(ps[1],D),'Jewelry Billing Inventory and\nPawn Management System',18,True,WD_ALIGN_PARAGRAPH.CENTER,1.0)
    fill(Paragraph(ps[2],D),'',18,True,WD_ALIGN_PARAGRAPH.CENTER,1.0)
    st=OxmlElement('w:pStyle'); st.set(qn('w:val'),'Title'); ps[1].get_or_add_pPr().insert(0,st)
    for item in ps:
        tp=Paragraph(item,D)
        tp.paragraph_format.space_before=Pt(0)
        tp.paragraph_format.space_after=Pt(0)
fill(P[7],'Gudikandula Sai Charan Chary\n23BAI1536',14,True,WD_ALIGN_PARAGRAPH.CENTER)
fill(P[9],'Kamakshi GoldSmith Works Pvt Ltd',12,False,WD_ALIGN_PARAGRAPH.CENTER,1.0)
fill(P[10],'Hyderabad',12,False,WD_ALIGN_PARAGRAPH.CENTER,1.0)
fill(P[23],'October 2026',16,True,WD_ALIGN_PARAGRAPH.CENTER,1.0,True)
title='Jewelry Billing Inventory and Pawn Management System'
fill(P[30],f'I hereby declare that the project entitled "{title}" submitted by me to the School of Computer Science and Engineering, Vellore Institute of Technology, Chennai Campus, Chennai 600127 in partial fulfilment of the requirements for the award of the degree of Bachelor of Technology in Computer Science and Engineering is a record of bonafide work carried out by me. I further declare that the work reported in this report has not been submitted and will not be submitted, either in part or in full, for the award of any other degree or diploma of this institute or of any other institute or university.')
fill(P[37],'Gudikandula Sai Charan Chary (23BAI1536)',12,True,WD_ALIGN_PARAGRAPH.LEFT)
fill(P[50],f'The project report entitled "{title}" is prepared and submitted by Gudikandula Sai Charan Chary (Register No: 23BAI1536). It has been found satisfactory in terms of scope, quality and presentation as partial fulfilment of the requirements for the award of the degree of Bachelor of Technology in Computer Science and Engineering in Vellore Institute of Technology, Chennai, India.')
fill(P[66],'INDUSTRY CERTIFICATE',16,True,WD_ALIGN_PARAGRAPH.CENTER,1.0)
from docx.text.paragraph import Paragraph
e=deepcopy(BODY_TEMPLATE); P[66]._p.addnext(e)
fill(Paragraph(e,D),'Kamakshi GoldSmith Works Pvt Ltd\nHyderabad\n\nGudikandula Sai Charan Chary\n23BAI1536',12,False,WD_ALIGN_PARAGRAPH.CENTER)
for i in range(70,83):
    if i not in [70,72,74,76]: remove(P[i])
fill(P[70],'I express my gratitude to the Head of the Department of Computer Science and Engineering, Vellore Institute of Technology, Chennai, for the academic framework supporting the industry internship project.')
fill(P[72],'I thank the Dean and Associate Deans of the School of Computer Science and Engineering, Vellore Institute of Technology, Chennai, and the faculty members for the opportunity to connect classroom learning with practical software development.')
fill(P[74],'I thank the management and staff of Kamakshi GoldSmith Works Pvt Ltd, Hyderabad, for the industry internship opportunity. The jewelry and goldsmith business context helped me understand the importance of clear billing calculations, accurate stock records, customer information and accessible transaction reports.')
fill(P[76],'I also acknowledge the Flutter and Dart teams and the open source package contributors whose tools support the application. I am grateful to my family and friends for their encouragement throughout the project.')
for i in [70,72,74,76]:
    for prop in P[i]._p.xpath('./w:pPr/w:numPr'):
        prop.getparent().remove(prop)
for idx,name in [(28,'Declaration'),(45,'Certificate'),(66,'IndustryCertificate'),(68,'Acknowledgement'),(84,'Contents'),(88,'ListTables'),(95,'ListFigures'),(102,'Abbreviations'),(108,'Abstract')]: bookmark(P[idx],name)
bookmark(P[3],'TitlePage')

abstract=[
'Jewelry prices depend on metal weight, purity, current rates, wastage, making charges and stone charges. Customer details, invoices and stock records must remain consistent with these calculations. When these activities are maintained in separate registers or spreadsheets, repeated data entry makes reconciliation difficult and can introduce inconsistencies between billing and inventory. An application that combines these functions can provide a more structured workflow for everyday shop operations.',
'This industry internship project, associated with Kamakshi GoldSmith Works Pvt Ltd, Hyderabad, presents a Flutter application for jewelry billing, inventory and pawn management. The application uses Dart for its models and calculation logic, Provider with ChangeNotifier for shared application state, and SQLite through sqflite for local persistence. Its structure separates screens, providers, services and database operations. The billing workflow supports gold and silver items, purity adjustment, wastage, making charges, stone valuation and configurable CGST and SGST values. Invoice records are saved locally and can be presented as PDF documents.',
'The inventory module identifies items using unique identifiers and stock keeping units, records material and weight details, and supports label generation and scanning. Scanned items can populate the bill and are marked as sold after invoice creation. Customer management and searchable bill history make earlier records accessible. Dashboard queries summarize sales and pending invoices, while CSV, Excel and JSON exports support further reporting. A complementary pawn module models customers, loan tickets, repayments, renewals and closure records, with daily, monthly and flat interest calculations.',
'The project demonstrates how a single mobile application can organize several related jewelry business workflows around a local database. Analysis of the implementation also identifies areas requiring further engineering: consistent authentication, complete database creation for new installations, reliable enum serialization, atomic invoice and stock updates, and broader automated verification. The resulting system provides a practical foundation for digitizing shop records and supports further development toward a validated, secure and maintainable business application.'
]
fill(P[110],abstract[0])
P[110].paragraph_format.space_after=Pt(6)
previous=P[110]._p
for text in abstract[1:]:
    elem=deepcopy(BODY_TEMPLATE)
    previous.addnext(elem)
    pp=fill(Paragraph(elem,D),text)
    pp.paragraph_format.space_after=Pt(6)
    previous=elem
for i in range(111,117):
    if i==116:
        fill(P[i],'',size=1); P[i].paragraph_format.space_after=Pt(0); P[i].paragraph_format.line_spacing=1.0
    else: remove(P[i])

# Clear only editable main report slots, retaining final section properties.
start=BODY.index(P[117]._p)
for elem in list(BODY)[start:-1]: BODY.remove(elem)
front_sect=D.sections[0]._sectPr
front_sect.find(qn('w:pgNumType')).set(qn('w:fmt'),'lowerRoman')

newp('1 INTRODUCTION','chapter','Chapter1')
newp('1.1 Industry context','sub')
newp('The internship organization is Kamakshi GoldSmith Works Pvt Ltd, Hyderabad. The project focuses on software support for jewelry and goldsmith shop operations, particularly the relationship between item valuation, customer billing and stock records. The application contains a further pawn management module for recording pledged articles and associated loan activity. These functions form the technical scope of this report.')
newp('A jewelry bill requires a clear explanation of how an amount was calculated. The value of gold or silver depends on weight, purity and the rate used for that transaction. Making charges, wastage and stone charges add further components. Shop staff also need to locate an item, identify the customer, record payment status and retrieve an earlier invoice. These requirements make jewelry billing a useful application of data modeling, numerical computation and interface design.')
newp('The project repository contains a Flutter application called Jewelry Shop Billing. Its source code organizes customer, product, invoice, inventory and pawn records into separate models and modules. This structure allows a report to examine both individual features and the way data moves through the complete application [3].')
newp('1.2 Problem statement and objectives','sub')
newp('The problem addressed is the need for a unified local application that can calculate jewelry prices, preserve transaction details and make related stock and customer information accessible. A fragmented workflow can require staff to copy the same item details into several records. The proposed system reduces this repetition by allowing inventory data to be brought into a bill through scanning and by storing the resulting invoice in a searchable database.')
newp('The main objectives are to calculate item values consistently; maintain customer and invoice records; connect billing with item availability; generate readable PDF invoices; summarize operational data; and export records for further analysis. The pawn extension adds ticket, repayment, renewal and closure records. The engineering objective is to keep these functions understandable through separate presentation, state, service and persistence layers.')

newp('1.3 Project scope','sub',page=True)
newp('The billing scope includes gold and silver items, item weight and purity, configurable metal rates, wastage percentages, making charges and stone charges. Customer details are associated with an invoice, and bill history supports retrieval and payment status updates. The application produces invoice PDFs and exports selected data in CSV, Excel and JSON formats. The source includes separate inventory screens for item entry, labels, scanning, item details and reports [3].')
newp('The inventory scope includes unique item identifiers, stock keeping units, category, material, purity, gross and net weights, stone weight, quantity, location and status. Inventory activity is recorded as transactions. The pawn scope includes customer identity records, pledged item details, loan amounts, due dates, interest configurations and loan lifecycle records. These are implemented as additional modules within the same application.')
newp('The core design uses local SQLite persistence. Firebase packages are present in the dependency manifest, but the reviewed entry point does not initialize a Firebase application or a cloud synchronization workflow. The existence of Android, iOS, web and desktop project folders represents Flutter platform scaffolding; it does not establish that all database and device features work on every platform.')
newp('1.4 Development approach','sub')
newp('The application follows a modular approach. Models define the stored data, providers maintain shared state, services perform operations such as invoice construction and document export, and screens present forms and results. The dependency manifest specifies Dart SDK compatibility beginning at version 3.9.0 and application version 1.0.0+2. Dart supports the typed classes and asynchronous operations used throughout the implementation [1, 3].')
newp('The report examines the current source files, the database creation and upgrade logic, and the available project documentation. It explains implemented behavior separately from proposed improvements. The historical build log records an Android deployment for an earlier database version in October 2025; that record describes an earlier build and does not establish the readiness of the present pawn and inventory extensions [3].')

newp('2 SYSTEM ANALYSIS AND DESIGN','chapter','Chapter2',True)
newp('2.1 Application architecture','sub')
newp('The application uses a layered structure. Flutter screens display data and collect input. Providers expose model lists, loading flags and errors, and notify listening widgets when state changes. Services handle work such as invoice calculation, PDF creation and export. DatabaseHelper opens the local database and performs queries. Some providers call DatabaseHelper directly, so the separation is pragmatic rather than a strict repository abstraction [3].')
diagram(ROOT/'architecture.png',[(40,30,1420,105,'Flutter screens and navigation'),(40,180,1420,105,'Provider and ChangeNotifier application state'),(40,330,1420,105,'Invoice PDF export and pawn services'),(40,480,1420,105,'DatabaseHelper and local SQLite storage')],[(750,135,750,180),(750,285,750,330),(750,435,750,480)],(1500,630))
picture(ROOT/'architecture.png','Figure 1 Application architecture','Figure1')
newp('MultiProvider registers customer, product, invoice, rate, dashboard, inventory and pawn providers at the application root. ChangeNotifier lets a provider announce a state change to dependent widgets, while ChangeNotifierProvider makes that state available in the widget tree [2]. This is the actual state management approach used in the source.')
newp('A local storage design supports access to existing business records without a remote database connection. Device integrations such as scanning, printing and file sharing still depend on platform support and permissions. Cached resources or bundled fonts are also relevant when evaluating complete offline behavior.')

newp('2.2 Functional requirements and technology choices','sub',page=True)
newp('The user should be able to add or locate a customer, enter jewelry details, review the calculated bill, save the invoice and share its PDF. Inventory records should support item identification, availability checks and a history of changes. Reporting should summarize saved records rather than use fixed demonstration values. Pawn functions require linked customer, ticket and payment records [3].')
table([
['Component','Technology or module','Purpose'],
['Interface','Flutter and Material widgets','Forms, navigation and dashboards'],
['Language','Dart','Typed models and asynchronous operations'],
['State','Provider and ChangeNotifier','Shared data, loading and error state'],
['Storage','SQLite with sqflite','Local relational records and migrations'],
['Documents','pdf and printing','Invoice and pawn document output'],
['Exports','excel and JSON / CSV logic','Portable transaction reports'],
['Inventory','uuid, mobile_scanner, barcode_widget','Item identifiers, scanning and labels'],
], [1.1,2.25,3.15],'Table 1 Technology stack and responsibilities','Table1')
newp('The sqflite package provides SQLite access, database version handling and transaction support for its supported platforms [4]. The implementation centralizes the database file in DatabaseHelper and uses version 6 for the current schema. Indexes are defined for frequently searched customer, invoice, inventory and pawn fields [3].')
newp('The main nonfunctional requirements are calculation accuracy, persistent records, clear user feedback, maintainable modules and safe handling of customer data. Platform folders and declared dependencies require integration checks before they can be treated as supported deployment targets. Security and backup behavior require explicit design because local storage alone does not provide authentication or recovery.')

newp('2.3 Database design','sub',page=True)
newp('The relational design separates invoice headers from their items and distinguishes the product catalog from individual inventory records. Customer identifiers link invoices to customers. Inventory transactions refer to inventory item identifiers. The pawn extension uses its own customer and ticket tables, with related repayment, renewal and closure tables [3].')
table([
['Table or group','Identifier and relationships','Stored information'],
['customers','id','Name, phone, contact details and dates'],
['products','id','Catalog item type, weight and charges'],
['invoices','id; customer_id; user_id','Number, date, amounts and payment status'],
['invoice_items','id; invoice_id; product_id','Weight, purity, rate and item amount'],
['shop_settings','id','Shop details, rates and tax settings'],
['users','id; unique username','Account details, role and active flag'],
['inventory_items','uid; unique sku','Material, weights, quantity and status'],
['inventory_transactions','id; item_uid','Action, user, timestamp and notes'],
['pawn_customers','id','Identity, contact and photo details'],
['pawn_tickets','id; customerId','Pledged item, loan, interest and due date'],
['pawn lifecycle tables','id; pawnTicketId','Repayments, renewals and closures'],
], [1.65,1.9,2.95],'Table 2 Database entities and relationships','Table2')
newp('Foreign key clauses express the intended relationships, but SQLite requires foreign key enforcement to be enabled for each database connection [5]. The reviewed openDatabase configuration does not explicitly enable it. Invoice and stock changes also need a shared transaction to prevent partially saved sales. These integrity concerns are discussed in Chapter 3.')

newp('3 IMPLEMENTATION AND EVALUATION','chapter','Chapter3',True)
newp('3.1 Jewelry valuation and bill calculation','sub')
newp('InvoiceService converts bill input into invoice items. For gold, the purity factor is the entered karat value divided by 24; for silver, it is the entered percentage divided by 100. Metal value equals weight multiplied by rate and purity factor. Wastage is a percentage of metal value. Stone weight in grams is multiplied by five to obtain carats, then multiplied by the configured price per carat [3].')
newp('The item amount is metal value plus wastage, making charges and stone charges. The invoice subtotal is the sum of its item amounts. The application applies configurable CGST and SGST percentages to that subtotal and adds both amounts to obtain the total. These are implementation formulas and settings; the example below is a worked illustration, rather than a customer transaction or a statement of statutory tax treatment.')
table([
['Component','Illustrative input or calculation','Amount in INR'],
['Metal','10 g x 6,000 x (22 / 24)','55,000.00'],
['Wastage','8% of 55,000','4,400.00'],
['Making charge','Fixed input','500.00'],
['Stone charge','0.2 g x 5 x 5,000','5,000.00'],
['Subtotal','55,000 + 4,400 + 500 + 5,000','64,900.00'],
['CGST','Illustrative setting of 1.5%','973.50'],
['SGST','Illustrative setting of 1.5%','973.50'],
['Invoice total','64,900 + 973.50 + 973.50','66,847.00'],
], [1.25,3.85,1.4],'Table 3 Worked example of jewelry bill calculation','Table3')

newp('3.2 Billing and inventory integration','sub',page=True)
newp('The New Bill screen supports manual item entry and scanned inventory items. A scan returns an item that is checked for availability and duplicate inclusion in the current bill. The screen extracts purity, brings item details into the bill and keeps the inventory item in stock while the bill is being prepared. Removing an item also removes its identifier from the scanned item list [3].')
diagram(ROOT/'workflow.png',[(20,30,460,120,'Select customer\nand rates'),(520,30,460,120,'Enter or scan\njewelry items'),(1020,30,460,120,'Review values\nand bill total'),(1020,320,460,120,'Save invoice\nand line items'),(520,320,460,120,'Mark scanned\nitems as sold'),(20,320,460,120,'Generate PDF\nand refresh data')],[(480,90,520,90),(980,90,1020,90),(1250,150,1250,320),(1020,380,980,380),(520,380,480,380)],(1500,490))
picture(ROOT/'workflow.png','Figure 2 Billing and scanned inventory workflow','Figure2')
newp('After successful invoice creation, the screen calls markItemAsSold for linked inventory items. InventoryProvider updates the item status and records an inventory transaction with an invoice reference in its notes. The application then generates a PDF through InvoiceProvider and PdfService. The PDF contains shop details, invoice and customer information, item values, tax amounts and the final total [3].')
newp('The ordering gives staff a useful distinction between preparing a bill and completing a sale. However, invoice storage and inventory updates occur in separate operations, and the screen does not use each stock update result to control the complete sale. A shared database transaction and explicit failure handling would make this workflow more reliable.')

newp('3.3 Customer records reporting and exports','sub',page=True)
newp('Customer records store the name, phone number and optional email, address and GST identification details. Customer screens provide entry, editing, search and a detail view. InvoiceService attempts to find an existing customer by phone before creating one for a new bill. Because this uses the search method and selects the first result, exact matching and a defined duplicate policy would improve confidence that invoices are attached to the intended customer [3].')
newp('InvoiceProvider loads saved invoices, creates new invoices and updates payment status. The history screen presents earlier bills and supports search and filtering. Retaining the metal rate and calculated values in each invoice item preserves important transaction context even when the shop later changes its current rates. This is preferable to recomputing an old bill solely from the latest rate.')
newp('DashboardProvider obtains today and month sales, invoice counts, customer and product counts, and pending invoice totals from DatabaseHelper. It exposes loading and error state alongside these values. The separation allows the dashboard to rebuild after data has been refreshed. The reported totals are operational summaries of the locally saved records; their accuracy depends on correct invoice dates, payment statuses and persistence.')
newp('DataExportService generates invoice summaries and detailed item reports in CSV, Excel and JSON. Filter inputs include date range and customer identifier. Files are written into the application documents directory, and the printing integration supports sharing. These exports make locally stored records usable for spreadsheet analysis and reporting outside the application [3].')
newp('Export functionality requires careful handling of text and personal information. The current CSV implementation manually encloses fields in quotation marks; embedded quotation marks and line breaks require consistent escaping. Spreadsheet fields also need protection against accidental formula interpretation. Exported customer contact details should be shared only through an appropriate business workflow.')
newp('Shop settings and RateProvider hold configurable rates, wastage and tax values. A source comment notes that stone price per carat is not yet stored in shop settings. Persisting that setting and defining a consistent method for preserving historical tax components would improve reproducibility when an older PDF is regenerated.')

newp('3.4 Pawn management extension','sub',page=True)
newp('The pawn module extends the project beyond sales. Pawn customers have contact and identity fields and optional photographs. A pawn ticket records the pledged article, material, gross and stone weights, net weight, purity, quantity, valuation rate, loan amount, interest type, interest percentage, duration and due date. It also includes status, outstanding balances and paths to item photographs or customer signatures [3].')
newp('Repayment records distinguish principal from interest and record payment mode and receipt information. Renewal records store interest paid, revised duration, due date and rate. Closure records hold final principal, final interest and the total amount paid. These tables model the different events in a loan lifecycle rather than repeatedly overwriting a single ticket record.')
newp('PawnService implements three interest methods. The daily method interprets the percentage as an annual rate and divides it by 365 before multiplying by days. The monthly method multiplies principal by the monthly percentage and a month count. The flat method applies the percentage once. The service also calculates a penalty after the due date using 1.5 times the configured rate. These are coded rules that need confirmation against the intended business policy before operational use.')
newp('A numerical illustration of the simple interest function is principal INR 10,000, annual rate 12% and duration 30 days. The coded formula gives 10,000 x (12 / 365) x 30 / 100, or approximately INR 98.63 before rounding. The value illustrates the function only and is not a recorded loan or an approved interest schedule.')
newp('Pawn dashboard calculations derive active and overdue counts, upcoming due tickets and outstanding totals. Review reveals that monthly interest in the service truncates the days divided by 30 to an integer, while the database dashboard uses a fractional month. A common calculation function and agreed day count policy are needed so the ticket, dashboard and closure views present the same result.')
newp('The model serialization also needs attention. PawnTicket.toMap writes enum values using toString, producing values such as InterestType.monthly, while its parsing helpers expect unqualified strings such as monthly. A stored ticket can therefore reload with an unintended default. Stable enum names and round trip verification would address this risk.')

newp('3.5 Verification approach','sub',page=True)
newp('The repository contains three widget tests in test/app_test.dart. They check that the dashboard launches, that quick actions are displayed and that the navigation drawer is accessible. These tests document an initial interface verification scope; they do not establish correctness of invoice arithmetic, persistence, migration, scanning or pawn calculations [3].')
newp('The following cases define meaningful acceptance checks for the current implementation. Their expected results are proposed verification criteria, rather than reported execution results. Device tests should use disposable business data and exercise both a new database and an upgrade from an earlier schema.')
table([
['Case','Input or action','Expected result'],
['Calculation','Use Table 3 inputs','Subtotal 64,900; total 66,847'],
['Persistence','Save bill and restart application','Header and all items reload together'],
['Inventory scan','Scan same UID twice','Second inclusion is rejected'],
['Stock status','Complete scanned item sale','Item and audit log reflect the sale'],
['Fresh installation','Create schema at version 6','Billing and all pawn tables exist'],
['Serialization','Save and reload each pawn enum','Material, interest and status retained'],
['Interest consistency','Same ticket and date in all views','Dashboard and ticket amounts agree'],
['Export and PDF','Names with quotes and long fields','Valid files with complete readable data'],
], [1.35,2.35,2.8],'Table 4 Proposed functional verification cases','Table4')
newp('The historical build log describes an earlier Android release and a manual checklist. Later source changes add inventory and pawn functionality, so that earlier record should be treated as background evidence. A current release assessment should record device details, data setup, actual outcomes and failures for the full workflow rather than reuse older performance claims.')

newp('3.6 Implementation limitations and improvements','sub',page=True)
newp('Database creation and migration need to produce the same schema. DatabaseHelper opens version 6, but its new database creation routine includes only core and inventory tables. Pawn tables are created through the upgrade path for versions below 6. Their creation routine must also run on a fresh installation before the pawn screens can be relied on [3].')
newp('The current entry point opens DashboardScreen directly, and the billing screen assigns a fixed user identifier. AuthService hashes passwords during registration and password changes, while login and old password checks compare the supplied text directly against the stored value. Consistent password verification, an authentication gate and an actual current user identity are required. Account data serialized into shared preferences should also exclude password material.')
newp('Invoice insertion, line item insertion, inventory state changes and inventory logs need coordinated transactions. Without that coordination, a failure can leave a saved invoice without all its details or a sold item that disagrees with the bill. Foreign key enforcement should be enabled explicitly and verified, as SQLite does not activate it simply because relationship clauses are present [5].')
newp('The invoice service passes the tax amount into the taxPercent field while also storing taxAmount. This mixes two meanings and makes later interpretation difficult. The model should distinguish percentage values from monetary amounts and persist the tax components that applied at the time of sale. Historical PDFs should use transaction settings rather than depend on subsequently changed shop settings.')
newp('The scanned item workflow calculates metal weight as net weight minus stone weight. The meaning of gross, net and stone weight must be defined consistently at item entry and billing so a stone adjustment is not counted twice. Quantity handling also deserves review because marking an inventory record as sold changes its status rather than implementing a general partial quantity sale.')
newp('Further improvements include stable pawn serialization, shared interest calculations, persistent stone pricing, robust CSV escaping and input validation. Defaults and historical documentation contain alternate shop names; configuration should identify the actual business. Backup recovery and platform checks are also needed for a dependable release.')

newp('4 CONCLUSION','chapter','Chapter4',True)
newp('The industry internship project presents an integrated Flutter application for jewelry billing, inventory, customers, reporting and pawn management in the context of Kamakshi GoldSmith Works Pvt Ltd, Hyderabad. Its main contribution is the organization of related operational data into a shared local application. Item valuation, invoice history, stock identification and document output are connected through a structured set of screens, providers, services and database models.')
newp('The billing design captures the important components of a jewelry price, including purity adjusted metal value, wastage, making charges and stone charges. Inventory scanning reduces repeated entry by bringing saved item details into a bill. Local persistence supports record retrieval, and PDF, CSV, Excel and JSON outputs make stored information accessible for communication and further analysis. The pawn extension shows how the same modular approach can represent additional business processes.')
newp('The technical analysis also shows that feature breadth must be accompanied by reliable data handling. Fresh database creation, password verification, enum serialization, calculation consistency and atomic sale updates need further work. The existing widget tests cover a small interface scope, so comprehensive acceptance checks remain necessary before treating the application as ready for routine production use.')
newp('The project provides a practical foundation for applying Flutter interface development, asynchronous Dart programming, state management and relational database concepts to an industry problem. It also illustrates the importance of defining business terms precisely: weight fields, interest units, tax percentages and payment events must mean the same thing in every module. These lessons support continued development of software that staff can understand and records that the business can trust.')
newp('Future development should first strengthen correctness, security and backup recovery. After that foundation is validated, useful extensions include consistent business branding, improved stock quantity handling, broader platform support, optional synchronization and more detailed reporting. The existing separation of modules gives a workable starting point for these improvements.')

newp('REFERENCES','chapter','References',True)
newp('[1] Dart Team, "Dart documentation," official language documentation. Available: https://dart.dev/docs. Accessed 10 October 2026.')
newp('[2] Flutter Team, "Simple app state management," Flutter documentation. Available: https://docs.flutter.dev/data-and-backend/state-mgmt/simple. Accessed 10 October 2026.')
newp('[3] Jewelry Shop Billing Project, application source code and project documentation, final_billing_application, application version 1.0.0+2, reviewed 10 October 2026. Principal files: pubspec.yaml; lib/main.dart; lib/database/database_helper.dart; lib/services/invoice_service.dart; lib/services/pdf_service.dart; lib/services/data_export_service.dart; lib/services/auth_service.dart; lib/services/pawn_service.dart; lib/models/pawn_ticket.dart; lib/providers/inventory_provider.dart; lib/providers/dashboard_provider.dart; lib/screens/billing/new_bill_screen.dart; test/app_test.dart; README.md; BUILD_AND_DEPLOYMENT_LOG.md.')
newp('[4] sqflite Maintainers, "sqflite," package documentation. Available: https://pub.dev/packages/sqflite. Accessed 10 October 2026.')
newp('[5] SQLite Project, "SQLite foreign key support," official SQLite documentation. Available: https://www.sqlite.org/foreignkeys.html. Accessed 10 October 2026.')

newp('APPENDIX I','chapter','Appendix',True)
newp('A1 Invoice calculation source excerpt','sub')
newp('The following excerpt is taken from lib/services/invoice_service.dart. It shows the conversion of item inputs into monetary components. The calculation is discussed in Section 3.1 [3].')
source=(ROOT.parent/'lib/services/invoice_service.dart').read_text(encoding='utf-8')
start=source.index('        double metalValue =')
end=source.index('\n        InvoiceItem invoiceItem',start)
excerpt=source[start:end]
# Preserve actual code statements while omitting long explanatory comments.
lines=[l[8:] for l in excerpt.splitlines() if not l.lstrip().startswith('//')]
newp('\n'.join(lines),'code')
newp('A2 Source organization','sub')
newp('lib/models contains the data classes and map conversions. lib/providers holds application state and operations exposed to screens. lib/services includes invoice construction, document generation, export, authentication and pawn calculations. lib/database/database_helper.dart defines local storage and migrations. lib/screens is grouped into billing, customers, dashboard, inventory and pawn features.')
newp('This organization makes it possible to trace a user action from its screen through state changes and service calls to a database record. The inspection of that path is especially useful for identifying operations that need to succeed or fail together, such as saving an invoice and updating the availability of scanned stock.')

newp('A3 Pawn interest source excerpt','sub',page=True)
newp('The following functions are taken from lib/services/pawn_service.dart. The comments identify the daily method percentage as an annual rate. A shared interest policy should use the same units in service and dashboard calculations [3].')
source=(ROOT.parent/'lib/services/pawn_service.dart').read_text(encoding='utf-8')
start=source.index('  double calculateSimpleInterest(')
end=source.index('  // Calculate interest based on pawn ticket',start)
excerpt=source[start:end]
newp('\n'.join(l[2:] if l.startswith('  ') else l for l in excerpt.splitlines() if not l.lstrip().startswith('//')),'code')
newp('A4 Release readiness priorities','sub')
newp('The first release priorities are to align new installation and upgrade schemas, correct password verification and pawn serialization, unify interest calculations, and make invoice and inventory persistence atomic. The next priorities are to preserve transaction tax settings, validate weight definitions, improve export escaping and add backup recovery. Completion should be demonstrated with recorded acceptance results covering the cases in Table 4.')

# Populate front matter tables in their existing slots.
def front_table(t, rows, widths):
    while len(t.rows)>1: t._tbl.remove(t.rows[-1]._tr)
    t.autofit=False
    t.alignment=WD_TABLE_ALIGNMENT.CENTER
    for j,w in enumerate(widths): t.columns[j].width=Inches(w)
    for i,row in enumerate(rows):
        rr=t.rows[0] if i==0 else t.add_row()
        for j,(text,mark) in enumerate(row):
            c=rr.cells[j]; c.width=Inches(widths[j]); c.vertical_alignment=WD_CELL_VERTICAL_ALIGNMENT.CENTER
            p=fill(c.paragraphs[0],text,11,i==0,WD_ALIGN_PARAGRAPH.LEFT,1.0)
            p.paragraph_format.space_after=Pt(5); p.paragraph_format.space_before=Pt(5)
            if mark: page_ref(p,mark)
    # Avoid a narrow chapter heading wrapping as in the empty template.
    for e in t._tbl.xpath('.//w:trPr/w:trHeight'): e.getparent().remove(e)

contents=[('','Title Page','TitlePage'),('','Declaration','Declaration'),('','Certificate','Certificate'),('','Industry Certificate','IndustryCertificate'),('','Acknowledgement','Acknowledgement'),('','Contents','Contents'),('','List of Tables','ListTables'),('','List of Figures','ListFigures'),('','List of Abbreviations','Abbreviations'),('','Abstract','Abstract'),('1','Introduction','Chapter1'),('2','System Analysis and Design','Chapter2'),('3','Implementation and Evaluation','Chapter3'),('4','Conclusion','Chapter4'),('','References','References'),('','Appendix I','Appendix')]
front_table(TABLES[0],[[('Chapter',None),('Title',None),('Page',None)]]+[[ (c,None),(text,None),('',mark)] for c,text,mark in contents],[0.85,4.9,0.75])
front_table(TABLES[1],[[('Title',None),('Page',None)]]+[[ (f'Table {i} {text}',None),('',f'Table{i}')] for i,text in enumerate(['Technology stack and responsibilities','Database entities and relationships','Worked example of jewelry bill calculation','Proposed functional verification cases'],1)],[5.7,0.8])
front_table(TABLES[2],[[('Title',None),('Page',None)]]+[[ (f'Figure {i} {text}',None),('',f'Figure{i}')] for i,text in enumerate(['Application architecture','Billing and scanned inventory workflow'],1)],[5.7,0.8])
abbr=[('CGST','Central Goods and Services Tax'),('CSV','Comma Separated Values'),('GST','Goods and Services Tax'),('INR','Indian Rupee'),('JSON','JavaScript Object Notation'),('PDF','Portable Document Format'),('QR','Quick Response'),('SDK','Software Development Kit'),('SGST','State Goods and Services Tax'),('SKU','Stock Keeping Unit'),('SQL','Structured Query Language'),('UID','Unique Identifier'),('UI','User Interface')]
front_table(TABLES[3],[[('Abbreviation',None),('Expansion',None)]]+[[ (a,None),(b,None)] for a,b in abbr],[1.75,4.75])

settings=D.settings.element
update=settings.find(qn('w:updateFields'))
if update is None: update=OxmlElement('w:updateFields'); settings.append(update)
update.set(qn('w:val'),'true')

# Save through python-docx only as a staging package, then transplant editable parts.
buf=BytesIO(); D.save(buf); staged=ZipFile(buf)
editable={'word/document.xml','word/settings.xml','word/_rels/document.xml.rels'}
with ZipFile(REF) as original, ZipFile(OUT,'w',ZIP_DEFLATED) as final:
    for item in original.infolist():
        final.writestr(item, staged.read(item.filename) if item.filename in editable else original.read(item.filename))
    for name in staged.namelist():
        if name not in original.namelist(): final.writestr(name,staged.read(name))
with ZipFile(REF) as original, ZipFile(OUT) as final:
    changed=[n for n in original.namelist() if original.read(n)!=final.read(n)]
    assert set(changed)<=editable,changed
    assert original.read('word/styles.xml')==final.read('word/styles.xml')
    original_rels=etree.fromstring(original.read('word/_rels/document.xml.rels'))
    final_rels=etree.fromstring(final.read('word/_rels/document.xml.rels'))
    for r in original_rels:
        f=next(x for x in final_rels if x.get('Id')==r.get('Id'))
        assert dict(r.attrib)==dict(f.attrib)
    (ROOT/'fidelity.json').write_text(json.dumps({'changed_parts':changed,'added_parts':[n for n in final.namelist() if n not in original.namelist()],'reference_hash':EXPECTED,'abstract_words':len(' '.join(abstract).split())},indent=2))
print(OUT)
print('Abstract words:',len(' '.join(abstract).split()))
