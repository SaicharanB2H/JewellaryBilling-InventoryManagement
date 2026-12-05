from pathlib import Path
from zipfile import ZipFile
from copy import deepcopy
from hashlib import sha256
from lxml import etree as E
import json, re

ROOT = Path(r'D:\Flutter\projects\final_billing_application')
WORK = ROOT / 'report_work/bce_update'
SOURCE = Path(r'D:\StudyMaterials\Books and materials\Semester-7\Project 1\BCSE497J_Project_Report_23BAI1536.docx')
TEMPLATE = Path(r'C:\Users\saich\Downloads\BCE497J PROJECT REPORT TEMPLATE_ UPDATED.docx')
OUTPUT = ROOT / 'report_output/BCSE497J_Project_Report_23BAI1536_Updated.docx'
W = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main'
NS = {'w': W}
def q(n): return '{'+W+'}'+n
def text(p): return ''.join(p.xpath('.//w:t/text()', namespaces=NS))
def prop(parent, name, **attrs):
    el=parent.find(q(name))
    if el is None: el=E.SubElement(parent,q(name))
    for k,v in attrs.items(): el.set(q(k),str(v))
    return el
def ppr(p):
    el=p.find(q('pPr'))
    if el is None: el=E.Element(q('pPr')); p.insert(0,el)
    return el
def format_p(p, align='both', after=80, line=360, before=0):
    pr=ppr(p)
    prop(pr,'jc',val=align)
    prop(pr,'spacing',before=before,after=after,line=line,lineRule='auto')
    prop(pr,'widowControl',val=1)
    for n in ['keepNext','keepLines']:
        el=pr.find(q(n))
        if el is not None: pr.remove(el)
def run(p, value, size=12, bold=False, italic=False, underline=False):
    r=E.SubElement(p,q('r')); rp=E.SubElement(r,q('rPr'))
    prop(rp,'rFonts',ascii='Times New Roman',hAnsi='Times New Roman',cs='Times New Roman')
    prop(rp,'sz',val=int(size*2)); prop(rp,'szCs',val=int(size*2))
    prop(rp,'color',val='000000')
    if bold: prop(rp,'b')
    if italic: prop(rp,'i')
    if underline: prop(rp,'u',val='single')
    for k,part in enumerate(re.split('(\n|\t)',value)):
        if part=='\n': E.SubElement(r,q('br'))
        elif part=='\t': E.SubElement(r,q('tab'))
        elif part:
            t=E.SubElement(r,q('t')); t.text=part
            t.set('{http://www.w3.org/XML/1998/namespace}space','preserve')
    return r
def replace(p,value,size=12,bold=False,italic=False,align='both',after=80,line=360):
    for el in list(p):
        if el.tag!=q('pPr'):p.remove(el)
    format_p(p,align,after,line)
    run(p,value,size,bold,italic)

WORK.mkdir(parents=True,exist_ok=True); OUTPUT.parent.mkdir(parents=True,exist_ok=True)
with ZipFile(SOURCE) as z: parts={n:z.read(n) for n in z.namelist()}
doc=E.fromstring(parts['word/document.xml'])
paras=doc.xpath('./w:body/w:p',namespaces=NS)
assert text(paras[52])=='ACKNOWLEDGEMENT'
assert text(paras[165])=='SYMBOLS ABBREVIATIONS AND NOMENCLATURE'
degree='Bachelor of Technology in Computer Science and Engineering (Artificial Intelligence and Machine Learning)'
title='3D Medical Volume Reconstruction Via Latent Diffusion'
name='Gudikandula Sai Charan Chary'

# Cover and title pages use the exact degree wording and candidate type scale.
for i in [2,17]:
    replace(paras[i],'Submitted in partial fulfillment for the award of the degree of',14,italic=True,align='center',after=160,line=240)
for i in [3,18]:replace(paras[i],degree,22,True,align='center',after=200,line=240)
for i in [6,8,10,21,23,25]:
    replace(paras[i],text(paras[i]),16,True,align='center',after=0,line=240)

replace(paras[33],f'I hereby declare that the project report entitled “{title}”, submitted by me, {name} (23BAI1536), for the award of the degree of {degree}, Vellore Institute of Technology, Chennai, is a record of bonafide work carried out by me under the supervision of Dr. Sarita Singh, Assistant Professor, School of Computer Science and Engineering.',after=160)
replace(paras[34],'I further declare that the work reported in this project report has not been submitted and will not be submitted, either in part or in full, for the award of any other degree or diploma in this institute or any other institute or university.',after=240)
replace(paras[35],'Place: Chennai\nDate: ____________________',align='left',after=240)
replace(paras[36],f'Signature of the Candidate: ____________________\n{name}\n23BAI1536',bold=True,align='right',after=0)

