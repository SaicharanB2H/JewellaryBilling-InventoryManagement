from pathlib import Path
from zipfile import ZipFile
from hashlib import sha256
from lxml import etree as E
from docx import Document
from pypdf import PdfReader
from pdf2image import convert_from_path
from PIL import Image, ImageChops, ImageDraw
import json,re,sys
sys.stdout.reconfigure(encoding='utf-8')
ROOT=Path(r'D:\Flutter\projects\final_billing_application')
WORK=ROOT/'report_work/bce_update'
SOURCE=Path(r'D:\StudyMaterials\Books and materials\Semester-7\Project 1\BCSE497J_Project_Report_23BAI1536.docx')
FINAL=ROOT/'report_output/BCSE497J_Project_Report_23BAI1536_Updated.docx'
RENDER=WORK/'final_render_2'
pdf=RENDER/'report.pdf'
PAGES=RENDER/'pages';PAGES.mkdir(exist_ok=True)
POPPLER=r'C:\Users\saich\.cache\codex-runtimes\codex-primary-runtime\dependencies\native\poppler\Library\bin'
pages=convert_from_path(str(pdf),dpi=100,poppler_path=POPPLER,output_folder=str(PAGES),fmt='png',paths_only=True,thread_count=4)
for i,p in enumerate(pages,1):
    dest=PAGES/f'page-{i:02}.png'
    Path(p).replace(dest)
texts=[p.extract_text() for p in PdfReader(pdf).pages]
(RENDER/'page_text.json').write_text(json.dumps(texts,ensure_ascii=False,indent=2),encoding='utf-8')
for i in range(min(14,len(texts))):print('Page',i+1,repr(re.sub(r'\s+',' ',texts[i])[:100]))

before=Document(SOURCE);after=Document(FINAL)
def body_content(d):
    b=d.element.body; elements=list(b)
    start=next(i for i,e in enumerate(elements) if ''.join(e.itertext()).count('CHAPTER 1 INTRODUCTION') and e.tag.endswith('p') and e.xpath('./w:pPr/w:pStyle[@w:val="Heading1"]'))
    ns={'w':'http://schemas.openxmlformats.org/wordprocessingml/2006/main'}
    return [''.join(e.xpath('.//w:t/text()',namespaces=ns)) if False else ''.join(e.xpath('.//w:t/text()')) for e in elements[start:]]
assert body_content(before)==body_content(after),'Main content changed'
assert len(after.tables)==19 and len(after.inline_shapes)==8 and len(after.sections)==1
for n in ['toc 1','toc 2']:
    st=after.styles[n]
    while st.font.size is None and st.base_style is not None:st=st.base_style
    assert st.font.size.pt==12
    assert after.styles[n].paragraph_format.line_spacing==1
with ZipFile(SOURCE) as z: media_before={n:sha256(z.read(n)).hexdigest() for n in z.namelist() if n.startswith('word/media/')}
with ZipFile(FINAL) as z: media_after={n:sha256(z.read(n)).hexdigest() for n in z.namelist() if n.startswith('word/media/')}
assert media_before==media_after,'Images changed'
full='\n'.join(p.text for p in after.paragraphs)
assert not re.search(r'<area>|his/her|he/she|him / her|Dr\.Sarita|Tulasi Prasad Sarika',full)
assert 'has not been submitted and will not be submitted' in full
assert 'have not been submitted and will not be submitted' in full
assert 'Error! Reference' not in ''.join(texts)
assert 60<=len(texts)<=100
s=after.sections[0]
assert abs(s.page_width.inches-8.2677)<.01 and abs(s.page_height.inches-11.6929)<.01
assert [s.left_margin.inches,s.right_margin.inches,s.top_margin.inches,s.bottom_margin.inches]==[1.5,1,1,1]
print('Semantic checks passed: main text, tables, media, personal details, template declarations, TOC font, geometry.')

baseline=ROOT/'report_work/bce_check/report_pages'
diffs=[]
for i in range(1,len(texts)+1):
    a=PAGES/f'page-{i:02}.png';b=baseline/f'page-{i:02}.png'
    if not b.exists():diffs.append(i);continue
    aa=Image.open(a).convert('RGB');bb=Image.open(b).convert('RGB')
    if aa.size!=bb.size or ImageChops.difference(aa,bb).getbbox():diffs.append(i)
print('Pages different from previously reviewed render:',diffs)
for offset in range(0,len(texts),4):
    batch=range(offset+1,min(offset+5,len(texts)+1))
    # QA overview only; changed pages are also inspected separately at full size.
    contact=Image.new('RGB',(1010,1450),'#dddddd');draw=ImageDraw.Draw(contact)
    for j,i in enumerate(batch):
        im=Image.open(PAGES/f'page-{i:02}.png').convert('RGB');im.thumbnail((485,685))
        x=10+(j%2)*505;y=25+(j//2)*720
        draw.text((x,y-17),f'Page {i}',fill='black');contact.paste(im,(x,y))
    contact.save(RENDER/f'contact-{offset+1:02}.jpg',quality=85)
(RENDER/'qa-summary.json').write_text(json.dumps({'pages':len(texts),'different_pages':diffs,'media_unchanged':True,'main_content_unchanged':True},indent=2))