replace(paras[41],f'This is to certify that the report entitled “{title}”, prepared and submitted by {name} (23BAI1536) to Vellore Institute of Technology, Chennai, in partial fulfillment of the requirement for the award of the degree of {degree}, is a bonafide record of work carried out under my guidance. The project fulfills the requirements as per the regulations of this University and, in my opinion, meets the necessary standards for submission. The contents of this report have not been submitted and will not be submitted, either in part or in full, for the award of any other degree or diploma, and the same is certified.',after=200)
replace(paras[42],'Signature of the Guide: ____________________\nName: Dr. Sarita Singh, Assistant Professor\nDate: ____________________',align='left',after=200,line=240)
replace(paras[43],'Internal Examiner\tExternal Examiner\nSignature: __________________\tSignature: __________________\nName: ____________________\tName: ____________________\nDate: ____________________\tDate: ____________________',align='left',after=240,line=240)
tabs=prop(ppr(paras[43]),'tabs')
for child in list(tabs): tabs.remove(child)
prop(tabs,'tab',val='left',pos=4300)
replace(paras[44],'Approved by the Head of Department\nComputer Science and Engineering\n(Artificial Intelligence and Machine Learning)\nName: Dr. Tulasi Prasad Sariki\nSignature: ____________________   Date: ____________________\n\nSeal of the School of Computer Science and Engineering',align='center',after=0,line=240)

ack=[
 'I express my sincere gratitude to Dr. Sarita Singh, Assistant Professor, School of Computer Science and Engineering, Vellore Institute of Technology, Chennai, for guidance and encouragement throughout this project on medical volume reconstruction using latent diffusion.',
 'I thank Dr. G. Viswanathan, Honorable Chancellor; Mr. Sankar Viswanathan, Dr. Sekar Viswanathan and Dr. G. V. Selvam, Vice Presidents; Dr. Sandhya Pentareddy, Executive Director; Ms. Kadhambari S. Viswanathan, Assistant Vice-President; Dr. V. S. Kanchana Bhaaskaran, Vice-Chancellor; Dr. T. Thyagarajan, Pro-Vice Chancellor, VIT Chennai; and Dr. P. K. Manoharan, Additional Registrar, for providing a supportive academic environment.',
 'I thank Dr. Viswanathan V, Dean, and Dr. Nithyanandam P, Dr. Suganya G and Dr. Sweetlin Hemalatha C, Associate Deans, School of Computer Science and Engineering, for their support.',
 'I am grateful to Dr. Tulasi Prasad Sariki, Head of the Department of Computer Science and Engineering (Artificial Intelligence and Machine Learning), and the Project Coordinators for their support and encouragement.',
 'I also thank the faculty and staff of Vellore Institute of Technology, Chennai, for their assistance, and my parents and friends for their encouragement throughout the project.'
]
for i,value in enumerate(ack,53):replace(paras[i],value,after=100)
replace(paras[58],'Place: Chennai',align='left',after=0)
replace(paras[59],'Date: ____________________',align='left',after=0)
replace(paras[60],name,bold=True,align='right',after=0)
replace(paras[61],'23BAI1536',bold=True,align='right',after=0)

# Include the three preliminary lists in the automatic contents via outline levels.
for i in [138,159,165]:prop(ppr(paras[i]),'outlineLvl',val=0)
replace(paras[165],'LIST OF SYMBOLS ABBREVIATIONS AND NOMENCLATURE',14,True,align='center',after=360)
for r in paras[165].findall(q('r')):prop(r.find(q('rPr')),'u',val='single')

# Replace manually typed list page numbers with bookmark-backed PAGEREF fields.
bookmark_ids=[int(v) for v in doc.xpath('//w:bookmarkStart/@w:id',namespaces=NS)]
next_id=max(bookmark_ids+[0])+1
for p in paras:
    value=text(p)
    if not re.match(r'^(Table|Figure) \d+  .*\d+$',value):continue
    # List entries have a tab; the joined text() suppresses that tab.
    if not p.xpath('.//w:tab',namespaces=NS):continue
    runs=p.xpath('.//w:r',namespaces=NS)
    # Preserve literal title and old page cache from python-docx-equivalent text.
    pieces=[]
    for el in p.iter():
        if el.tag==q('t'):pieces.append(el.text or '')
        elif el.tag==q('tab') and el.getparent().tag==q('r'):pieces.append('\t')
    joined=''.join(pieces)
    label,oldpage=joined.rsplit('\t',1)
    kind,num=re.match(r'(Table|Figure) (\d+)',label).groups()
    target=next((x for x in paras if text(x)==label and x is not p),None)
    assert target is not None,label
    bname=f'_Report{kind}{num}'
    start=E.Element(q('bookmarkStart'));start.set(q('id'),str(next_id));start.set(q('name'),bname)
    target.insert(1 if target.find(q('pPr')) is not None else 0,start)
    end=E.SubElement(target,q('bookmarkEnd'));end.set(q('id'),str(next_id));next_id+=1
    pr=deepcopy(p.find(q('pPr')))
    for el in list(p):p.remove(el)
    if pr is not None:p.append(pr)
    run(p,label+'\t')
    field=E.SubElement(p,q('fldSimple'));field.set(q('instr'),f' PAGEREF {bname} \\h ')
    run(field,oldpage)

settings=E.fromstring(parts['word/settings.xml']);prop(settings,'updateFields',val='true')
styles=E.fromstring(parts['word/styles.xml'])
for s in styles.xpath('./w:style[@w:styleId="TOC1" or @w:styleId="TOC2"]',namespaces=NS):
    pp=prop(s,'pPr');prop(pp,'spacing',before=0,after=60,line=240,lineRule='auto')
    rp=prop(s,'rPr');prop(rp,'sz',val=24);prop(rp,'szCs',val=24)
    prop(rp,'rFonts',ascii='Times New Roman',hAnsi='Times New Roman')
parts['word/styles.xml']=E.tostring(styles,xml_declaration=True,encoding='UTF-8',standalone=True)
parts['word/document.xml']=E.tostring(doc,xml_declaration=True,encoding='UTF-8',standalone=True)
parts['word/settings.xml']=E.tostring(settings,xml_declaration=True,encoding='UTF-8',standalone=True)
with ZipFile(OUTPUT,'w') as z:
    for n,data in parts.items():z.writestr(n,data)

inventory={n:{'sha256':sha256(data).hexdigest(),'bytes':len(data)} for n,data in parts.items()}
(WORK/'package-inventory.json').write_text(json.dumps(inventory,indent=2),encoding='utf-8')
contract=f'''# Report update contract
Reference: {TEMPLATE}
Reference SHA256: {sha256(TEMPLATE.read_bytes()).hexdigest()}
Source: {SOURCE}
Source SHA256: {sha256(SOURCE.read_bytes()).hexdigest()}
Output: {OUTPUT}

## Template authority
Written A4 dimensions take precedence over the template instructional pages' Letter geometry.
Margins left 3.81 cm, others 2.54 cm; TNR 12 pt and 1.5 body spacing.
Chapter/section/subsection 16/14/12 pt; black. Cover title 20 pt bold caps,
degree 22 pt bold; names and registration numbers 16 pt bold; school 16 pt.
Arabic bottom-center page numbering. Page budget 60 to 100.
Front sequence cover, title, declaration, certificate, abstract, acknowledgement,
contents, tables, figures, symbols; then existing chapters, references, Arabic appendices.
External guide certificate is conditional and no applicable facts were supplied.
Template sample topic, placeholder names, sample date and sample references are not report content.

## Edit slots
word/document.xml first 62 body paragraphs: align degree wording and registration typography;
restore declaration and certificate clauses and signature labels; complete acknowledgement.
Keep all three team members on cover and title; individual name only on the three personal pages.
Match Sariki and institutional acknowledgement names/roles to the supplied template.
Keep Dr. Sarita Singh, Assistant Professor, from the existing report.
Keep existing October 2026 cover date and blank signature dates.
Use outline level 0 for the three list headings and add PAGEREF bookmarks to existing captions.
Set both TOC levels to Times New Roman 12 pt, single spacing and 3 pt after.
Set updateFields and refresh in Word before final rendering.

## Preserve-only scope
Main report prose, experimental values, citations, references, source code, tables,
eight images, section geometry, footer PAGE field and existing heading styles.
Original sources remain unchanged. Package inventory records the patch baseline.
Word may rewrite package serialization while refreshing fields; compare semantic content,
media SHA256, counts, margins, style levels, field results and relationships after save.

## Verification
Render final in Word because packaged LibreOffice is unavailable in this Windows environment.
Inspect every final page; compare changed preliminary pages with the template patterns.
Verify field pages against exported PDF, no leftover front-matter placeholders, consistent names,
no clipping or spillover, and a final length within 60 to 100 pages.
'''
(WORK/'artifact.md').write_text(contract,encoding='utf-8')
print(OUTPUT)
print('ack words:',len(' '.join(ack).split()))
print('new caption bookmarks:',next_id-max(bookmark_ids+[0])-1)
